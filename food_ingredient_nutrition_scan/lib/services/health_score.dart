import 'package:flutter/material.dart';

class HealthScoreResult {
  const HealthScoreResult({
    required this.score,
    required this.label,
    required this.color,
    required this.reasons,
    required this.suggestions,
  });

  final int score; // 0-100
  final String label; // Good / Moderate / Avoid
  final Color color;
  final List<String> reasons;
  final List<String> suggestions;
}

HealthScoreResult computeHealthScore({
  required double? sugarG,
  required double? fatG,
  required double? saltG,
  required List<String> allergens,
}) {
  var score = 100;
  final reasons = <String>[];
  final suggestions = <String>[];

  if (sugarG == null && fatG == null && saltG == null && allergens.isEmpty) {
    score = 40;
    reasons.add('Missing nutritional data (macros not found).');
    suggestions.add('Check the physical label. This product lacks data in OpenFoodFacts.');
  }

  if (sugarG != null) {
    if (sugarG >= 15) {
      score -= 50;
      reasons.add('High sugar (${sugarG.toStringAsFixed(1)}g/100g)');
      suggestions.add('Pick a lower-sugar alternative (≤5g/100g).');
    } else if (sugarG >= 5) {
      score -= 20;
      reasons.add('Moderate sugar (${sugarG.toStringAsFixed(1)}g/100g)');
      suggestions.add('Consider a lower-sugar or diet option.');
    }
  }

  if (fatG != null) {
    if (fatG >= 15) {
      score -= 30;
      reasons.add('High fat (${fatG.toStringAsFixed(1)}g/100g)');
      suggestions.add('Look for baked or lower-fat variants.');
    } else if (fatG >= 5) {
      score -= 10;
      reasons.add('Moderate fat (${fatG.toStringAsFixed(1)}g/100g)');
    }
  }

  if (saltG != null) {
    if (saltG >= 1.2) {
      score -= 30;
      reasons.add('High salt (${saltG.toStringAsFixed(2)}g/100g)');
      suggestions.add('Try reduced-salt alternatives.');
    } else if (saltG >= 0.5) {
      score -= 10;
      reasons.add('Moderate salt (${saltG.toStringAsFixed(2)}g/100g)');
    }
  }

  final hasMajorAllergen = allergens.isNotEmpty;
  if (hasMajorAllergen) {
    score -= 10;
    reasons.add('Allergens listed: ${allergens.take(3).join(", ")}${allergens.length > 3 ? "…" : ""}');
    suggestions.add('If allergic, avoid or verify ingredients carefully.');
  }

  if (score < 0) score = 0;
  if (score > 100) score = 100;

  final label = score >= 70
      ? 'Good'
      : score >= 40
          ? 'Moderate'
          : 'Avoid';

  final color = score >= 70
      ? const Color(0xFF2E7D32)
      : score >= 40
          ? const Color(0xFFF9A825)
          : const Color(0xFFC62828);

  if (suggestions.isEmpty) {
    suggestions.add('Looks reasonable—still watch portion size.');
  }

  return HealthScoreResult(
    score: score,
    label: label,
    color: color,
    reasons: reasons,
    suggestions: suggestions,
  );
}

