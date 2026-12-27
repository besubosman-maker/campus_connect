import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'voice_audio_platform_stub.dart';

VoiceAudioPlatform createVoiceAudioPlatform() => _WebVoiceAudioPlatform();

class _WebVoiceAudioPlatform implements VoiceAudioPlatform {
  JSObject? _mediaStream;
  JSObject? _mediaRecorder;
  final List<JSAny?> _chunks = [];
  String _mimeType = 'audio/webm';
  Completer<String>? _stopCompleter;

  JSObject? _audioElement;
  Timer? _progressTimer;

  String _pickBestMimeType() {
    final mrCtor = globalContext['MediaRecorder'] as JSObject?;
    if (mrCtor == null) return 'audio/webm';
    const candidates = [
      'audio/webm;codecs=opus',
      'audio/webm',
      'audio/mp4',
      'audio/ogg;codecs=opus',
    ];
    for (final candidate in candidates) {
      try {
        final supported = mrCtor.callMethod<JSBoolean>(
          'isTypeSupported'.toJS,
          candidate.toJS,
        );
        if (supported.toDart) return candidate;
      } catch (_) {}
    }
    return 'audio/webm';
  }

  void _stopTracks() {
    final stream = _mediaStream;
    _mediaStream = null;
    if (stream == null) return;
    try {
      final tracks = stream.callMethod<JSArray<JSAny?>>('getTracks'.toJS).toDart;
      for (final track in tracks) {
        if (track.isA<JSObject>()) {
          (track as JSObject).callMethod<JSAny?>('stop'.toJS);
        }
      }
    } catch (_) {}
  }

  @override
  Future<void> startRecording() async {
    await cancelRecording();

    final navigator = globalContext['navigator'] as JSObject?;
    final mediaDevices = navigator?['mediaDevices'] as JSObject?;
    if (mediaDevices == null) {
      throw Exception(
        'Microphone access requires HTTPS or localhost in a modern browser.',
      );
    }

    final mrCtor = globalContext['MediaRecorder'] as JSFunction?;
    if (mrCtor == null) {
      throw Exception('Browser MediaRecorder is not available here.');
    }

    try {
      final promise = mediaDevices.callMethod<JSPromise<JSObject>>(
        'getUserMedia'.toJS,
        {'audio': true}.jsify(),
      );
      final stream = await promise.toDart;
      _mediaStream = stream;
      _chunks.clear();
      _mimeType = _pickBestMimeType();

      JSObject recorder;
      try {
        recorder = mrCtor.callAsConstructor<JSObject>(
          stream,
          {'mimeType': _mimeType}.jsify(),
        );
      } catch (_) {
        recorder = mrCtor.callAsConstructor<JSObject>(stream);
        _mimeType = 'audio/webm';
      }

      recorder['ondataavailable'] = ((JSObject event) {
        final chunk = event['data'];
        if (chunk != null && !chunk.isUndefinedOrNull) {
          try {
            final size = ((chunk as JSObject)['size'] as JSNumber?)?.toDartInt ?? 0;
            if (size > 0) {
              _chunks.add(chunk);
            }
          } catch (_) {
            _chunks.add(chunk);
          }
        }
      }).toJS;

      recorder['onstop'] = ((JSAny? _) {
        unawaited(_finalizeRecordedChunks());
      }).toJS;

      _mediaRecorder = recorder;
      recorder.callMethod<JSAny?>('start'.toJS, 250.toJS);
    } catch (e) {
      _stopTracks();
      _mediaRecorder = null;
      final msg = e.toString();
      if (msg.contains('NotAllowedError') || msg.contains('Permission')) {
        throw Exception(
          'Microphone permission blocked. Allow mic access in browser address bar and try again.',
        );
      }
      if (msg.contains('NotFoundError')) {
        throw Exception('No microphone detected on this device.');
      }
      throw Exception('Could not access microphone: $msg');
    }
  }

  Future<void> _finalizeRecordedChunks() async {
    final completer = _stopCompleter;
    _stopCompleter = null;
    _stopTracks();
    _mediaRecorder = null;

    if (completer == null || completer.isCompleted) return;
    if (_chunks.isEmpty) {
      completer.completeError(
        Exception('No microphone sound captured. Speak for at least 1 second.'),
      );
      return;
    }

    try {
      final blobCtor = globalContext['Blob'] as JSFunction;
      final baseMime = _mimeType.split(';').first;
      final blob = blobCtor.callAsConstructor<JSObject>(
        _chunks.toJS,
        {'type': baseMime}.jsify(),
      );
      final buffer = await blob
          .callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS)
          .toDart;
      final bytes = buffer.toDart.asUint8List();
      _chunks.clear();
      if (bytes.isEmpty) {
        completer.completeError(Exception('Recorded audio was empty.'));
        return;
      }
      completer.complete('data:$baseMime;base64,${base64Encode(bytes)}');
    } catch (e) {
      completer.completeError(Exception('Could not encode audio: $e'));
    }
  }

  @override
  Future<String> stopRecording() async {
    final recorder = _mediaRecorder;
    if (recorder == null) {
      throw Exception('No active recording found.');
    }

    final state = (recorder['state'] as JSString?)?.toDart ?? '';
    if (state == 'inactive') {
      _stopTracks();
      _mediaRecorder = null;
      throw Exception('Recording already stopped.');
    }

    final completer = Completer<String>();
    _stopCompleter = completer;
    try {
      recorder.callMethod<JSAny?>('stop'.toJS);
    } catch (e) {
      _stopCompleter = null;
      _stopTracks();
      _mediaRecorder = null;
      throw Exception('Failed to stop recording: $e');
    }

    return completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        _stopTracks();
        _mediaRecorder = null;
        throw Exception('Timed out saving recorded voice note.');
      },
    );
  }

  @override
  Future<void> cancelRecording() async {
    _stopCompleter = null;
    final recorder = _mediaRecorder;
    _mediaRecorder = null;
    if (recorder != null) {
      try {
        final state = (recorder['state'] as JSString?)?.toDart ?? '';
        if (state != 'inactive') {
          recorder.callMethod<JSAny?>('stop'.toJS);
        }
      } catch (_) {}
    }
    _chunks.clear();
    _stopTracks();
  }

  @override
  Future<void> playAudio({
    required String source,
    required void Function(int positionSeconds) onProgress,
    required void Function() onComplete,
    required void Function(String message) onError,
  }) async {
    await stopAudio();

    final audioCtor = globalContext['Audio'] as JSFunction?;
    if (audioCtor == null) {
      onError('Browser audio playback is unavailable.');
      return;
    }

    try {
      final audio = audioCtor.callAsConstructor<JSObject>(source.toJS);
      _audioElement = audio;

      audio['onended'] = ((JSAny? _) {
        _progressTimer?.cancel();
        _progressTimer = null;
        if (identical(_audioElement, audio)) {
          _audioElement = null;
          onComplete();
        }
      }).toJS;

      audio['onerror'] = ((JSAny? _) {
        _progressTimer?.cancel();
        _progressTimer = null;
        if (identical(_audioElement, audio)) {
          _audioElement = null;
          onError('Could not decode or play this voice message.');
        }
      }).toJS;

      final playPromise = audio.callMethod<JSPromise<JSAny?>>('play'.toJS);
      await playPromise.toDart;

      _progressTimer = Timer.periodic(const Duration(milliseconds: 350), (timer) {
        if (!identical(_audioElement, audio)) {
          timer.cancel();
          return;
        }
        try {
          final currentTime = (audio['currentTime'] as JSNumber?)?.toDartDouble ?? 0.0;
          onProgress(currentTime.floor());
        } catch (_) {}
      });
    } catch (e) {
      await stopAudio();
      onError('Audio playback blocked or failed: $e');
    }
  }

  @override
  Future<void> stopAudio() async {
    _progressTimer?.cancel();
    _progressTimer = null;
    final audio = _audioElement;
    _audioElement = null;
    if (audio != null) {
      try {
        audio.callMethod<JSAny?>('pause'.toJS);
        audio['currentTime'] = 0.toJS;
      } catch (_) {}
    }
  }
}
