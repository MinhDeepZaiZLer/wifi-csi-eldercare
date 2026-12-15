import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

/// Persistent non-sensitive preferences (Gateway URL, selected elderly ID).
class AppPreferences {
  static const _keyBaseUrl = 'eldercare_base_url';
  static const _keySelectedElderlyId = 'eldercare_selected_elderly_id';

  final SharedPreferences _prefs;

  AppPreferences(this._prefs);

  String getBaseUrl() {
    final stored = _prefs.getString(_keyBaseUrl);
    if (stored == null || stored.trim().isEmpty) {
      return AppConfig.defaultBaseUrl;
    }
    return stored.trim();
  }

  Future<void> setBaseUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    await _prefs.setString(_keyBaseUrl, normalized);
  }

  String? getSelectedElderlyId() => _prefs.getString(_keySelectedElderlyId);

  Future<void> setSelectedElderlyId(String? id) async {
    if (id == null) {
      await _prefs.remove(_keySelectedElderlyId);
    } else {
      await _prefs.setString(_keySelectedElderlyId, id);
    }
  }
}
