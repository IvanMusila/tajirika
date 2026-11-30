import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _pinKey = 'tajirika_pin';
  static const String _pinSetKey = 'tajirika_pin_set';
  static const String _onboardedKey = 'tajirika_onboarded';
  static const String _smsAutoSyncKey = 'tajirika_sms_auto_sync';
  static const String _alertsKey = 'tajirika_spending_alerts';
  static const String _lastSyncedKey = 'tajirika_last_synced';

  // PIN
  static Future<void> savePin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, pin);
    await prefs.setBool(_pinSetKey, true);
  }

  static Future<String?> getPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pinKey);
  }

  static Future<bool> isPinSet() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_pinSetKey) ?? false;
  }

  // Onboarding
  static Future<void> setOnboarded() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardedKey, true);
  }

  static Future<bool> isOnboarded() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardedKey) ?? false;
  }

  // Preferences
  static Future<bool> getSmsAutoSync() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_smsAutoSyncKey) ?? true;
  }

  static Future<void> setSmsAutoSync(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_smsAutoSyncKey, value);
  }

  static Future<bool> getSpendingAlerts() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_alertsKey) ?? true;
  }

  static Future<void> setSpendingAlerts(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_alertsKey, value);
  }

  static Future<DateTime?> getLastSynced() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_lastSyncedKey);
    return s == null ? null : DateTime.tryParse(s);
  }

  static Future<void> setLastSynced(DateTime value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSyncedKey, value.toIso8601String());
  }

  // Clear all local data (PIN, onboarding, preferences)
  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
