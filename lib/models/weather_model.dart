/// Daftar kota acuan untuk pembanding suhu luar ruangan Open-Meteo.
class CityLocation {
  const CityLocation({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;

  static const List<CityLocation> presets = [
    CityLocation(name: 'Jakarta', latitude: -6.2088, longitude: 106.8456),
    CityLocation(name: 'Bandung', latitude: -6.9175, longitude: 107.6191),
    CityLocation(name: 'Surabaya', latitude: -7.2575, longitude: 112.7521),
    CityLocation(name: 'Makassar', latitude: -5.1477, longitude: 119.4327),
  ];

  static CityLocation byName(String name) {
    return presets.firstWhere(
      (city) => city.name.toLowerCase() == name.toLowerCase(),
      orElse: () => presets.first,
    );
  }
}

/// Model data cuaca luar ruangan dari Open-Meteo REST API (`fromJson`/`toJson`).
class WeatherModel {
  const WeatherModel({
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.outdoorTemp,
    required this.outdoorHumidity,
    required this.weatherCode,
    required this.fetchedAt,
  });

  final String locationName;
  final double latitude;
  final double longitude;
  final double outdoorTemp;
  final int outdoorHumidity;
  final int weatherCode;
  final DateTime fetchedAt;

  factory WeatherModel.fromJson(
    Map<String, dynamic> json, {
    required String locationName,
  }) {
    final current = json['current'];
    if (current is! Map) {
      throw const FormatException('Data cuaca current tidak tersedia.');
    }

    final rawTemp = current['temperature_2m'];
    final rawHumidity = current['relative_humidity_2m'];
    final rawCode = current['weather_code'];
    if (rawTemp is! num || rawHumidity is! num) {
      throw const FormatException('Nilai suhu/kelembapan luar tidak valid.');
    }

    return WeatherModel(
      locationName: locationName,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      outdoorTemp: rawTemp.toDouble(),
      outdoorHumidity: rawHumidity.toInt(),
      weatherCode: (rawCode as num?)?.toInt() ?? 0,
      fetchedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'location_name': locationName,
      'latitude': latitude,
      'longitude': longitude,
      'current': {
        'temperature_2m': outdoorTemp,
        'relative_humidity_2m': outdoorHumidity,
        'weather_code': weatherCode,
      },
      'fetched_at': fetchedAt.toIso8601String(),
    };
  }

  String get weatherLabel {
    if (weatherCode == 0) return 'Cerah';
    if (weatherCode <= 3) return 'Berawan';
    if (weatherCode <= 48) return 'Berkabut';
    if (weatherCode <= 67) return 'Hujan';
    if (weatherCode <= 82) return 'Hujan Deras';
    return 'Badai';
  }
}

/// Payload laporan kondisi ruangan yang dikirim lewat operasi tulis POST REST API.
class RoomReportRequest {
  const RoomReportRequest({
    required this.title,
    required this.body,
    required this.userId,
    required this.indoorTemp,
    required this.outdoorTemp,
    required this.locationName,
  });

  final String title;
  final String body;
  final int userId;
  final double? indoorTemp;
  final double? outdoorTemp;
  final String locationName;

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'body': body,
      'userId': userId,
      'indoor_temp': indoorTemp,
      'outdoor_temp': outdoorTemp,
      'location_name': locationName,
    };
  }

  factory RoomReportRequest.fromJson(Map<String, dynamic> json) {
    return RoomReportRequest(
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      userId: (json['userId'] as num?)?.toInt() ?? 1,
      indoorTemp: (json['indoor_temp'] as num?)?.toDouble(),
      outdoorTemp: (json['outdoor_temp'] as num?)?.toDouble(),
      locationName: json['location_name']?.toString() ?? 'Jakarta',
    );
  }
}

/// Respons dari endpoint tulis POST REST API.
class RoomReportResponse {
  const RoomReportResponse({
    required this.id,
    required this.title,
    required this.body,
    required this.sentAt,
  });

  final int id;
  final String title;
  final String body;
  final DateTime sentAt;

  factory RoomReportResponse.fromJson(Map<String, dynamic> json) {
    return RoomReportResponse(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? 'Laporan Ruangan',
      body: json['body']?.toString() ?? '',
      sentAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'sent_at': sentAt.toIso8601String(),
    };
  }
}
