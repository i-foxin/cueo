import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

typedef SpeechLocale = ({String id, String name});

/// Continuous speech recognition for voice follow.
abstract class SpeechEngine {
  /// Asks for permission and checks that recognition exists on this phone.
  Future<bool> prepare();

  /// Reports the running transcript until [stop], or [onLost] if recognition
  /// keeps failing.
  Future<void> listen(
      {String? localeId,
      required ValueChanged<String> onWords,
      required VoidCallback onLost});
  Future<void> stop();
  Future<List<SpeechLocale>> locales();
}

/// Replaced in tests.
SpeechEngine Function() createSpeechEngine = DeviceSpeechEngine.new;

/// The phone's own recogniser. It ends a session after a pause in speech, so
/// sessions are restarted until [stop] is called.
class DeviceSpeechEngine implements SpeechEngine {
  final _speech = SpeechToText();
  bool _ready = false, _wanted = false;
  int _failures = 0;
  Timer? _retry;
  String? _locale;
  ValueChanged<String>? _onWords;
  VoidCallback? _onLost;

  static const _expected = {
    'error_no_match',
    'error_speech_timeout',
    'error_busy',
    'error_client'
  };

  @override
  Future<bool> prepare() async {
    if (_ready) return true;
    try {
      _ready = await _speech.initialize(onError: _error, onStatus: _status);
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  @override
  Future<void> listen(
      {String? localeId,
      required ValueChanged<String> onWords,
      required VoidCallback onLost}) async {
    _locale = localeId;
    _onWords = onWords;
    _onLost = onLost;
    _wanted = true;
    _failures = 0;
    await _begin();
  }

  Future<void> _begin() async {
    if (!_wanted || !_ready || _speech.isListening) return;
    try {
      await _speech.listen(
          onResult: (result) {
            if (!_wanted || result.recognizedWords.isEmpty) return;
            _failures = 0;
            _onWords?.call(result.recognizedWords);
          },
          listenOptions: SpeechListenOptions(
              partialResults: true,
              cancelOnError: false,
              listenMode: ListenMode.dictation,
              localeId: _locale,
              listenFor: const Duration(minutes: 30),
              pauseFor: const Duration(seconds: 30)));
      // stop() may have been called while the session was starting.
      if (!_wanted) await _speech.stop();
    } catch (_) {
      _failed();
    }
  }

  void _status(String status) {
    if (!_wanted) return;
    if (status == SpeechToText.doneStatus ||
        status == SpeechToText.notListeningStatus) {
      _again();
    }
  }

  void _error(SpeechRecognitionError error) {
    if (!_wanted) return;
    // Silence and a busy recogniser are normal between sentences.
    _expected.contains(error.errorMsg) ? _again() : _failed();
  }

  void _failed() {
    if (++_failures >= 4) {
      _wanted = false;
      _retry?.cancel();
      _onLost?.call();
    } else {
      _again();
    }
  }

  void _again() {
    _retry?.cancel();
    _retry = Timer(Duration(milliseconds: 120 + 500 * _failures), _begin);
  }

  @override
  Future<void> stop() async {
    _wanted = false;
    _retry?.cancel();
    try {
      await _speech.stop();
    } catch (_) {/* Not listening. */}
  }

  @override
  Future<List<SpeechLocale>> locales() async {
    if (!await prepare()) return const [];
    try {
      final list = [
        for (final locale in await _speech.locales())
          (id: locale.localeId, name: locale.name)
      ];
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    } catch (_) {
      return const [];
    }
  }
}
