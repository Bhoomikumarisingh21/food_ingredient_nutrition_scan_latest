import 'package:flutter_tts/flutter_tts.dart';
import '../state/session.dart';

class VoiceService {
  VoiceService() : _tts = FlutterTts();

  final FlutterTts _tts;

  Future<void> speak(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    await _tts.stop();
    await _tts.setLanguage(Session.instance.ttsLanguage);
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);
    await _tts.speak(t);
  }
}

