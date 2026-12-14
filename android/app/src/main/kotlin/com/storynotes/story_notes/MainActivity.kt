package com.storynotes.story_notes

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.storynotes/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "update") {
                    val payload = call.arguments as? String
                    if (payload != null) {
                        getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                            .edit()
                            .putString("flutter.widget_data", payload)
                            .apply()
                        StoryNotesWidget.updateAll(applicationContext)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
