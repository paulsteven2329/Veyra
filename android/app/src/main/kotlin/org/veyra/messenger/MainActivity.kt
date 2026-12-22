package org.veyra.messenger

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "veyra/push")
            .setMethodCallHandler { call, result ->
                if (call.method == "configured") {
                    result.success(listOf("google_app_id", "gcm_defaultSenderId").all {
                        val id = resources.getIdentifier(it, "string", packageName)
                        id != 0 && getString(id).isNotBlank()
                    })
                } else {
                    result.notImplemented()
                }
            }
    }
}
