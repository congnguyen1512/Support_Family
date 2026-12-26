package com.example.family_guard

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Ghi âm và phát lời nhắc bằng giọng nói. */
class VoiceChannel(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "family_guard/voice")
    private var recorder: MediaRecorder? = null
    private var file: File? = null
    private var player: MediaPlayer? = null
    private var pendingPermission: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "requestPermission" -> requestPermission(result)
                "start" -> {
                    startRecording()
                    result.success(null)
                }
                "pause" -> {
                    recorder?.pause()
                    result.success(null)
                }
                "resume" -> {
                    recorder?.resume()
                    result.success(null)
                }
                "stop" -> result.success(stopRecording())
                "cancel" -> {
                    discardRecording()
                    result.success(null)
                }
                "play" -> play(call.argument<String>("url")!!, result)
                "stopPlayback" -> {
                    stopPlayback()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            result.error("voice", error.message, null)
        }
    }

    private fun requestPermission(result: MethodChannel.Result) {
        val granted = activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST_CODE)
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_CODE) return
        pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        pendingPermission = null
    }

    private fun startRecording() {
        discardRecording()
        stopPlayback()
        val target = File.createTempFile("voice", ".m4a", activity.cacheDir)
        file = target
        @Suppress("DEPRECATION")
        val next = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(activity) else MediaRecorder()
        recorder = next
        next.setAudioSource(MediaRecorder.AudioSource.MIC)
        next.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
        next.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
        next.setAudioEncodingBitRate(64_000)
        next.setAudioSamplingRate(44_100)
        next.setOutputFile(target.absolutePath)
        next.prepare()
        next.start()
    }

    private fun stopRecording(): ByteArray? {
        val active = recorder ?: return null
        recorder = null
        try {
            // Ném lỗi nếu dừng ngay khi vừa bắt đầu và chưa có âm thanh nào.
            active.stop()
            return file?.readBytes()
        } finally {
            active.release()
            file?.delete()
            file = null
        }
    }

    private fun discardRecording() {
        recorder?.release()
        recorder = null
        file?.delete()
        file = null
    }

    private fun play(url: String, result: MethodChannel.Result) {
        stopPlayback()
        var answered = false
        val next = MediaPlayer()
        player = next
        next.setOnPreparedListener {
            it.start()
            answered = true
            result.success(null)
        }
        next.setOnCompletionListener {
            if (player === it) stopPlayback()
        }
        next.setOnErrorListener { failed, _, _ ->
            if (!answered) {
                answered = true
                result.error("voice", "Không phát được bản ghi âm", null)
            }
            if (player === failed) stopPlayback()
            true
        }
        next.setDataSource(url)
        next.prepareAsync()
    }

    private fun stopPlayback() {
        val active = player ?: return
        player = null
        active.release()
        channel.invokeMethod("playbackEnded", null)
    }

    fun dispose() {
        discardRecording()
        player?.release()
        player = null
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val REQUEST_CODE = 4107
    }
}
