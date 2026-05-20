import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

/// ===============================
/// DATA SENSOR REALTIME
/// ===============================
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

/// ===============================
/// DATA SETTINGS
/// ===============================
class SettingsData {
  final bool isPowerOn;
  final String mode; // Otomatis | Manual | Penjadwalan

  final int startTanah;
  final int stopTanah;
  final int startSuhu;
  final int stopSuhu;
  final int startLux;
  final int stopLux;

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

  factory SettingsData.fromJson(Map<String, dynamic> data) {
    return SettingsData(
      isPowerOn: data['power'] == true,
      mode: ['Otomatis', 'Manual', 'Penjadwalan'].contains(data['mode'])
          ? data['mode'].toString()
          : 'Otomatis',
      startTanah: (data['start_tanah'] as num? ?? 20).toInt(),
      stopTanah: (data['stop_tanah'] as num? ?? 60).toInt(),
      startSuhu: (data['start_suhu'] as num? ?? 25).toInt(),
      stopSuhu: (data['stop_suhu'] as num? ?? 20).toInt(),
      startLux: (data['start_lux'] as num? ?? 1020).toInt(),
      stopLux: (data['stop_lux'] as num? ?? 6098).toInt(),
      pompaOn: data['pompa'] == true,
      kipasOn: data['kipas'] == true || data['kipas2'] == true,
      lampuOn: data['lampu'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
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
      'kipas2': kipasOn,
      'lampu': lampuOn,
    };
  }
}

/// ===============================
/// DATA JADWAL
/// ===============================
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
        ? rawDays
            .map((e) => int.tryParse(e.toString()) ?? 0)
            .where((e) => e >= 1 && e <= 7)
            .toList()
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

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'actuator': actuator,
      'startTime': startTime,
      'endTime': endTime,
      'days': days,
      'enabled': enabled,
    };
  }
}

/// ===============================
/// MQTT SERVICE SINGLETON
/// ===============================
class MqttService {
  static final MqttService _instance = MqttService._internal();
  factory MqttService() => _instance;
  MqttService._internal();

  /// ===============================
  /// MQTT HIVEMQ CLOUD
  /// ===============================
  static const String _mqttHost =
      'c467969441934bb2a133ae5e267feca0.s1.eu.hivemq.cloud';

  static const int _mqttPort = 8883;
  static const String _mqttUser = 'fanfans';
  static const String _mqttPassword = 'Polije123';

  /// ===============================
  /// MQTT TOPICS
  /// ===============================
  static const String topicSensor = 'greenhouse/sensors';
  static const String topicSettings = 'greenhouse/settings';
  static const String topicSchedules = 'greenhouse/schedules';
  static const String topicActuatorHistory = 'greenhouse/actuator_history';

  bool isConnected = false;
  bool _initialized = false;
  bool _isConnecting = false;
  bool _updatesListenerReady = false;

  SensorData sensorData = const SensorData();
  SettingsData settingsData = const SettingsData();
  List<ScheduleData> schedules = [];

  final ValueNotifier<bool> connectionNotifier = ValueNotifier(false);

  final ValueNotifier<SensorData> sensorNotifier =
      ValueNotifier(const SensorData());

  final ValueNotifier<SettingsData> settingsNotifier =
      ValueNotifier(const SettingsData());

  final ValueNotifier<List<ScheduleData>> scheduleNotifier =
      ValueNotifier([]);

  late MqttServerClient _client;

  /// ===============================
  /// INIT MQTT
  /// ===============================
  Future<void> init() async {
    if (_initialized && isConnected) return;

    _initialized = true;
    await _connect();
  }

  /// ===============================
  /// CONNECT MQTT
  /// ===============================
  Future<void> _connect() async {
    if (_isConnecting) return;
    _isConnecting = true;

    final String clientId =
        'greenhouse_app_${DateTime.now().millisecondsSinceEpoch}';

    _client = MqttServerClient(_mqttHost, clientId);

    _client.port = _mqttPort;
    _client.secure = true;
    _client.securityContext = SecurityContext.defaultContext;

    /// Dibuat sama seperti kode lama yang sebelumnya bisa konek.
    _client.keepAlivePeriod = 30;
    _client.autoReconnect = true;

    _client.onConnected = _onConnected;
    _client.onDisconnected = _onDisconnected;
    _client.onAutoReconnect = () {
      debugPrint('MQTT: auto-reconnecting...');
    };

    /// Jangan pakai withWillQos() tanpa willTopic/willMessage.
    final connMsg = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .authenticateAs(_mqttUser, _mqttPassword)
        .startClean();

    _client.connectionMessage = connMsg;

    try {
      debugPrint('MQTT: connecting to $_mqttHost:$_mqttPort');
      await _client.connect();
    } catch (e) {
      debugPrint('MQTT connect error: $e');

      try {
        _client.disconnect();
      } catch (_) {}

      isConnected = false;
      connectionNotifier.value = false;
      _initialized = false;
    } finally {
      _isConnecting = false;
    }
  }

  /// ===============================
  /// RECONNECT MANUAL
  /// ===============================
  Future<void> reconnect() async {
    if (isConnected) return;

    debugPrint('MQTT: manual reconnecting...');

    try {
      _client.disconnect();
    } catch (_) {}

    _initialized = false;
    await init();
  }

  /// ===============================
  /// SAAT MQTT CONNECTED
  /// ===============================
  void _onConnected() {
    isConnected = true;
    connectionNotifier.value = true;

    debugPrint('MQTT: connected');

    _client.subscribe(topicSensor, MqttQos.atMostOnce);
    _client.subscribe(topicSettings, MqttQos.atLeastOnce);
    _client.subscribe(topicSchedules, MqttQos.atLeastOnce);

    /// Tetap subscribe untuk debug/realtime,
    /// tapi Flutter tidak menyimpan ke Firebase lagi.
    /// History sudah disimpan langsung oleh ESP32.
    _client.subscribe(topicActuatorHistory, MqttQos.atLeastOnce);

    debugPrint('MQTT: subscribed $topicSensor');
    debugPrint('MQTT: subscribed $topicSettings');
    debugPrint('MQTT: subscribed $topicSchedules');
    debugPrint('MQTT: subscribed $topicActuatorHistory');

    if (_updatesListenerReady) return;
    _updatesListenerReady = true;

    _client.updates?.listen((events) {
      for (final event in events) {
        final publishMessage = event.payload as MqttPublishMessage;

        final raw = MqttPublishPayload.bytesToStringAsString(
          publishMessage.payload.message,
        );

        debugPrint('MQTT topic: ${event.topic}');
        debugPrint('MQTT payload: $raw');

        try {
          final decoded = jsonDecode(raw);

          if (decoded is! Map) {
            debugPrint('MQTT parse ignored: payload bukan object JSON');
            continue;
          }

          final data = Map<String, dynamic>.from(decoded);

          if (event.topic == topicSensor) {
            _handleSensorData(data);
          } else if (event.topic == topicSettings) {
            _handleSettingsData(data);
          } else if (event.topic == topicSchedules) {
            _handleScheduleData(data);
          } else if (event.topic == topicActuatorHistory) {
            _handleActuatorHistory(data);
          }
        } catch (e) {
          debugPrint('MQTT parse error: $e');
        }
      }
    });
  }

  /// ===============================
  /// SENSOR DATA HANDLER
  /// Hanya update tampilan realtime.
  /// Tidak simpan history ke Firebase.
  /// ===============================
  void _handleSensorData(Map<String, dynamic> data) {
    sensorData = SensorData(
      kelembapanTanah: '${data['tanah'] ?? 0} %',
      suhuRuangan: '${data['suhu'] ?? 0}°C',
      kelembapanRuangan: '${data['lembab'] ?? 0}%',
      intensitasCahaya: '${data['cahaya'] ?? 0} Lux',
      ketinggianAir: '${data['air'] ?? 0} cm',
    );

    sensorNotifier.value = sensorData;

    debugPrint('MQTT: sensor realtime updated');
  }

  /// ===============================
  /// SETTINGS DATA HANDLER
  /// Hanya sinkron state Flutter.
  /// Tidak simpan ke Firebase.
  /// ===============================
  void _handleSettingsData(Map<String, dynamic> data) {
    settingsData = SettingsData.fromJson(data);
    settingsNotifier.value = settingsData;

    debugPrint('MQTT: settings updated');
  }

  /// ===============================
  /// SCHEDULE DATA HANDLER
  /// Hanya sinkron jadwal Flutter.
  /// Tidak simpan ke Firebase.
  /// ===============================
  void _handleScheduleData(Map<String, dynamic> data) {
    final list = data['schedules'] as List? ?? [];

    schedules = list
        .map((e) => ScheduleData.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    scheduleNotifier.value = List<ScheduleData>.from(schedules);

    debugPrint('MQTT: schedules updated');
  }

  /// ===============================
  /// ACTUATOR HISTORY HANDLER
  /// Hanya debug.
  /// Tidak simpan ke Firebase karena ESP32 sudah menyimpan langsung.
  /// ===============================
  void _handleActuatorHistory(Map<String, dynamic> data) {
    debugPrint('MQTT: actuator history received from ESP32');
    debugPrint('MQTT: $data');
  }

  /// ===============================
  /// DISCONNECTED
  /// ===============================
  void _onDisconnected() {
    isConnected = false;
    connectionNotifier.value = false;

    debugPrint('MQTT: disconnected');
  }

  /// ===============================
  /// PUBLISH SETTINGS KE ESP32
  /// ===============================
  bool publish(SettingsData data) {
    if (!isConnected) {
      debugPrint('MQTT publish gagal: belum connected');
      return false;
    }

    final builder = MqttClientPayloadBuilder()
      ..addString(jsonEncode(data.toJson()));

    _client.publishMessage(
      topicSettings,
      MqttQos.atLeastOnce,
      builder.payload!,
      retain: true,
    );

    settingsData = data;
    settingsNotifier.value = settingsData;

    debugPrint('MQTT: settings published');
    return true;
  }

  /// ===============================
  /// PUBLISH SCHEDULE KE ESP32
  /// ===============================
  bool publishSchedule(String payload) {
    if (!isConnected) {
      debugPrint('MQTT publish schedule gagal: belum connected');
      return false;
    }

    final builder = MqttClientPayloadBuilder()..addString(payload);

    _client.publishMessage(
      topicSchedules,
      MqttQos.atLeastOnce,
      builder.payload!,
      retain: true,
    );

    debugPrint('MQTT: schedules published');
    return true;
  }

  /// ===============================
  /// OPSIONAL: PUBLISH ACTUATOR HISTORY MQTT
  /// Tidak dipakai untuk simpan Firebase.
  /// ===============================
  bool publishActuatorHistory({
    required String actuator,
    required bool status,
    required String mode,
    String sumber = 'Aplikasi',
  }) {
    if (!isConnected) {
      debugPrint('MQTT publish actuator history gagal: belum connected');
      return false;
    }

    final payload = {
      'actuator': actuator,
      'aktuator': actuator,
      'status': status ? 'ON' : 'OFF',
      'mode': mode,
      'sumber': sumber,
      'source': sumber,
    };

    final builder = MqttClientPayloadBuilder()
      ..addString(jsonEncode(payload));

    _client.publishMessage(
      topicActuatorHistory,
      MqttQos.atLeastOnce,
      builder.payload!,
      retain: false,
    );

    debugPrint('MQTT: actuator_history published');
    return true;
  }
}