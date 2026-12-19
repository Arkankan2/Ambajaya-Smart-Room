import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/weather_model.dart';
import '../utils/constants.dart';

/// Jenis error REST API agar UI dapat menampilkan pesan spesifik (termasuk timeout).
enum WeatherApiErrorType {
  timeout,
  network,
  server,
  invalidFormat,
}

class WeatherApiException implements Exception {
  const WeatherApiException(this.message, this.type);

  final String message;
  final WeatherApiErrorType type;

  @override
  String toString() => message;
}

/// Kontrak layanan REST API eksternal agar terpisah dari UI dan mudah diuji.
abstract class OutdoorWeatherService {
  Future<WeatherModel?> fetchCurrentWeather(CityLocation city);
  Future<RoomReportResponse> sendRoomReport(RoomReportRequest request);
  void dispose();
}

/// Implementasi REST API menggunakan package `http` (GET Open-Meteo + POST laporan).
class WeatherApiService implements OutdoorWeatherService {
  WeatherApiService({
    http.Client? client,
    this.timeout = AppConstants.apiTimeout,
  })  : _ownsClient = client == null,
        _client = client ?? http.Client();

  final bool _ownsClient;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<WeatherModel?> fetchCurrentWeather(CityLocation city) async {
    final uri = Uri.parse(AppConstants.openMeteoBaseUrl).replace(
      queryParameters: {
        'latitude': city.latitude.toString(),
        'longitude': city.longitude.toString(),
        'current': 'temperature_2m,relative_humidity_2m,weather_code',
      },
    );

    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        throw WeatherApiException(
          'Server cuaca mengembalikan status ${response.statusCode}.',
          WeatherApiErrorType.server,
        );
      }

      final body = response.body.trim();
      if (body.isEmpty) return null;

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic> || decoded.isEmpty) {
        return null;
      }
      if (decoded['current'] == null) {
        return null;
      }

      return WeatherModel.fromJson(decoded, locationName: city.name);
    } on TimeoutException {
      throw const WeatherApiException(
        'Permintaan ke API cuaca melewati batas waktu (timeout).',
        WeatherApiErrorType.timeout,
      );
    } on WeatherApiException {
      rethrow;
    } on FormatException catch (e) {
      throw WeatherApiException(
        'Format data cuaca tidak sesuai: ${e.message}',
        WeatherApiErrorType.invalidFormat,
      );
    } catch (e) {
      throw WeatherApiException(
        'Gagal terhubung ke layanan cuaca: $e',
        WeatherApiErrorType.network,
      );
    }
  }

  @override
  Future<RoomReportResponse> sendRoomReport(RoomReportRequest request) async {
    final uri = Uri.parse(AppConstants.reportApiUrl);

    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode(request.toJson()),
          )
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw WeatherApiException(
          'Gagal mengirim laporan (HTTP ${response.statusCode}).',
          WeatherApiErrorType.server,
        );
      }

      final body = response.body.trim();
      if (body.isEmpty) {
        throw const WeatherApiException(
          'Server mengembalikan respons kosong.',
          WeatherApiErrorType.invalidFormat,
        );
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const WeatherApiException(
          'Format respons laporan tidak valid.',
          WeatherApiErrorType.invalidFormat,
        );
      }

      return RoomReportResponse.fromJson(decoded);
    } on TimeoutException {
      throw const WeatherApiException(
        'Pengiriman laporan melewati batas waktu (timeout).',
        WeatherApiErrorType.timeout,
      );
    } on WeatherApiException {
      rethrow;
    } catch (e) {
      throw WeatherApiException(
        'Gagal mengirim laporan ke REST API: $e',
        WeatherApiErrorType.network,
      );
    }
  }

  @override
  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
