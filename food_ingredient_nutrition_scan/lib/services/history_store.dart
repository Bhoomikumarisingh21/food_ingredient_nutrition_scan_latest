import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/scan_record.dart';

class HistoryStore {
  static const _key = 'scan_history_v1';
  static const _maxItems = 50;

  Future<List<ScanRecord>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.trim().isEmpty) return [];

    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];

    return decoded
        .whereType<Map>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .map((m) => ScanRecord.fromJson(m))
        .toList();
  }

  Future<void> upsert(ScanRecord record) async {
    final items = await load();
    final idx = items.indexWhere((r) => r.barcode == record.barcode);
    if (idx >= 0) {
      items[idx] = record;
    } else {
      items.insert(0, record);
    }
    if (items.length > _maxItems) {
      items.removeRange(_maxItems, items.length);
    }
    await _save(items);
  }

  Future<void> toggleFavorite(String barcode) async {
    final items = await load();
    final idx = items.indexWhere((r) => r.barcode == barcode);
    if (idx < 0) return;
    final r = items[idx];
    items[idx] = ScanRecord(
      barcode: r.barcode,
      name: r.name,
      brand: r.brand,
      healthScore: r.healthScore,
      ratingLabel: r.ratingLabel,
      scannedAtMs: r.scannedAtMs,
      isFavorite: !r.isFavorite,
    );
    await _save(items);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  Future<void> _save(List<ScanRecord> items) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = items.map((e) => e.toJson()).toList();
    await prefs.setString(_key, jsonEncode(jsonList));
  }
}

