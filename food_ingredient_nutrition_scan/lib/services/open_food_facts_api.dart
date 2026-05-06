import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/product_info.dart';

class OpenFoodFactsApi {
  // We query multiple regional mirrors in priority order.
  // Many Indian products (e.g. ITC, Parle, Sunfeast) only exist on the
  // India mirror and not on the global world mirror.
  static const _mirrors = [
    'https://world.openfoodfacts.org',
    'https://in.openfoodfacts.org',    // India-specific database
    'https://world.openfoodfacts.net', // staging / broader dataset
  ];

  static const _fields = <String>[
    'product_name',
    'product_name_en',
    'product_name_hi',
    'brands',
    'image_url',
    'image_front_url',
    'ingredients_text',
    'allergens_tags',
    'nutriments',
    'countries_tags',
    'categories',
    'ecoscore_grade',
    'nutriscore_grade',
  ];

  Future<ProductInfo?> fetchByBarcode(String barcode) async {
    // Build a set of candidate barcodes to try.
    // Many Indian products use EAN-13 but are sometimes stored without
    // the leading zero, or vice-versa.
    final candidates = _buildCandidates(barcode);

    for (final mirror in _mirrors) {
      for (final code in candidates) {
        final product = await _fetch(mirror, code);
        if (product != null) {
          // Always return the *original* scanned barcode to the UI.
          return product.copyWith(barcode: barcode);
        }
      }
    }
    return null; // Genuinely not found – show proper error, no fake data.
  }

  /// Generates a small set of normalised barcodes to try.
  static Set<String> _buildCandidates(String barcode) {
    final s = barcode.replaceAll(RegExp(r'\D'), '');
    return <String>{
      s,
      // UPC-A (12) → EAN-13 by prepending 0
      if (s.length == 12) '0$s',
      // EAN-13 starting with 0 → UPC-A (drop leading 0)
      if (s.length == 13 && s.startsWith('0')) s.substring(1),
      // Sometimes stored as 14-digit GTIN with leading zeros
      if (s.length < 14) s.padLeft(14, '0'),
      if (s.length < 13) s.padLeft(13, '0'),
    };
  }

  Future<ProductInfo?> _fetch(String mirror, String barcode) async {
    try {
      final uri = Uri.parse('$mirror/api/v2/product/$barcode?fields=${_fields.join(",")}');
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'NutriScan-HackHorizon/1.0 (educational project)'},
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode != 200) return null;

      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['status'] != 1) return null;

      final product = decoded['product'];
      if (product is! Map<String, dynamic>) return null;

      final nutriments = product['nutriments'];
      final nutrimentsMap = nutriments is Map<String, dynamic>
          ? nutriments
          : const <String, dynamic>{};

      // --- Allergens ---
      final allergensTags = product['allergens_tags'];
      final allergens = <String>[];
      if (allergensTags is List) {
        for (final a in allergensTags) {
          if (a is String && a.trim().isNotEmpty) {
            allergens.add(a.replaceAll('en:', '').replaceAll('_', ' '));
          }
        }
      }

      // --- Name (try multiple language fields) ---
      final name = _firstNonEmpty([
        product['product_name'] as String?,
        product['product_name_en'] as String?,
        product['product_name_hi'] as String?,
      ]);
      if (name.isEmpty) return null; // No usable name → treat as not found

      // --- Image ---
      final imageUrl = _firstNonEmpty([
        product['image_front_url'] as String?,
        product['image_url'] as String?,
      ]);

      return ProductInfo(
        barcode: barcode,
        name: name,
        brand: (product['brands'] as String?) ?? '',
        imageUrl: imageUrl.isEmpty ? null : imageUrl,
        caloriesKcal: _readCaloriesKcal100g(nutrimentsMap),
        sugarG:    _readDouble(nutrimentsMap, keys: const ['sugars_100g', 'sugars', 'sugar_100g', 'sugar']),
        fatG:      _readDouble(nutrimentsMap, keys: const ['fat_100g', 'fat', 'lipid_100g', 'lipid']),
        saltG:     _readSaltG100g(nutrimentsMap),
        proteinG:  _readDouble(nutrimentsMap, keys: const ['proteins_100g', 'proteins', 'protein_100g', 'protein']),
        ingredientsText: (product['ingredients_text'] as String?),
        allergens: allergens,
        ecoScoreGrade: product['ecoscore_grade']?.toString(),
        nutriScoreGrade: product['nutriscore_grade']?.toString(),
      );
    } catch (_) {
      return null; // Network / parse error — try next mirror
    }
  }

  static String _firstNonEmpty(List<String?> options) {
    for (final s in options) {
      if (s != null && s.trim().isNotEmpty) return s.trim();
    }
    return '';
  }

  // ─── Nutriment helpers ───────────────────────────────────────────────

  static double? _toDouble(Object? v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  static double? _readDouble(Map<String, dynamic> nutriments, {required List<String> keys}) {
    for (final k in keys) {
      final v = _toDouble(nutriments[k]);
      if (v != null) return v;
    }
    return null;
  }

  static double? _readCaloriesKcal100g(Map<String, dynamic> nutriments) {
    final kcal = _readDouble(nutriments, keys: const [
      'energy-kcal_100g',
      'energy-kcal',
      'energy_kcal_100g',
      'energy_kcal',
    ]);
    if (kcal != null) return kcal;

    // Fallback: kJ → kcal
    final kj = _readDouble(nutriments, keys: const ['energy_100g', 'energy']);
    if (kj == null) return null;
    return kj / 4.184;
  }

  static double? _readSaltG100g(Map<String, dynamic> nutriments) {
    final salt = _readDouble(nutriments, keys: const ['salt_100g', 'salt']);
    if (salt != null) return salt;
    // Fallback: sodium × 2.5 ≈ salt
    final sodium = _readDouble(nutriments, keys: const ['sodium_100g', 'sodium']);
    if (sodium == null) return null;
    return sodium * 2.5;
  }
}
