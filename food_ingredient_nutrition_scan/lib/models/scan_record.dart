class ScanRecord {
  ScanRecord({
    required this.barcode,
    required this.name,
    required this.brand,
    required this.healthScore,
    required this.ratingLabel,
    required this.scannedAtMs,
    required this.isFavorite,
  });

  final String barcode;
  final String name;
  final String brand;
  final int healthScore;
  final String ratingLabel;
  final int scannedAtMs;
  final bool isFavorite;

  Map<String, Object?> toJson() => {
        'barcode': barcode,
        'name': name,
        'brand': brand,
        'healthScore': healthScore,
        'ratingLabel': ratingLabel,
        'scannedAtMs': scannedAtMs,
        'isFavorite': isFavorite,
      };

  static ScanRecord fromJson(Map<String, Object?> json) {
    return ScanRecord(
      barcode: (json['barcode'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      brand: (json['brand'] as String?) ?? '',
      healthScore: (json['healthScore'] as num?)?.toInt() ?? 0,
      ratingLabel: (json['ratingLabel'] as String?) ?? 'Unknown',
      scannedAtMs: (json['scannedAtMs'] as num?)?.toInt() ?? 0,
      isFavorite: (json['isFavorite'] as bool?) ?? false,
    );
  }
}

