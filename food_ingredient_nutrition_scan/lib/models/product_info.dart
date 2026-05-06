class ProductInfo {
  ProductInfo({
    required this.barcode,
    required this.name,
    required this.brand,
    required this.imageUrl,
    required this.caloriesKcal,
    required this.sugarG,
    required this.fatG,
    required this.saltG,
    required this.proteinG,
    required this.ingredientsText,
    required this.allergens,
    this.ecoScoreGrade,
    this.nutriScoreGrade,
  });

  final String barcode;
  final String name;
  final String brand;
  final String? imageUrl;
  final double? caloriesKcal;
  final double? sugarG;
  final double? fatG;
  final double? saltG;
  final double? proteinG;
  final String? ingredientsText;
  final List<String> allergens;
  final String? ecoScoreGrade;
  final String? nutriScoreGrade;

  String get displayName => name.trim().isEmpty ? 'Unknown product' : name;
  String get displayBrand => brand.trim().isEmpty ? 'Unknown brand' : brand;

  ProductInfo copyWith({
    String? barcode,
    String? name,
    String? brand,
    String? imageUrl,
    double? caloriesKcal,
    double? sugarG,
    double? fatG,
    double? saltG,
    double? proteinG,
    String? ingredientsText,
    List<String>? allergens,
    String? ecoScoreGrade,
    String? nutriScoreGrade,
  }) {
    return ProductInfo(
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      imageUrl: imageUrl ?? this.imageUrl,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
      sugarG: sugarG ?? this.sugarG,
      fatG: fatG ?? this.fatG,
      saltG: saltG ?? this.saltG,
      proteinG: proteinG ?? this.proteinG,
      ingredientsText: ingredientsText ?? this.ingredientsText,
      allergens: allergens ?? this.allergens,
      ecoScoreGrade: ecoScoreGrade ?? this.ecoScoreGrade,
      nutriScoreGrade: nutriScoreGrade ?? this.nutriScoreGrade,
    );
  }
}

