import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/sensor_model.dart';

/// Model perangkat ruangan milik pengguna pada koleksi Cloud Firestore `users/{uid}/devices`.
class UserDeviceRecord {
  const UserDeviceRecord({
    required this.id,
    required this.name,
    required this.location,
    required this.temperatureLimit,
    required this.humidityLimit,
    required this.ldrLimit,
    this.lastTemperature,
    this.lastHumidity,
    this.lastLdr,
    this.irDetected = false,
    this.buzzer = false,
    this.led = false,
    this.mode = 'automatic',
    this.espStatus = 'Menunggu Data',
    required this.updatedAtMs,
  });

  final String id;
  final String name;
  final String location;
  final double temperatureLimit;
  final double humidityLimit;
  final int ldrLimit;
  final double? lastTemperature;
  final double? lastHumidity;
  final int? lastLdr;
  final bool irDetected;
  final bool buzzer;
  final bool led;
  final String mode;
  final String espStatus;
  final int updatedAtMs;

  factory UserDeviceRecord.fromMap(String id, Map<String, dynamic> map) {
    return UserDeviceRecord(
      id: id,
      name: map['name']?.toString() ?? 'ESP32 SmartRoom',
      location: map['location']?.toString() ?? 'Ruangan Utama',
      temperatureLimit: (map['temperatureLimit'] as num?)?.toDouble() ?? 30.0,
      humidityLimit: (map['humidityLimit'] as num?)?.toDouble() ?? 70.0,
      ldrLimit: (map['ldrLimit'] as num?)?.toInt() ?? 1500,
      lastTemperature: (map['lastTemperature'] as num?)?.toDouble(),
      lastHumidity: (map['lastHumidity'] as num?)?.toDouble(),
      lastLdr: (map['lastLdr'] as num?)?.toInt(),
      irDetected: map['irDetected'] == true,
      buzzer: map['buzzer'] == true,
      led: map['led'] == true,
      mode: map['mode']?.toString() ?? 'automatic',
      espStatus: map['espStatus']?.toString() ?? 'Menunggu Data',
      updatedAtMs: (map['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'location': location,
      'temperatureLimit': temperatureLimit,
      'humidityLimit': humidityLimit,
      'ldrLimit': ldrLimit,
      'lastTemperature': lastTemperature,
      'lastHumidity': lastHumidity,
      'lastLdr': lastLdr,
      'irDetected': irDetected,
      'buzzer': buzzer,
      'led': led,
      'mode': mode,
      'espStatus': espStatus,
      'updatedAtMs': updatedAtMs,
    };
  }

  UserDeviceRecord copyWith({
    String? name,
    String? location,
    double? temperatureLimit,
    double? humidityLimit,
    int? ldrLimit,
    double? lastTemperature,
    double? lastHumidity,
    int? lastLdr,
    bool? irDetected,
    bool? buzzer,
    bool? led,
    String? mode,
    String? espStatus,
    int? updatedAtMs,
  }) {
    return UserDeviceRecord(
      id: id,
      name: name ?? this.name,
      location: location ?? this.location,
      temperatureLimit: temperatureLimit ?? this.temperatureLimit,
      humidityLimit: humidityLimit ?? this.humidityLimit,
      ldrLimit: ldrLimit ?? this.ldrLimit,
      lastTemperature: lastTemperature ?? this.lastTemperature,
      lastHumidity: lastHumidity ?? this.lastHumidity,
      lastLdr: lastLdr ?? this.lastLdr,
      irDetected: irDetected ?? this.irDetected,
      buzzer: buzzer ?? this.buzzer,
      led: led ?? this.led,
      mode: mode ?? this.mode,
      espStatus: espStatus ?? this.espStatus,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// Kontrak layanan Cloud Firestore per pengguna (`users/{uid}/...`).
abstract class FirestoreRoomService {
  Future<void> upsertUserProfile({
    required String uid,
    required String email,
    String? fcmToken,
    String? preferredCity,
  });

  Stream<List<UserDeviceRecord>> watchUserDevices(String uid);
  Future<void> saveUserDevice(String uid, UserDeviceRecord device);
  Future<void> deleteUserDevice(String uid, String deviceId);

  Stream<List<HistoryEntry>> watchUserLogs(String uid);
  Future<void> addUserLog(String uid, HistoryEntry entry);
  Future<void> deleteUserLog(String uid, String logId);
}

/// Implementasi Cloud Firestore dengan isolasi data berdasarkan `uid` pengguna.
class FirebaseFirestoreService implements FirestoreRoomService {
  FirebaseFirestoreService({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  FirebaseFirestore get _db => _injectedFirestore ?? FirebaseFirestore.instance;

  Future<void> _ensureInitialized() async {
    if (_injectedFirestore == null && Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _devicesCol(String uid) =>
      _userDoc(uid).collection('devices');

  CollectionReference<Map<String, dynamic>> _logsCol(String uid) =>
      _userDoc(uid).collection('logs');

  @override
  Future<void> upsertUserProfile({
    required String uid,
    required String email,
    String? fcmToken,
    String? preferredCity,
  }) async {
    await _ensureInitialized();
    final data = <String, dynamic>{
      'email': email,
      'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
    };
    if (fcmToken != null && fcmToken.isNotEmpty) {
      data['fcmToken'] = fcmToken;
    }
    if (preferredCity != null && preferredCity.isNotEmpty) {
      data['preferredCity'] = preferredCity;
    }
    await _userDoc(uid).set(data, SetOptions(merge: true));
  }

  @override
  Stream<List<UserDeviceRecord>> watchUserDevices(String uid) async* {
    await _ensureInitialized();
    yield* _devicesCol(uid)
        .orderBy('updatedAtMs', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => UserDeviceRecord.fromMap(doc.id, doc.data()))
              .toList(growable: false),
        );
  }

  @override
  Future<void> saveUserDevice(String uid, UserDeviceRecord device) async {
    await _ensureInitialized();
    await _devicesCol(uid)
        .doc(device.id)
        .set(device.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> deleteUserDevice(String uid, String deviceId) async {
    await _ensureInitialized();
    await _devicesCol(uid).doc(deviceId).delete();
  }

  @override
  Stream<List<HistoryEntry>> watchUserLogs(String uid) async* {
    await _ensureInitialized();
    yield* _logsCol(uid)
        .orderBy('timestampMs', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snap) => snap.docs.map((doc) {
            final data = doc.data();
            return HistoryEntry(
              id: doc.id,
              category: HistoryCategory.fromKey(data['category']?.toString()),
              severity: HistorySeverity.fromKey(data['severity']?.toString()),
              title: data['title']?.toString() ?? 'Aktivitas',
              description: data['description']?.toString() ?? '-',
              timestampMs: (data['timestampMs'] as num?)?.toInt() ?? 0,
              source: data['source']?.toString() ?? 'firestore',
              isSynced: true,
            );
          }).toList(growable: false),
        );
  }

  @override
  Future<void> addUserLog(String uid, HistoryEntry entry) async {
    await _ensureInitialized();
    await _logsCol(uid).doc(entry.id).set({
      'category': entry.category.name,
      'severity': entry.severity.name,
      'title': entry.title,
      'description': entry.description,
      'timestampMs': entry.timestampMs,
      'source': entry.source,
    }, SetOptions(merge: true));
  }

  @override
  Future<void> deleteUserLog(String uid, String logId) async {
    await _ensureInitialized();
    await _logsCol(uid).doc(logId).delete();
  }
}
