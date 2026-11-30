import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Dettatura continua con il riconoscimento vocale di Android.
///
/// Android chiude l'ascolto dopo qualche secondo di silenzio: qui lo
/// riapriamo in automatico finché l'utente non preme stop.
class DictationController extends ChangeNotifier {
  DictationController({required this.onWords, required this.onStopped});

  /// Parole riconosciute (parziali o finali).
  final void Function(String words, bool isFinal) onWords;

  /// Dettatura terminata, con un eventuale messaggio per l'utente.
  final void Function(String? message) onStopped;

  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  bool active = false;
  bool _restartPending = false;
  int _emptySessions = 0;
  bool _gotWords = false;

  /// Livello del suono (per l'animazione del pulsante).
  double level = 0;

  /// Chiamata quando una sessione si chiude (prima del riavvio).
  VoidCallback? onSegmentEnd;

  Future<void> start() async {
    if (active) return;
    if (!_ready) {
      try {
        _ready = await _stt.initialize(onStatus: _onStatus, onError: _onError);
      } catch (e) {
        _ready = false;
      }
      if (!_ready) {
        onStopped('Riconoscimento vocale non disponibile. Controlla il permesso del microfono e che sia installata l\'app Google.');
        return;
      }
    }
    active = true;
    _emptySessions = 0;
    notifyListeners();
    await _listen();
  }

  Future<void> stop({String? message}) async {
    if (!active) return;
    active = false;
    _restartPending = false;
    level = 0;
    notifyListeners();
    try {
      await _stt.stop();
    } catch (_) {}
    onSegmentEnd?.call();
    onStopped(message);
  }

  Future<void> _listen() async {
    if (!active) return;
    _gotWords = false;
    try {
      await _stt.listen(
        onResult: _onResult,
        onSoundLevelChange: (l) {
          level = l;
          notifyListeners();
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
          pauseFor: const Duration(seconds: 6),
          listenFor: const Duration(minutes: 5),
        ),
      );
    } catch (e) {
      await stop(message: 'Errore microfono: $e');
    }
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!active) return;
    if (r.recognizedWords.trim().isNotEmpty) {
      _gotWords = true;
      _emptySessions = 0;
    }
    onWords(r.recognizedWords, r.finalResult);
  }

  void _onStatus(String status) {
    if (!active) return;
    if (status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus) {
      _scheduleRestart();
    }
  }

  void _onError(SpeechRecognitionError e) {
    if (!active) return;
    const benign = {'error_no_match', 'error_speech_timeout', 'error_busy', 'error_client'};
    if (e.errorMsg.contains('permission')) {
      stop(message: 'Serve il permesso del microfono (Impostazioni del telefono → App → D. Write Lab).');
    } else if (benign.contains(e.errorMsg) || !e.permanent) {
      _scheduleRestart();
    } else if (e.errorMsg == 'error_network' || e.errorMsg == 'error_server') {
      stop(message: 'Serve internet, oppure scarica la lingua italiana per l\'uso offline (Impostazioni → Google → Voce).');
    } else {
      stop(message: 'Dettatura interrotta (${e.errorMsg}).');
    }
  }

  void _scheduleRestart() {
    if (_restartPending || !active) return;
    _restartPending = true;
    onSegmentEnd?.call();
    if (!_gotWords) _emptySessions++;
    if (_emptySessions >= 8) {
      _restartPending = false;
      stop(message: 'Dettatura fermata: non sentivo più niente.');
      return;
    }
    Timer(const Duration(milliseconds: 250), () async {
      _restartPending = false;
      if (!active || _stt.isListening) return;
      await _listen();
    });
  }

  @override
  void dispose() {
    active = false;
    try {
      _stt.cancel();
    } catch (_) {}
    super.dispose();
  }
}
