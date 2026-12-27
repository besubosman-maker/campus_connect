import 'package:flutter/foundation.dart';
import 'voice_audio_platform_stub.dart';
import 'voice_audio_platform_stub.dart'
    if (dart.library.js_interop) 'voice_audio_platform_web.dart'
    if (dart.library.io) 'voice_audio_platform_io.dart' as platform_impl;

/// Real microphone voice recording and audio playback across Android and Chrome/Edge Web.
class VoiceAudioService {
  static final VoiceAudioPlatform _platform =
      platform_impl.createVoiceAudioPlatform();

  /// Maximum inline Firestore-safe voice audio payload (~650 KB encoded string).
  static const int maxVoiceDataUriLength = 650 * 1024;

  static final ValueNotifier<String?> activePlaybackMessageId =
      ValueNotifier<String?>(null);

  static bool isPlayableVoiceSource(String? mediaUrl) {
    if (mediaUrl == null) return false;
    final trimmed = mediaUrl.trim();
    if (trimmed.isEmpty || trimmed == 'simulated_audio_note') return false;
    return trimmed.startsWith('data:audio/') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('http://');
  }

  static Future<void> startRecording() => _platform.startRecording();

  static Future<String> stopRecording() async {
    final dataUri = await _platform.stopRecording();
    if (dataUri.length > maxVoiceDataUriLength) {
      throw Exception(
        'Voice note is too long for free storage. Keep voice messages under ~45 seconds.',
      );
    }
    return dataUri;
  }

  static Future<void> cancelRecording() => _platform.cancelRecording();

  static Future<void> play({
    required String messageId,
    required String source,
    required void Function(int positionSeconds) onProgress,
    required void Function() onComplete,
    required void Function(String message) onError,
  }) async {
    await stopPlayback();
    activePlaybackMessageId.value = messageId;

    await _platform.playAudio(
      source: source,
      onProgress: onProgress,
      onComplete: () {
        if (activePlaybackMessageId.value == messageId) {
          activePlaybackMessageId.value = null;
        }
        onComplete();
      },
      onError: (msg) {
        if (activePlaybackMessageId.value == messageId) {
          activePlaybackMessageId.value = null;
        }
        onError(msg);
      },
    );
  }

  static Future<void> stopPlayback() async {
    activePlaybackMessageId.value = null;
    await _platform.stopAudio();
  }
}
