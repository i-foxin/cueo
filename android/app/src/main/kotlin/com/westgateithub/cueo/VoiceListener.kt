package com.westgateithub.cueo

import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.io.OutputStream

/**
 * Speech recognition that keeps working while the camera records.
 *
 * The camera records sound with the CAMCORDER source, which Android keeps
 * private to this app: the phone's recogniser, running in another app, would
 * only hear silence. So this app reads the microphone itself and hands the
 * audio to the recogniser through a pipe (Android 13 and newer).
 */
class VoiceListener(
    private val context: Context,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val restart = Runnable { session() }

    private var wanted = false
    private var locale: String? = null
    private var onDevice = false
    private var recognizer: SpeechRecognizer? = null
    private var record: AudioRecord? = null
    private var source: ParcelFileDescriptor? = null
    @Volatile private var sink: OutputStream? = null
    private var startedAt = 0L
    private var failures = 0
    private val muted = mutableListOf<Int>()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "supported" -> result.success(supported())
            "start" -> {
                locale = call.argument<String>("locale")
                result.success(start())
            }
            "stop" -> {
                stop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun supported() =
        Build.VERSION.SDK_INT >= 33 && SpeechRecognizer.isRecognitionAvailable(context)

    private fun start(): Boolean {
        stop()
        if (!supported() || !openMic()) return false
        wanted = true
        failures = 0
        onDevice = Build.VERSION.SDK_INT >= 33 &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
        mute()
        session()
        return true
    }

    fun stop() {
        wanted = false
        main.removeCallbacks(restart)
        dropRecognizer()
        closePipe()
        record?.let {
            try { it.stop() } catch (_: Exception) {}
            it.release()
        }
        record = null
        unmute()
    }

    @SuppressLint("MissingPermission") // Flutter asks for the microphone first.
    private fun openMic(): Boolean {
        val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        if (min <= 0) return false
        val rec = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION, RATE,
                AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
                maxOf(min, RATE),
            )
        } catch (_: Exception) {
            return false
        }
        if (rec.state != AudioRecord.STATE_INITIALIZED) {
            rec.release()
            return false
        }
        try {
            rec.startRecording()
        } catch (_: Exception) {
            rec.release()
            return false
        }
        record = rec
        Thread {
            val buffer = ByteArray(RATE / 10 * 2) // 100 ms
            while (record === rec) {
                val read = try { rec.read(buffer, 0, buffer.size) } catch (_: Exception) { -1 }
                if (read < 0) break
                val out = sink ?: continue
                try {
                    out.write(buffer, 0, read)
                } catch (_: IOException) {
                    // The recogniser finished with this pipe; the next session opens another.
                    if (sink === out) sink = null
                }
            }
        }.apply { name = "cueo-voice-mic"; isDaemon = true }.start()
        return true
    }

    private fun session() {
        if (!wanted) return
        closePipe()
        val pipe = try { ParcelFileDescriptor.createPipe() } catch (_: IOException) { return failed() }
        source = pipe[0]
        sink = ParcelFileDescriptor.AutoCloseOutputStream(pipe[1])
        val r = recognizer ?: create().also { recognizer = it }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            locale?.takeIf { it.isNotBlank() }?.let {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, it.replace('_', '-'))
            }
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, pipe[0])
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, RATE)
        }
        startedAt = SystemClock.elapsedRealtime()
        try {
            r.startListening(intent)
        } catch (_: Exception) {
            failed()
        }
    }

    private fun create(): SpeechRecognizer {
        val r = if (onDevice && Build.VERSION.SDK_INT >= 33) {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        } else {
            SpeechRecognizer.createSpeechRecognizer(context)
        }
        r.setRecognitionListener(object : RecognitionListener {
            override fun onPartialResults(partial: Bundle?) = heard(partial)
            override fun onResults(results: Bundle?) {
                heard(results)
                again()
            }
            override fun onError(error: Int) = recognitionError(error)
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })
        return r
    }

    private fun heard(bundle: Bundle?) {
        if (!wanted) return
        val words = bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
        if (words.isNullOrBlank()) return
        failures = 0
        channel.invokeMethod("words", words)
    }

    private fun recognitionError(code: Int) {
        if (!wanted) return
        when (code) {
            SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
            SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> if (onDevice) {
                // No offline pack for this language: use the online recogniser.
                onDevice = false
                dropRecognizer()
                again()
            } else {
                failed()
            }
            SpeechRecognizer.ERROR_NO_MATCH,
            SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
            SpeechRecognizer.ERROR_RECOGNIZER_BUSY,
            SpeechRecognizer.ERROR_CLIENT ->
                // Silence between sentences is normal; ending at once is not.
                if (SystemClock.elapsedRealtime() - startedAt < 1500) failed() else again()
            else -> failed()
        }
    }

    private fun failed() {
        if (++failures >= 5) {
            stop()
            channel.invokeMethod("lost", null)
        } else {
            again()
        }
    }

    private fun again() {
        if (!wanted) return
        main.removeCallbacks(restart)
        main.postDelayed(restart, 120L + 500L * failures)
    }

    private fun dropRecognizer() {
        recognizer?.let {
            try { it.cancel() } catch (_: Exception) {}
            it.destroy()
        }
        recognizer = null
    }

    private fun closePipe() {
        val out = sink
        sink = null
        try { out?.close() } catch (_: IOException) {}
        try { source?.close() } catch (_: IOException) {}
        source = null
    }

    /** The recogniser beeps at every session start; that must not land in the video. */
    private fun mute() {
        for (stream in BEEPS) {
            try {
                if (!audio.isStreamMute(stream)) {
                    audio.adjustStreamVolume(stream, AudioManager.ADJUST_MUTE, 0)
                    muted += stream
                }
            } catch (_: Exception) { /* Do Not Disturb can refuse this. */ }
        }
    }

    private fun unmute() {
        for (stream in muted) {
            try { audio.adjustStreamVolume(stream, AudioManager.ADJUST_UNMUTE, 0) } catch (_: Exception) {}
        }
        muted.clear()
    }

    private companion object {
        const val RATE = 16000
        val BEEPS = intArrayOf(AudioManager.STREAM_MUSIC, AudioManager.STREAM_NOTIFICATION, AudioManager.STREAM_SYSTEM)
    }
}
