import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Telegram Bot API 的轻量封装：只做本应用需要的三件事。
///
/// * `getMe`：验证 Token 是否有效
/// * `sendMessage`：发一条测试状态消息
/// * `sendDocument`：把备份 JSON 作为文件推送
class TelegramService {
  TelegramService();

  /// 每套代理地址各缓存一个 client；空串表示直连。
  final Map<String, http.Client> _clients = <String, http.Client>{};

  static const String _host = 'https://api.telegram.org';

  /// `127.0.0.1:7890`、`http://127.0.0.1:7890/` 统一归一化成 `127.0.0.1:7890`。
  static String normalizeProxy(String raw) {
    String value = raw.trim();
    if (value.isEmpty) return '';
    value = value.replaceFirst(RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://'), '');
    value = value.split('/').first.trim();
    return value;
  }

  http.Client _clientFor(String proxy) {
    final String key = normalizeProxy(proxy);
    return _clients.putIfAbsent(key, () => _buildClient(key));
  }

  static http.Client _buildClient(String proxy) {
    final HttpClient inner = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    if (proxy.isNotEmpty) {
      // dart:io 默认不读 Android 系统代理，必须显式声明；HTTPS 会自动走 CONNECT。
      inner.findProxy = (Uri _) => 'PROXY $proxy';
    }
    return IOClient(inner);
  }

  Future<TelegramResult> getMe(String token, {String proxy = ''}) async {
    return _request(() async {
      final Uri uri = Uri.parse('$_host/bot${_clean(token)}/getMe');
      final http.Response response =
          await _clientFor(proxy).get(uri).timeout(const Duration(seconds: 20));
      return _decode(response);
    });
  }

  Future<TelegramResult> sendMessage({
    required String token,
    required String chatId,
    required String text,
    String proxy = '',
  }) async {
    return _request(() async {
      final Uri uri = Uri.parse('$_host/bot${_clean(token)}/sendMessage');
      final http.Response response = await _clientFor(proxy).post(uri,
          body: <String, String>{
            'chat_id': chatId.trim(),
            'text': text
          }).timeout(const Duration(seconds: 25));
      return _decode(response);
    });
  }

  /// 以 multipart/form-data 上传 JSON 备份文件。
  Future<TelegramResult> sendDocument({
    required String token,
    required String chatId,
    required String fileName,
    required List<int> bytes,
    String? caption,
    String proxy = '',
  }) async {
    return _request(() async {
      final Uri uri = Uri.parse('$_host/bot${_clean(token)}/sendDocument');
      final http.MultipartRequest request = http.MultipartRequest('POST', uri)
        ..fields['chat_id'] = chatId.trim()
        ..fields['parse_mode'] = 'HTML';
      if (caption != null && caption.isNotEmpty) {
        request.fields['caption'] = caption;
      }
      request.files.add(
        http.MultipartFile.fromBytes('document', bytes, filename: fileName),
      );

      final http.StreamedResponse streamed = await _clientFor(proxy)
          .send(request)
          .timeout(const Duration(seconds: 90));
      final http.Response response = await http.Response.fromStream(streamed);
      return _decode(response);
    });
  }

  /// 逐项自检，用来定位「网络不可达」到底卡在哪一环。
  /// 顺序：DNS → TCP 443 直连 → HTTPS 直连 → 对照站点 → 代理链路。
  Future<List<NetDiagStep>> diagnose({String proxy = ''}) async {
    final List<NetDiagStep> steps = <NetDiagStep>[];
    final String proxyKey = normalizeProxy(proxy);

    Future<void> probe(
      String label,
      Future<String> Function() run,
    ) async {
      final Stopwatch watch = Stopwatch()..start();
      try {
        final String detail = await run().timeout(const Duration(seconds: 12));
        watch.stop();
        steps.add(NetDiagStep(label, true, detail, watch.elapsedMilliseconds));
      } on Object catch (error) {
        watch.stop();
        steps.add(NetDiagStep(
          label,
          false,
          _describe(error),
          watch.elapsedMilliseconds,
        ));
      }
    }

    await probe('DNS 解析 api.telegram.org', () async {
      final List<InternetAddress> list =
          await InternetAddress.lookup('api.telegram.org');
      if (list.isEmpty) throw const SocketException('没有解析结果');
      return list.map((InternetAddress a) => a.address).take(2).join(', ');
    });

    await probe('TCP 直连 api.telegram.org:443', () async {
      final Socket socket = await Socket.connect(
        'api.telegram.org',
        443,
        timeout: const Duration(seconds: 8),
      );
      final String local = socket.address.address;
      socket.destroy();
      return '已建立连接（本地 $local）';
    });

    await probe('HTTPS 直连 api.telegram.org', () async {
      final http.Response response = await _clientFor('')
          .get(Uri.parse('$_host/'))
          .timeout(const Duration(seconds: 12));
      return 'HTTP ${response.statusCode}（能拿到响应就算通）';
    });

    await probe('HTTPS 对照站点 www.baidu.com', () async {
      final http.Response response = await _clientFor('')
          .get(Uri.parse('https://www.baidu.com/'))
          .timeout(const Duration(seconds: 12));
      return 'HTTP ${response.statusCode}';
    });

    if (proxyKey.isNotEmpty) {
      await probe('经代理 $proxyKey 访问 api.telegram.org', () async {
        final http.Response response = await _clientFor(proxyKey)
            .get(Uri.parse('$_host/'))
            .timeout(const Duration(seconds: 12));
        return 'HTTP ${response.statusCode}';
      });
    }

    return steps;
  }

  static String _describe(Object error) {
    if (error is SocketException) {
      final String message = error.message;
      final String os = error.osError?.message ?? '';
      final String text = os.isEmpty ? message : '$message ($os)';
      if (text.contains('Failed host lookup') ||
          text.contains('not known') ||
          text.contains('nodename nor servname')) {
        return 'DNS 解析失败：$text';
      }
      return text;
    }
    if (error is TimeoutException) {
      return '超时（12s 内没有响应，通常是被丢包/被墙）';
    }
    return error.toString();
  }

  void dispose() {
    for (final http.Client client in _clients.values) {
      client.close();
    }
    _clients.clear();
  }

  // ------------------------------------------------------------------ 内部

  static String _clean(String token) =>
      token.trim().replaceAll(RegExp(r'\s+'), '');

  Future<TelegramResult> _request(
    Future<TelegramResult> Function() run,
  ) async {
    try {
      return await run();
    } on SocketException catch (error) {
      final String detail = <String>[
        error.message,
        error.osError?.message ?? '',
      ].where((String part) => part.isNotEmpty).join(' · ');
      final bool dns = detail.contains('Failed host lookup') ||
          detail.contains('not known') ||
          detail.contains('nodename nor servname');
      if (dns) {
        return TelegramResult.failure(
          'DNS 解析失败（$detail）：api.telegram.org 的域名被拦截。\n'
          '若代理是 VPN/TUN 模式，请把本应用加入代理的「分流/受管应用」；\n'
          '若代理是 HTTP/SOCKS 端口，请在上方填「代理地址」并不勾选「走全局」。',
        );
      }
      return TelegramResult.failure(
        '网络不可达（$detail）：检查手机联网，或代理端口/IP 是否可访问。',
      );
    } on HandshakeException {
      return const TelegramResult.failure(
          'TLS 握手失败：代理可能不支持 HTTPS CONNECT，请换 HTTP 代理或改用 TUN 模式');
    } on HttpException {
      return const TelegramResult.failure('连接 Telegram 失败，请稍后重试');
    } on FormatException {
      return const TelegramResult.failure('Telegram 返回的内容无法解析');
    } catch (error) {
      final String text = error.toString();
      if (text.contains('TimeoutException')) {
        return const TelegramResult.failure('请求超时，Telegram 可能被网络限制');
      }
      return TelegramResult.failure('请求异常：$text');
    }
  }

  TelegramResult _decode(http.Response response) {
    Map<String, dynamic>? body;
    try {
      final Object? parsed = jsonDecode(utf8.decode(response.bodyBytes));
      if (parsed is Map<String, dynamic>) body = parsed;
    } catch (_) {
      body = null;
    }

    if (body == null) {
      return TelegramResult.failure(
          'Telegram 返回了非 JSON 内容（HTTP ${response.statusCode}）');
    }

    final bool ok = body['ok'] == true;
    if (!ok) {
      final String description =
          (body['description'] as String?) ?? 'HTTP ${response.statusCode}';
      return TelegramResult.failure(_localize(description));
    }

    final Object? result = body['result'];
    if (result is Map<String, dynamic>) {
      final String? username = result['username'] as String?;
      final String? firstName = result['first_name'] as String?;
      final String? title = result['title'] as String?;
      final String label = title ?? firstName ?? username ?? '机器人';
      return TelegramResult.success(
          '连接成功：$label${username != null ? ' (@$username)' : ''}');
    }
    return const TelegramResult.success('操作成功');
  }

  static String _localize(String description) {
    final String text = description.toLowerCase();
    if (text.contains('unauthorized')) {
      return 'Token 无效，请重新复制 BotFather 给的 Token';
    }
    if (text.contains('chat not found')) {
      return '找不到该 Chat ID，请先给机器人发一条消息再试';
    }
    if (text.contains('bot was blocked')) return '机器人被该账号拉黑了，请先解除屏蔽';
    if (text.contains('too many requests')) return '请求过于频繁，稍等一会再试';
    if (text.contains('wrong file identifier')) return '文件上传参数有误';
    if (text.contains('request entity too large')) {
      return '备份文件太大，Telegram 单文件上限 50MB';
    }
    return description;
  }
}

class NetDiagStep {
  const NetDiagStep(this.label, this.ok, this.detail, this.elapsedMs);

  final String label;
  final bool ok;
  final String detail;
  final int elapsedMs;

  String get summary =>
      '${ok ? '✓' : '✗'} $label  ($elapsedMs ms)\n    $detail';
}

class TelegramResult {
  const TelegramResult({required this.ok, required this.message});

  const TelegramResult.success(this.message) : ok = true;

  const TelegramResult.failure(this.message) : ok = false;

  final bool ok;
  final String message;
}
