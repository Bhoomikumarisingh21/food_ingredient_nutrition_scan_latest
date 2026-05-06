import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';

void main() async {
  final apiKey = 'AIzaSyAUiavVwwP0ZM2mde1epKWYBU_9smPDnWk';
  final modelsToTest = ['gemini-2.5-flash', 'gemini-flash-latest', 'gemini-2.0-flash', 'gemini-1.5-flash', 'models/gemini-2.5-flash'];
  
  for (final modelStr in modelsToTest) {
    print('\nTesting model: $modelStr');
    final model = GenerativeModel(model: modelStr, apiKey: apiKey);
    try {
      final response = await model.generateContent([Content.text('Say "Hi"')]);
      print('Success! $modelStr replied: ${response.text}');
    } catch (e) {
      print('Error with $modelStr: $e');
    }
  }
}
