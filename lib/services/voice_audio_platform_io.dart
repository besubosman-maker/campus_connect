import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'voice_audio_platform_stub.dart';

VoiceAudioPlatform createVoiceAudioPlatform() => _IoVoiceAudioPlatform();

class _IoVoiceAudioPlatform implements VoiceAudioPlatform {
  static const MethodChannel _channel = MethodChannel('ethioconnect/voice_audio');

  Timer? _progressTimer;
  void Function()? _onComplete;
  void Function(String message)? _onError;
  bool _handlerRegistered = false;

  void _ensureHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onPlaybackCompleted') {
        _progressTimer?.cancel();
        _progressTimer = null;
        _onComplete?.call();
      } else if (call.method == 'onPlaybackError') {
        _progressTimer?.cancel();
        _progressTimer = null;
        _onError?.call(call.arguments?.toString() ?? 'Audio playback failed');
      }
    });
  }

  @override
  Future<void> startRecording() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError(
        'Voice recording natively works on Android and Chrome/Edge Web.',
      );
    }
    try {
      await _channel.invokeMethod<dynamic>('startRecording');
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'Could not start microphone recording.');
    }
  }

  @override
  Future<String> stopRecording() async {
    try {
      final result = await _channel.invokeMethod<String>('stopRecording');
      if (result == null || result.isEmpty) {
        throw Exception('No audio data captured.');
      }
      return result;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'Could not finish recording.');
    }
  }

  @override
  Future<void> cancelRecording() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('cancelRecording');
    } catch (_) {}
  }

  @override
  Future<void> playAudio({
    required String source,
    required void Function(int positionSeconds) onProgress,
    required void Function() onComplete,
    required void Function(String message) onError,
  }) async {
    if (!Platform.isAndroid) {
      onError('Audio playback is available on Android and Chrome/Edge Web.');
      return;
    }
    _ensureHandler();
    _progressTimer?.cancel();
    _onComplete = onComplete;
    _onError = onError;

    try {
      final totalSeconds = await _channel.invokeMethod<int>(
            'playAudio',
            {'source': source},
          ) ??
          1;
      int elapsed = 0;
      _progressTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        elapsed++;
        if (elapsed <= totalSeconds) {
          onProgress(elapsed);
        } else {
          timer.cancel();
        }
      });
    } on PlatformException catch (e) {
      _progressTimer?.cancel();
      onError(e.message ?? 'Could not play voice message.');
    } catch (e) {
      _progressTimer?.cancel();
      onError('Could not play voice message: $e');
    }
  }

  @override
  Future<void> stopAudio() async {
    _progressTimer?.cancel();
    _progressTimer = null;
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stopAudio');
    } catch (_) {}
  }
}
