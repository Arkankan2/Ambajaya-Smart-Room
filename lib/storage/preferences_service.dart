import 'package:shared_preferences/shared_preferences.dart';

/// Satuan suhu tampilan pada UI.
enum TemperatureUnit {
  celsius('C', '°C'),
  fahrenheit('F', '°F');

  const TemperatureUnit(this.code, this.symbol);
  final String code;
  final String symbol;

  static TemperatureUnit fromCode(String? code) {
    if (code?.toUpperCase() == 'F') return TemperatureUnit.fahrenheit;
    return TemperatureUnit.celsius;
  }

  double convertFromCelsius(double celsius) {
    if (this == TemperatureUnit.fahrenheit) {
      return (celsius * 9.0 / 5.0) + 32.0;
    }
    return celsius;
  }
}

/// Snapshot preferensi lokal pengguna.
class UserPreferencesData {
  const UserPreferencesData({
    this.weatherCity = 'Jakarta',
    this.temperatureUnit = TemperatureUnit.celsius,
    this.alertsEnabled = true,
  });

  final String weatherCity;
  final TemperatureUnit temperatureUnit;
  final bool alertsEnabled;

  UserPreferencesData copyWith({
    String? weatherCity,
    TemperatureUnit? temperatureUnit,
    bool? alertsEnabled,
  }) {
    return UserPreferencesData(
      weatherCity: weatherCity ?? this.weatherCity,
      temperatureUnit: temperatureUnit ?? this.temperatureUnit,
      alertsEnabled: alertsEnabled ?? this.alertsEnabled,
    );
  }
}

/// Kontrak penyimpanan preferensi lokal agar terpisah dari UI dan mudah diuji.
abstract class PreferencesStore {
  Future<UserPreferencesData> load();
  Future<void> setWeatherCity(String city);
  Future<void> setTemperatureUnit(TemperatureUnit unit);
  Future<void> setAlertsEnabled(bool enabled);
}

/// Implementasi `shared_preferences` untuk menyimpan minimal 3 preferensi pengguna:
/// kota pembanding cuaca, satuan suhu (°C/°F), dan status notifikasi peringatan.
class PreferencesService implements PreferencesStore {
  PreferencesService({SharedPreferences? prefs}) : _injectedPrefs = prefs;

  static const String keyWeatherCity = 'pref_weather_city';
  static const String keyTempUnit = 'pref_temp_unit';
  static const String keyAlertsEnabled = 'pref_alerts_enabled';

  final SharedPreferences? _injectedPrefs;
  SharedPreferences? _cachedPrefs;

  Future<SharedPreferences> _getPrefs() async {
    if (_injectedPrefs != null) return _injectedPrefs;
    return _cachedPrefs ??= await SharedPreferences.getInstance();
  }

  @override
  Future<UserPreferencesData> load() async {
    final prefs = await _getPrefs();
    return UserPreferencesData(
      weatherCity: prefs.getString(keyWeatherCity) ?? 'Jakarta',
      temperatureUnit: TemperatureUnit.fromCode(prefs.getString(keyTempUnit)),
      alertsEnabled: prefs.getBool(keyAlertsEnabled) ?? true,
    );
  }

  @override
  Future<void> setWeatherCity(String city) async {
    final prefs = await _getPrefs();
    await prefs.setString(keyWeatherCity, city);
  }

  @override
  Future<void> setTemperatureUnit(TemperatureUnit unit) async {
    final prefs = await _getPrefs();
    await prefs.setString(keyTempUnit, unit.code);
  }

  @override
  Future<void> setAlertsEnabled(bool enabled) async {
    final prefs = await _getPrefs();
    await prefs.setBool(keyAlertsEnabled, enabled);
  }
}
