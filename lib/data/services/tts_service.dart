import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import '../../core/utils/vietnamese_text_utils.dart';
import '../../domain/models/memory_verse.dart';

class TtsService {
  TtsService() : _tts = FlutterTts();

  final FlutterTts _tts;
  bool _initialized = false;
  bool _vietnameseAvailable = true;
  bool _isPlaying = false;
  int _runToken = 0;

  bool get isPlaying => _isPlaying;
  bool get vietnameseAvailable => _vietnameseAvailable;

  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  Stream<bool> get playingStream => _playingController.stream;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      final isViAvailable = await _tts.isLanguageAvailable('vi-VN');
      if (isViAvailable == true || isViAvailable == 1) {
        await _tts.setLanguage('vi-VN');
        _vietnameseAvailable = true;
      } else {
        final fallbackVi = await _tts.isLanguageAvailable('vi');
        if (fallbackVi == true || fallbackVi == 1) {
          await _tts.setLanguage('vi');
          _vietnameseAvailable = true;
        } else {
          _vietnameseAvailable = false;
        }
      }
      await _tts.setPitch(1.0);
    } catch (_) {
      _vietnameseAvailable = false;
    }
  }

  Future<void> speakVerse(
    MemoryVerse verse, {
    double rate = 0.85,
    bool readReference = true,
    int repeatCount = 1, // 0 = lặp vô hạn cho tới khi dừng
  }) async {
    await stop();
    await _ensureInitialized();

    final token = ++_runToken;
    _isPlaying = true;
    _playingController.add(true);

    // flutter_tts sử dụng thang 0.0–1.0 (0.5 thường là tốc độ chuẩn trên Android/iOS).
    final mappedRate = (rate * 0.52).clamp(0.25, 0.72);
    try {
      await _tts.setSpeechRate(mappedRate);
    } catch (_) {}

    final spokenText = readReference
        ? '${VietnameseTextUtils.formatReferenceForTts(verse.bookName, verse.chapter, verse.verse)}. ${verse.text}'
        : verse.text;

    var loopsDone = 0;
    while (token == _runToken) {
      try {
        await _tts.speak(spokenText);
      } catch (_) {
        break;
      }
      if (token != _runToken) break;
      loopsDone++;
      if (repeatCount > 0 && loopsDone >= repeatCount) break;
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    if (token == _runToken) {
      _isPlaying = false;
      _playingController.add(false);
    }
  }

  Future<void> stop() async {
    _runToken++;
    _isPlaying = false;
    _playingController.add(false);
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    await _playingController.close();
  }
}
