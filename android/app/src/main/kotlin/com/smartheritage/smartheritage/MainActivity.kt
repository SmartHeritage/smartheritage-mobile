package com.smartheritage.smartheritage

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Máy chưa có tài khoản Google: mở màn "Thêm tài khoản" Google của hệ thống
        // để khách đăng nhập Google được (QA TC_AUTH_09).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smartheritage/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openAddGoogleAccount" -> {
                        val intent = Intent(Settings.ACTION_ADD_ACCOUNT)
                            .putExtra(Settings.EXTRA_ACCOUNT_TYPES, arrayOf("com.google"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        try {
                            startActivity(intent)
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
