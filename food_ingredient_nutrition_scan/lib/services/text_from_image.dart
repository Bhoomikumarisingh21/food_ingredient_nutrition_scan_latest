import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class TextFromImage {
  Future<String?> scanFileForText(File file) async {
    final inputImage = InputImage.fromFile(file);
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);
      String fullText = recognizedText.text.trim();
      
      // Clean up multiple newlines or weird artifacts.
      fullText = fullText.replaceAll(RegExp(r'\n+'), ' ');
      
      return fullText.isEmpty ? null : fullText;
    } catch (e) {
      debugPrint('Text recognition error: $e');
      return null;
    } finally {
      textRecognizer.close();
    }
  }
}
