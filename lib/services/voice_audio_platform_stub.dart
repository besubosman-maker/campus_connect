import 'dart:async';

abstract class VoiceAudioPlatform {
  Future<void> startRecording();
  Future<String> stopRecording();
  Future<void> cancelRecording();
  Future<void> playAudio({
    required String source,
    required void Function(int positionSeconds) onProgress,
    required void Function() onComplete,
    required void Function(String message) onError,
  });
  Future<void> stopAudio();
}

VoiceAudioPlatform createVoiceAudioPlatform() => _StubVoiceAudioPlatform();

class _StubVoiceAudioPlatform implements VoiceAudioPlatform {
  @override
  Future<void> startRecording() {
    throw UnsupportedError('Microphone recording is not supported on this platform.');
  }

  @override
  Future<String> stopRecording() {
    throw UnsupportedError('Microphone recording is not supported on this platform.');
  }

  @override
  Future<void> cancelRecording() async {}

  @override
  Future<void> playAudio({
    required String source,
    required void Function(int positionSeconds) onProgress,
    required void Function() onComplete,
    required void Function(String message) onError,
  }) async {
    onError('Audio playback is not supported on this platform.');
  }

  @override
  Future<void> stopAudio() async {}
}
