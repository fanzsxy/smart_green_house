import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

/// Data sensor realtime dari greenhouse/sensors
class SensorData {
  final String kelembapanTanah;
  final String suhuRuangan;
  final String kelembapanRuangan;
  final String intensitasCahaya;
  final String ketinggianAir;

  const SensorData({
    this.kelembapanTanah = '0.0%',
    this.suhuRuangan = '0°C',
    this.kelembapanRuangan = '0%',
    this.intensitasCahaya = '0 Lux',
    this.ketinggianAir = '0 cm',
  });
}

/// Data pengaturan dari greenhouse/settings
class SettingsData {
  final bool isPowerOn;
  final String mode; // 'Otomatis' | 'Manual' | 'Penjadwalan'

  // Threshold otomatis
  final int startTanah;
  final int stopTanah;
  final int startSuhu;
  final int stopSuhu;
  final int startLux;
  final int stopLux;

  // Status manual / status dari perangkat
  final bool pompaOn;
  final bool kipasOn;
  final bool lampuOn;

  const SettingsData({
    this.isPowerOn = true,
    this.mode = 'Otomatis',
    this.startTanah = 20,
    this.stopTanah = 60,
    this.startSuhu = 25,
    this.stopSuhu = 20,
    this.startLux = 1020,
    this.stopLux = 6098,
    this.pompaOn = false,
    this.kipasOn = false,
    this.lampuOn = false,
  });

  factory SettingsData.fromJson(Map<String, dynamic> data) => SettingsData(
        isPowerOn: data['power'] == true,
        mode: ['Otomatis', 'Manual', 'Penjadwalan'].contains(data['mode'])
            ? data['mode']
            : 'Otomatis',
        startTanah: (data['start_tanah'] as num? ?? 20).toInt(),
        stopTanah: (data['stop_tanah'] as num? ?? 60).toInt(),
        startSuhu: (data['start_suhu'] as num? ?? 25).toInt(),
        stopSuhu: (data['stop_suhu'] as num? ?? 20).toInt(),
        startLux: (data['start_lux'] as num? ?? 1020).toInt(),
        stopLux: (data['stop_lux'] as num? ?? 6098).toInt(),
        pompaOn: data['pompa'] == true,
        kipasOn: data['kipas'] == true,
        lampuOn: data['lampu'] == true,
      );

  Map<String, dynamic> toJson() => {
        'power': isPowerOn,
        'mode': mode,
        'start_tanah': startTanah,
        'stop_tanah': stopTanah,
        'start_suhu': startSuhu,
        'stop_suhu': stopSuhu,
        'start_lux': startLux,
        'stop_lux': stopLux,
        'pompa': pompaOn,
        'kipas': kipasOn,
        'lampu': lampuOn,
      };
}

/// Data jadwal dari greenhouse/schedules
class ScheduleData {
  final String name;
  final String actuator; // pompa | kipas | lampu
  final String startTime; // HH:mm
  final String endTime; // HH:mm
  final List<int> days; // 1 Senin - 7 Minggu
  final bool enabled;

  const ScheduleData({
    required this.name,
    required this.actuator,
    required this.startTime,
    required this.endTime,
    required this.days,
    required this.enabled,
  });

  factory ScheduleData.fromJson(Map<String, dynamic> data) {
    final rawDays = data['days'];
    final parsedDays = rawDays is List
        ? rawDays.map((e) => int.tryParse(e.toString()) ?? 0).where((e) => e >= 1 && e <= 7).toList()
        : <int>[];

    return ScheduleData(
      name: data['name']?.toString() ?? 'Jadwal',
      actuator: data['actuator']?.toString().toLowerCase() ?? 'pompa',
      startTime: data['startTime']?.toString() ?? '00:00',
      endTime: data['endTime']?.toString() ?? '00:00',
      days: parsedDays,
      enabled: data['enabled'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'actuator': actuator,
        'startTime': startTime,
        'endTime': endTime,
        'days': days,
        'enabled': enabled,
      };
}

class MqttService {
  // Singleton
  static final MqttService _instance = MqttService._internal();
  factory MqttService() => _instance;
  MqttService._internal();

  bool isConnected = false;
  SensorData sensorData = const SensorData();
  SettingsData settingsData = const SettingsData();
  List<ScheduleData> schedules = [];

  final ValueNotifier<bool> connectionNotifier = ValueNotifier(false);
  final ValueNotifier<SensorData> sensorNotifier = ValueNotifier(const SensorData());
  final ValueNotifier<SettingsData> settingsNotifier = ValueNotifier(const SettingsData());
  final ValueNotifier<List<ScheduleData>> scheduleNotifier = ValueNotifier([]);

  late MqttServerClient _client;
  bool _initialized = false;

  final DatabaseReference _dbRef = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: 'https://smart-green-house-63f11-default-rtdb.asia-southeast1.firebasedatabase.app',
  ).ref('sensor_history');

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _connect();
  }

  Future<void> _connect() async {
    final String clientId = 'greenhouse_app_${DateTime.now().millisecondsSinceEpoch}';

    _client = MqttServerClient(
      'c467969441934bb2a133ae5e267feca0.s1.eu.hivemq.cloud',
      clientId,
    );

    _client.port = 8883;
    _client.secure = true;
    _client.securityContext = SecurityContext.defaultContext;
    _client.keepAlivePeriod = 30;
    _client.autoReconnect = true;
    _client.onConnected = _onConnected;
    _client.onDisconnected = _onDisconnected;
    _client.onAutoReconnect = () => debugPrint('MQTT: auto-reconnecting...');

    final connMsg = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .authenticateAs('fanfans', 'Polije123')
        .startClean();

    _client.connectionMessage = connMsg;

    try {
      await _client.connect();
    } catch (e) {
      debugPrint('MQTT connect error: $e');
      _client.disconnect();
    }
  }

  Future<void> reconnect() async {
    if (isConnected) return;

    if (!_initialized) {
      await init();
      return;
    }

    debugPrint('MQTT: Manual reconnecting...');
    try {
      _client.disconnect();
    } catch (e) {
      debugPrint('MQTT cleanup error: $e');
    }
    await _connect();
  }

  void _onConnected() {
    isConnected = true;
    connectionNotifier.value = true;

    _client.subscribe('greenhouse/sensors', MqttQos.atMostOnce);
    _client.subscribe('greenhouse/settings', MqttQos.atLeastOnce);
    _client.subscribe('greenhouse/schedules', MqttQos.atLeastOnce);

    _client.updates?.listen((events) {
      for (final event in events) {
        final raw = MqttPublishPayload.bytesToStringAsString(
          (event.payload as MqttPublishMessage).payload.message,
        );

        try {
          final data = jsonDecode(raw) as Map<String, dynamic>;

          if (event.topic == 'greenhouse/sensors') {
            sensorData = SensorData(
              kelembapanTanah: '${data['tanah']} %',
              suhuRuangan: '${data['suhu']}°C',
              kelembapanRuangan: '${data['lembab']}%',
              intensitasCahaya: '${data['cahaya']} Lux',
              ketinggianAir: '${data['air']} cm',
            );
            sensorNotifier.value = sensorData;
            _saveSensorToFirebase(data);
          } else if (event.topic == 'greenhouse/settings') {
            settingsData = SettingsData.fromJson(data);
            settingsNotifier.value = settingsData;
          } else if (event.topic == 'greenhouse/schedules') {
            final list = data['schedules'] as List? ?? [];
            schedules = list
                .map((e) => ScheduleData.fromJson(Map<String, dynamic>.from(e)))
                .toList();
            scheduleNotifier.value = List<ScheduleData>.from(schedules);
          }
        } catch (e) {
          debugPrint('MQTT parse error: $e');
        }
      }
    });
  }

  void _saveSensorToFirebase(Map<String, dynamic> data) {
    final now = DateTime.now();

    final String tanggalStr =
        '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
    final String waktuStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final Map<String, dynamic> logData = {
      'tanah': data['tanah'],
      'suhu': data['suhu'],
      'lembab': data['lembab'],
      'cahaya': data['cahaya'],
      'air': data['air'],
      'tanggal': tanggalStr,
      'waktu': waktuStr,
      'timestamp': now.millisecondsSinceEpoch,
    };

    _dbRef.push().set(logData).then((_) {
      debugPrint('Firebase: Berhasil menyimpan riwayat sensor baru.');
    }).catchError((error) {
      debugPrint('Firebase Error: Gagal menyimpan data sensor: $error');
    });
  }

  void _onDisconnected() {
    isConnected = false;
    connectionNotifier.value = false;
    debugPrint('MQTT: disconnected');
  }

  bool publish(SettingsData data) {
    if (!isConnected) return false;

    final builder = MqttClientPayloadBuilder()..addString(jsonEncode(data.toJson()));
    _client.publishMessage(
      'greenhouse/settings',
      MqttQos.atLeastOnce,
      builder.payload!,
      retain: true,
    );
    return true;
  }

  bool publishSchedule(String payload) {
    if (!isConnected) return false;

    final builder = MqttClientPayloadBuilder()..addString(payload);
    _client.publishMessage(
      'greenhouse/schedules',
      MqttQos.atLeastOnce,
      builder.payload!,
      retain: true,
    );
    return true;
  }
}
