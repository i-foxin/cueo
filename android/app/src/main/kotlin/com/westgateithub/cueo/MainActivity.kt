package com.westgateithub.cueo

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var voice: VoiceListener? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cueo/voice")
        voice = VoiceListener(applicationContext, channel).also(channel::setMethodCallHandler)
    }

    override fun onDestroy() {
        voice?.stop()
        super.onDestroy()
    }
}
