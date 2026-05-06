import 'package:shared_preferences/shared_preferences.dart';

class Session {
  static final Session instance = Session._();
  Session._();

  static const _key = 'session_display_name';
  static const _condKey = 'session_health_conds';
  static const _langKey = 'session_tts_language';

  String? displayName;
  List<String> healthConditions = [];
  String ttsLanguage = 'en-US';

  /// Loads saved name from SharedPreferences. Call once at app start.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    displayName = (saved != null && saved.trim().isNotEmpty) ? saved.trim() : null;
    healthConditions = prefs.getStringList(_condKey) ?? [];
    ttsLanguage = prefs.getString(_langKey) ?? 'en-US';
  }

  /// Persists the current displayName. Call after updating it.
  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    if (displayName == null || displayName!.trim().isEmpty) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, displayName!.trim());
    }
    await prefs.setStringList(_condKey, healthConditions);
    await prefs.setString(_langKey, ttsLanguage);
  }
}
