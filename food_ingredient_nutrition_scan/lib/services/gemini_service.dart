import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/product_info.dart';
import '../state/session.dart';

class GeminiInsights {
  final List<String> reasons;
  final List<String> suggestions;
  final String exerciseEquivalent;
  final bool isDietMismatch;
  final String alertMessage;

  GeminiInsights({
    required this.reasons,
    required this.suggestions,
    required this.exerciseEquivalent,
    required this.isDietMismatch,
    required this.alertMessage,
  });
}

class GeminiService {
  static final GeminiService instance = GeminiService._();
  GeminiService._();

  GenerativeModel? _model;

  void _init() {
    if (_model != null) return;
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    if (apiKey == null || apiKey.isEmpty) return;

    _model = GenerativeModel(
      model: 'gemini-flash-latest', // Using flash-latest for lower latency and better API compatibility
      apiKey: apiKey,
    );
  }

  bool get isReady => dotenv.env['GEMINI_API_KEY']?.isNotEmpty == true;

  Future<GeminiInsights?> generateProductInsights(ProductInfo product) async {
    _init();
    if (_model == null) return null;

    final conditions = Session.instance.healthConditions;
    final userProfileStr = conditions.isEmpty ? 'None' : conditions.join(', ');
    final langCode = Session.instance.ttsLanguage;

    final prompt = '''
You are an expert AI Dietitian analyzing a scanned food product.
CRITICAL INSTRUCTION: You MUST translate and write your ENTIRE response in the language corresponding to the locale code: $langCode. Do NOT use English unless the locale is en-US.

User Profile (Dietary Restrictions & Allergies): $userProfileStr
Product Name: ${product.displayName}
Brand: ${product.displayBrand}
Nutrition per 100g: Calories: ${product.caloriesKcal ?? 'Unknown'}, Protein: ${product.proteinG ?? 'Unknown'}g, Sugar: ${product.sugarG ?? 'Unknown'}g, Fat: ${product.fatG ?? 'Unknown'}g, Salt: ${product.saltG ?? 'Unknown'}g.
Allergens: ${product.allergens.isEmpty ? 'None' : product.allergens.join(', ')}
Ingredients: ${product.ingredientsText ?? 'Unknown'}

Provide four things formatted exactly as requested, separated by "|||":
1. 2-3 short bullet points (max 1 sentence each) on why this is healthy or unhealthy.
2. 2 short suggestions for healthier alternatives or moderation advice.
3. A short fitness equivalent to burn off the 100g calories (e.g., "🔥 15 mins of brisk walking").
4. If this product violates the User's Dietary Restrictions/Allergies (e.g., has nuts but user has Nut Allergy, or high sugar and user is Diabetic), reply exactly with "ALERT: <short summary of danger>". If it is completely safe for their profile, reply exactly with "SAFE".

Format:
Reason 1
Reason 2
Reason 3 (optional)
|||
Suggestion 1
Suggestion 2
|||
🔥 X mins of [exercise]
|||
ALERT: [reason] OR SAFE
''';

    try {
      final response = await _model!.generateContent([Content.text(prompt)]);
      final text = response.text;
      if (text == null) return null;

      final parts = text.split('|||').map((s) => s.trim()).toList();
      if (parts.length < 4) return null;

      final reasons = parts[0].split('\n').map((s) => s.replaceFirst(RegExp(r'^[-\*\d\.]+\s*'), '').trim()).where((s) => s.isNotEmpty).toList();
      final suggestions = parts[1].split('\n').map((s) => s.replaceFirst(RegExp(r'^[-\*\d\.]+\s*'), '').trim()).where((s) => s.isNotEmpty).toList();
      final exercise = parts[2].trim();
      
      final alertRaw = parts[3].trim();
      final isDietMismatch = alertRaw.toUpperCase().startsWith('ALERT');
      final alertMessage = isDietMismatch ? alertRaw.replaceFirst(RegExp(r'^ALERT:?\s*'), '').trim() : '';

      return GeminiInsights(
        reasons: reasons,
        suggestions: suggestions,
        exerciseEquivalent: exercise,
        isDietMismatch: isDietMismatch,
        alertMessage: alertMessage,
      );
    } catch (e) {
      debugPrint('Gemini generateProductInsights error: $e');
      return null;
    }
  }

  ChatSession? startChatWithProduct(ProductInfo product) {
    _init();
    if (_model == null) return null;

    final conditions = Session.instance.healthConditions;
    final userProfileStr = conditions.isEmpty ? 'None' : conditions.join(', ');
    final langCode = Session.instance.ttsLanguage;

    final systemInstruction = '''
You are NutriScan AI, an expert, friendly dietitian chatbot built into a mobile app.
CRITICAL INSTRUCTION: You MUST translate and write your ENTIRE response in the language corresponding to the locale code: $langCode. Do NOT use English unless the locale is en-US.

The user just scanned the following product:
Name: ${product.displayName}
Brand: ${product.displayBrand}
Nutrition per 100g: Calories: ${product.caloriesKcal}, Protein: ${product.proteinG}g, Sugar: ${product.sugarG}g, Fat: ${product.fatG}g, Salt: ${product.saltG}g.
Allergens: ${product.allergens.isEmpty ? 'None' : product.allergens.join(', ')}
Ingredients: ${product.ingredientsText ?? 'Unknown'}

CRITICAL - The user has the following Health Profile conditions: $userProfileStr
If this product violates their profile, make sure to gently warn them.

Guidelines:
1. Always base your answers on this product's data when relevant.
2. Keep your answers concise, mobile-friendly (1-3 very short paragraphs), and encouraging.
3. You can answer generic nutrition questions too.
4. If they ask about medical conditions (diabetes, keto, pregnancy), provide a gentle disclaimer but give the best nutritional perspective you can on the ingredients.
''';

    // Gemini 1.5 allows passing system instructions in the model config, 
    // but the flutter google_generative_ai currently passes system instructions via the GenerativeModel constructor.
    // For simplicity with this version of the SDK, we will just send it as the first invisible history message.

    final chatModel = GenerativeModel(
      model: 'gemini-flash-latest',
      apiKey: dotenv.env['GEMINI_API_KEY']!,
      systemInstruction: Content.system(systemInstruction),
    );

    return chatModel.startChat();
  }
}
