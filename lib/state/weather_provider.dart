import 'package:flutter/foundation.dart';
import '../models/weather_model.dart';
import '../services/weather_api_service.dart';

/// State management [ChangeNotifier] untuk pembanding suhu luar ruangan (Open-Meteo)
/// dan status pengiriman laporan REST API.
class WeatherProvider extends ChangeNotifier {
  WeatherProvider({
    OutdoorWeatherService? weatherService,
  })  : _ownsService = weatherService == null,
        _weatherService = weatherService ?? WeatherApiService() {
    _weatherFuture = _loadWeather(_selectedCity);
  }

  final bool _ownsService;
  final OutdoorWeatherService _weatherService;

  CityLocation _selectedCity = CityLocation.presets.first;
  late Future<WeatherModel?> _weatherFuture;
  WeatherModel? _latestWeather;

  bool _isSendingReport = false;
  RoomReportResponse? _lastReport;
  String? _reportError;
  bool _disposed = false;

  CityLocation get selectedCity => _selectedCity;
  Future<WeatherModel?> get weatherFuture => _weatherFuture;
  WeatherModel? get latestWeather => _latestWeather;
  bool get isSendingReport => _isSendingReport;
  RoomReportResponse? get lastReport => _lastReport;
  String? get reportError => _reportError;

  Future<WeatherModel?> _loadWeather(CityLocation city) {
    final future = _fetchWeatherInternal(city);
    // Daftarkan listener pasif pada future agar error async tidak dianggap
    // uncaught oleh Zone sebelum FutureBuilder sempat melakukan subscribe.
    future.then<void>((_) {}, onError: (_) {});
    return future;
  }

  Future<WeatherModel?> _fetchWeatherInternal(CityLocation city) async {
    final result = await _weatherService.fetchCurrentWeather(city);
    if (!_disposed && result != null) {
      _latestWeather = result;
    }
    return result;
  }

  void selectCity(CityLocation city) {
    if (_selectedCity.name == city.name) return;
    _selectedCity = city;
    _weatherFuture = _loadWeather(city);
    _safeNotify();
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
      final outdoor = _latestWeather;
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
