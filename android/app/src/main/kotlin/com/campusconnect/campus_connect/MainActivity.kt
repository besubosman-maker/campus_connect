package com.campusconnect.campus_connect

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "ethioconnect/voice_audio"
        private const val REQ_RECORD_AUDIO = 4102
    }

    private var methodChannel: MethodChannel? = null
    private var mediaRecorder: MediaRecorder? = null
    private var recordingFile: File? = null
    private var mediaPlayer: MediaPlayer? = null
    private var playbackTempFile: File? = null
    private var pendingRecordResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startRecording" -> handleStartRecording(result)
                "stopRecording" -> handleStopRecording(result)
                "cancelRecording" -> {
                    releaseRecorder(deleteFile = true)
                    result.success(null)
                }
                "playAudio" -> {
                    val source = call.argument<String>("source")
                    if (source.isNullOrBlank()) {
                        result.error("INVALID_SOURCE", "Audio source is empty", null)
                    } else {
                        handlePlayAudio(source, result)
                    }
                }
                "stopAudio" -> {
                    releasePlayer()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun handleStartRecording(result: MethodChannel.Result) {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED

        if (!granted) {
            if (pendingRecordResult != null) {
                result.error("BUSY", "Microphone permission request already in progress", null)
                return
            }
            pendingRecordResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                REQ_RECORD_AUDIO
            )
            return
        }

        beginRecording(result)
    }

    private fun beginRecording(result: MethodChannel.Result) {
        try {
            releaseRecorder(deleteFile = true)
            val outFile = File(cacheDir, "voice_${System.currentTimeMillis()}.m4a")
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }

            recorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioEncodingBitRate(32000)
                setAudioSamplingRate(22050)
                setOutputFile(outFile.absolutePath)
                prepare()
                start()
            }

            mediaRecorder = recorder
            recordingFile = outFile
            result.success(true)
        } catch (e: Exception) {
            releaseRecorder(deleteFile = true)
            result.error("RECORD_ERROR", e.message ?: "Could not start microphone", null)
        }
    }

    private fun handleStopRecording(result: MethodChannel.Result) {
        val recorder = mediaRecorder
        val outFile = recordingFile
        if (recorder == null || outFile == null) {
            result.error("NOT_RECORDING", "No active recording found", null)
            return
        }

        try {
            recorder.stop()
        } catch (_: Exception) {
            // Short tap before frames flushed; still check file bytes cleanly.
        } finally {
            try {
                recorder.release()
            } catch (_: Exception) {}
            mediaRecorder = null
        }

        try {
            if (!outFile.exists() || outFile.length() == 0L) {
                outFile.delete()
                recordingFile = null
                result.error("EMPTY_AUDIO", "Recorded audio was empty. Hold mic slightly longer.", null)
                return
            }
            val bytes = outFile.readBytes()
            outFile.delete()
            recordingFile = null
            val b64 = Base64.encodeToString(bytes, Base64.NO_WRAP)
            result.success("data:audio/mp4;base64,$b64")
        } catch (e: Exception) {
            result.error("READ_ERROR", e.message ?: "Failed to read recorded audio", null)
        }
    }

    private fun handlePlayAudio(source: String, result: MethodChannel.Result) {
        try {
            releasePlayer()
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )

            if (source.startsWith("data:")) {
                val commaIdx = source.indexOf(',')
                if (commaIdx == -1) {
                    player.release()
                    result.error("INVALID_DATA_URI", "Malformed audio data URI", null)
                    return
                }
                val header = source.substring(0, commaIdx).lowercase()
                val ext = when {
                    header.contains("webm") -> ".webm"
                    header.contains("ogg") -> ".ogg"
                    header.contains("wav") -> ".wav"
                    else -> ".m4a"
                }
                val b64 = source.substring(commaIdx + 1)
                val bytes = Base64.decode(b64, Base64.DEFAULT)
                val temp = File(cacheDir, "play_${System.currentTimeMillis()}$ext")
                temp.writeBytes(bytes)
                playbackTempFile = temp
                player.setDataSource(temp.absolutePath)
            } else {
                player.setDataSource(source)
            }

            var resolved = false
            player.setOnPreparedListener { mp ->
                mp.start()
                if (!resolved) {
                    resolved = true
                    result.success((mp.duration / 1000).coerceAtLeast(1))
                }
            }
            player.setOnCompletionListener {
                runOnUiThread {
                    methodChannel?.invokeMethod("onPlaybackCompleted", null)
                }
                releasePlayer()
            }
            player.setOnErrorListener { _, what, extra ->
                if (!resolved) {
                    resolved = true
                    result.error("PLAYBACK_ERROR", "MediaPlayer error ($what/$extra)", null)
                } else {
                    runOnUiThread {
                        methodChannel?.invokeMethod("onPlaybackError", "Playback stopped ($what)")
                    }
                }
                releasePlayer()
                true
            }

            mediaPlayer = player
            player.prepareAsync()
        } catch (e: Exception) {
            releasePlayer()
            result.error("PLAYBACK_ERROR", e.message ?: "Unable to play audio", null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val pending = pendingRecordResult
            pendingRecordResult = null
            if (pending != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    beginRecording(pending)
                } else {
                    pending.error(
                        "PERMISSION_DENIED",
                        "Microphone permission is required to record voice messages.",
                        null
                    )
                }
            }
        }
    }

    private fun releaseRecorder(deleteFile: Boolean) {
        try {
            mediaRecorder?.apply {
                try {
                    stop()
                } catch (_: Exception) {}
                release()
            }
        } catch (_: Exception) {}
        mediaRecorder = null
        if (deleteFile) {
            try {
                recordingFile?.delete()
            } catch (_: Exception) {}
            recordingFile = null
        }
    }

    private fun releasePlayer() {
        try {
            mediaPlayer?.apply {
                try {
                    if (isPlaying) stop()
                } catch (_: Exception) {}
                release()
            }
        } catch (_: Exception) {}
        mediaPlayer = null
        try {
            playbackTempFile?.delete()
        } catch (_: Exception) {}
        playbackTempFile = null
    }

    override fun onDestroy() {
        releaseRecorder(deleteFile = true)
        releasePlayer()
        super.onDestroy()
    }
}
