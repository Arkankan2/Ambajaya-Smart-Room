import 'package:flutter/foundation.dart';
import '../models/sensor_model.dart';
import '../models/weather_model.dart';
import '../services/weather_api_service.dart';
import '../storage/local_database_helper.dart';
import '../storage/preferences_service.dart';

/// State management [ChangeNotifier] untuk pembanding suhu luar ruangan (Open-Meteo),
/// cache SQLite cuaca saat offline, preferensi kota (`shared_preferences`), dan POST laporan.
class WeatherProvider extends ChangeNotifier {
  WeatherProvider({
    OutdoorWeatherService? weatherService,
    PreferencesStore? preferencesStore,
    this.localDb,
  })  : _ownsService = weatherService == null,
        _weatherService = weatherService ?? WeatherApiService(),
        _preferencesStore = preferencesStore ?? PreferencesService() {
    _weatherFuture = _loadWeather(_selectedCity);
    _restorePreferencesAndCache();
  }

  final bool _ownsService;
  final OutdoorWeatherService _weatherService;
  final PreferencesStore _preferencesStore;
  final LocalDatabaseStore? localDb;

  CityLocation _selectedCity = CityLocation.presets.first;
  late Future<WeatherModel?> _weatherFuture;
  WeatherModel? _latestWeather;
  WeatherModel? _cachedWeather;

  bool _isSendingReport = false;
  RoomReportResponse? _lastReport;
  String? _reportError;
  bool _disposed = false;

  CityLocation get selectedCity => _selectedCity;
  Future<WeatherModel?> get weatherFuture => _weatherFuture;
  WeatherModel? get latestWeather => _latestWeather;
  WeatherModel? get cachedWeather => _cachedWeather;
  bool get isSendingReport => _isSendingReport;
  RoomReportResponse? get lastReport => _lastReport;
  String? get reportError => _reportError;

  Future<void> _restorePreferencesAndCache() async {
    try {
      final prefs = await _preferencesStore.load();
      final savedCity = CityLocation.byName(prefs.weatherCity);
      if (!_disposed && savedCity.name != _selectedCity.name) {
        _selectedCity = savedCity;
        _weatherFuture = _loadWeather(savedCity);
        _safeNotify();
      }
    } catch (_) {}

    final db = localDb;
    if (db != null) {
      try {
        await db.initialize();
        final cached = await db.getSensorCache();
        if (cached != null &&
            cached.outdoorTemp != null &&
            cached.outdoorHumidity != null &&
            !_disposed) {
          final city = CityLocation.byName(
            cached.outdoorCity ?? _selectedCity.name,
          );
          _cachedWeather = WeatherModel(
            locationName: city.name,
            latitude: city.latitude,
            longitude: city.longitude,
            outdoorTemp: cached.outdoorTemp!,
            outdoorHumidity: cached.outdoorHumidity!,
            weatherCode: 0,
            fetchedAt: DateTime.fromMillisecondsSinceEpoch(cached.updatedAtMs),
          );
          _safeNotify();
        }
      } catch (_) {}
    }
  }

  Future<WeatherModel?> _loadWeather(CityLocation city) {
    final future = _fetchWeatherInternal(city);
    future.then<void>((_) {}, onError: (_) {});
    return future;
  }

  Future<WeatherModel?> _fetchWeatherInternal(CityLocation city) async {
    final result = await _weatherService.fetchCurrentWeather(city);
    if (!_disposed && result != null) {
      _latestWeather = result;
      _cachedWeather = result;
      await _persistOutdoorWeatherCache(result);
    }
    return result;
  }

  Future<void> _persistOutdoorWeatherCache(WeatherModel weather) async {
    final db = localDb;
    if (db == null) return;
    try {
      final existing = await db.getSensorCache();
      await db.upsertSensorCache(
        CachedRoomSnapshot(
          temperature: existing?.temperature,
          humidity: existing?.humidity,
          irDetected: existing?.irDetected,
          ldrValue: existing?.ldrValue,
          buzzer: existing?.buzzer ?? false,
          led: existing?.led ?? false,
          mode: existing?.mode ?? RoomMode.automatic,
          settings: existing?.settings ?? const RoomSettings.defaults(),
          outdoorTemp: weather.outdoorTemp,
          outdoorHumidity: weather.outdoorHumidity,
          outdoorCity: weather.locationName,
          updatedAtMs: weather.fetchedAt.millisecondsSinceEpoch,
        ),
      );
    } catch (_) {}
  }

  void selectCity(CityLocation city) {
    if (_selectedCity.name == city.name) return;
    _selectedCity = city;
    _weatherFuture = _loadWeather(city);
    _safeNotify();
    _preferencesStore.setWeatherCity(city.name).catchError((_) {});
  }

  void refreshWeather() {
    _weatherFuture = _loadWeather(_selectedCity);
    _safeNotify();
  }

  Future<bool> sendRoomReport({
    required double? indoorTemp,
    required double? indoorHumidity,
    required bool isEspOnline,
  }) async {
    if (_isSendingReport) return false;
    _isSendingReport = true;
    _reportError = null;
    _safeNotify();

    try {
      final outdoor = _latestWeather ?? _cachedWeather;
      final req = RoomReportRequest(
        title: 'Ambajaya SmartRoom - ${_selectedCity.name}',
        body:
            'Suhu dalam: ${indoorTemp?.toStringAsFixed(1) ?? '--'} °C | '
            'Kelembapan: ${indoorHumidity?.toStringAsFixed(1) ?? '--'} % | '
            'Suhu luar: ${outdoor?.outdoorTemp.toStringAsFixed(1) ?? '--'} °C | '
            'ESP32: ${isEspOnline ? 'Online' : 'Offline'}',
        userId: 1,
        indoorTemp: indoorTemp,
        outdoorTemp: outdoor?.outdoorTemp,
        locationName: _selectedCity.name,
      );
      _lastReport = await _weatherService.sendRoomReport(req);
      return true;
    } catch (e) {
      _reportError = e.toString();
      return false;
    } finally {
      _isSendingReport = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_ownsService) {
      _weatherService.dispose();
    }
    super.dispose();
  }
}
