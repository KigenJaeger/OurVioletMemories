package com.love.violetmemories

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LEGACY_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> {
                    val prefs = getSharedPreferences(LEGACY_PREFS, Context.MODE_PRIVATE)
                    result.success(prefs.getString(LEGACY_KEY, null))
                }
                "clear" -> {
                    val prefs = getSharedPreferences(LEGACY_PREFS, Context.MODE_PRIVATE)
                    // 旧版只在这里存过 records_json_v1；删 key 即可，文件留空也无隐私数据。
                    result.success(prefs.edit().remove(LEGACY_KEY).commit())
                }
                else -> result.notImplemented()
            }
        }
    }

    companion object {
        private const val LEGACY_CHANNEL = "com.love.violetmemories/legacy_prefs"
        private const val LEGACY_PREFS = "violet_memories"
        private const val LEGACY_KEY = "records_json_v1"
    }
}
