import 'dart:io';

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

class BarcodeFromImage {
  Future<String?> scanFileForNumericBarcode(File file) async {
    final scanner = BarcodeScanner(formats: [BarcodeFormat.all]);
    try {
      final input = InputImage.fromFilePath(file.path);
      final barcodes = await scanner.processImage(input);
      for (final b in barcodes) {
        var raw = (b.rawValue ?? b.displayValue ?? '').trim();
        raw = raw.replaceAll(RegExp(r'\D'), ''); // Strip all non-digits e.g. ]C1 prefixes
        if (raw.length >= 8 && raw.length <= 14) return raw;
      }
      return null;
    } finally {
      await scanner.close();
    }
  }
}

