import 'package:flutter_test/flutter_test.dart';
import 'package:our_violet_memories/services/backup_service.dart';
import 'package:our_violet_memories/services/telegram_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TelegramService.normalizeProxy', () {
    test('空串与纯空白都表示直连', () {
      expect(TelegramService.normalizeProxy(''), '');
      expect(TelegramService.normalizeProxy('   '), '');
    });

    test('去掉协议前缀与尾部斜杠', () {
      expect(
          TelegramService.normalizeProxy('127.0.0.1:7890'), '127.0.0.1:7890');
      expect(TelegramService.normalizeProxy('http://127.0.0.1:7890/'),
          '127.0.0.1:7890');
      expect(TelegramService.normalizeProxy('http://127.0.0.1:7890'),
          '127.0.0.1:7890');
      expect(TelegramService.normalizeProxy('socks5://192.168.1.9:7891'),
          '192.168.1.9:7891');
    });
  });

  group('TelegramConfig 代理持久化', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('保存后能读回归一化的代理地址', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await const TelegramConfig(token: 't', chatId: 'c')
          .copyWith(proxy: 'http://10.0.0.2:7890/')
          .saveToPrefs(prefs);

      final TelegramConfig loaded = TelegramConfig.fromPrefs(prefs);
      expect(loaded.proxy, '10.0.0.2:7890');
      expect(prefs.getString('telegram_proxy'), '10.0.0.2:7890');
      expect(loaded.isComplete, isTrue);
    });

    test('没有代理时默认空串，旧数据兼容', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('telegram_token', 'old');
      await prefs.setString('telegram_chat_id', '42');

      final TelegramConfig loaded = TelegramConfig.fromPrefs(prefs);
      expect(loaded.proxy, '');
      expect(loaded.token, 'old');
    });
  });
}
