import 'dart:convert';

import 'package:flutter/material.dart';
import '../services/mqtt_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class ScheduleItem {
  ScheduleItem({
    required this.name,
    required this.actuator,
    required this.startTime,
    required this.endTime,
    required this.days,
    this.enabled = true,
  });

  String name;
  String actuator; // Pompa | Kipas | Lampu
  TimeOfDay startTime;
  TimeOfDay endTime;
  List<int> days;
  bool enabled;

  factory ScheduleItem.fromScheduleData(ScheduleData data) {
    return ScheduleItem(
      name: data.name,
      actuator: _actuatorLabel(data.actuator),
      startTime: _parseTime(data.startTime),
      endTime: _parseTime(data.endTime),
      days: List<int>.from(data.days),
      enabled: data.enabled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'actuator': actuator.toLowerCase(),
      'startTime': _formatTime(startTime),
      'endTime': _formatTime(endTime),
      'days': days,
      'enabled': enabled,
    };
  }

  static String _actuatorLabel(String actuator) {
    switch (actuator.toLowerCase()) {
      case 'pompa':
        return 'Pompa';
      case 'kipas':
        return 'Kipas';
      case 'lampu':
        return 'Lampu';
      default:
        return 'Pompa';
    }
  }

  static TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    final hour = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  static String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color _primary = Color(0xFF1B4E3B);
  static const Color _background = Color(0xFFF5F6F8);

  final _mqtt = MqttService();
  bool _isSaving = false;

  bool _isPowerOn = true;
  String _mode = 'Otomatis';

  double _batasKering = 20;
  double _batasBasah = 60;
  double _batasPanas = 25;
  double _batasDingin = 20;
  double _batasGelap = 1020;
  double _batasTerang = 6098;

  bool _pompaOn = false;
  bool _kipasOn = false;
  bool _lampuOn = false;

  final List<ScheduleItem> _schedules = [];

  @override
  void initState() {
    super.initState();
    _syncFromMqtt(_mqtt.settingsData);
    _syncSchedulesFromMqtt();

    _mqtt.sensorNotifier.addListener(_onUpdate);
    _mqtt.settingsNotifier.addListener(_onSettingsUpdate);
    _mqtt.scheduleNotifier.addListener(_onScheduleUpdate);
    _mqtt.connectionNotifier.addListener(_onUpdate);
  }

  @override
  void dispose() {
    _mqtt.sensorNotifier.removeListener(_onUpdate);
    _mqtt.settingsNotifier.removeListener(_onSettingsUpdate);
    _mqtt.scheduleNotifier.removeListener(_onScheduleUpdate);
    _mqtt.connectionNotifier.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  void _onSettingsUpdate() {
    _syncFromMqtt(_mqtt.settingsData);
    if (mounted) setState(() {});
  }

  void _onScheduleUpdate() {
    _syncSchedulesFromMqtt();
    if (mounted) setState(() {});
  }

  void _syncFromMqtt(SettingsData s) {
    _isPowerOn = s.isPowerOn;
    _mode = s.mode;
    _batasKering = s.startTanah.toDouble();
    _batasBasah = s.stopTanah.toDouble();
    _batasPanas = s.startSuhu.toDouble();
    _batasDingin = s.stopSuhu.toDouble();
    _batasGelap = s.startLux.toDouble();
    _batasTerang = s.stopLux.toDouble();
    _pompaOn = s.pompaOn;
    _kipasOn = s.kipasOn;
    _lampuOn = s.lampuOn;

    if (!['Otomatis', 'Manual', 'Penjadwalan'].contains(_mode)) {
      _mode = 'Otomatis';
    }
  }

  void _syncSchedulesFromMqtt() {
    _schedules
      ..clear()
      ..addAll(_mqtt.schedules.map(ScheduleItem.fromScheduleData));
  }

  void _saveAndPublish() {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final data = SettingsData(
      isPowerOn: _isPowerOn,
      mode: _mode,
      startTanah: _batasKering.toInt(),
      stopTanah: _batasBasah.toInt(),
      startSuhu: _batasPanas.toInt(),
      stopSuhu: _batasDingin.toInt(),
      startLux: _batasGelap.toInt(),
      stopLux: _batasTerang.toInt(),
      pompaOn: _mode == 'Manual' ? _pompaOn : false,
      kipasOn: _mode == 'Manual' ? _kipasOn : false,
      lampuOn: _mode == 'Manual' ? _lampuOn : false,
    );

    final okSettings = _mqtt.publish(data);

    final schedulePayload = jsonEncode({
      'schedules': _schedules.map((e) => e.toJson()).toList(),
    });

    final okSchedule = _mqtt.publishSchedule(schedulePayload);

    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          okSettings && okSchedule
              ? 'Pengaturan dan jadwal berhasil dikirim ✓'
              : 'Tidak terhubung ke broker MQTT',
        ),
        backgroundColor:
            okSettings && okSchedule ? _primary : Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sensor = _mqtt.sensorData;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 20,
        title: const Text(
          'Pengaturan',
          style: TextStyle(
            color: _primary,
            fontWeight: FontWeight.w800,
            fontSize: 24,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _connectionBadge(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primary,
        elevation: 4,
        onPressed: _saveAndPublish,
        icon: _isSaving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Icon(Icons.cloud_upload_rounded, color: Colors.white),
        label: Text(
          _isSaving ? 'Menyimpan...' : 'Simpan & Kirim',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildTopPanel(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: KeyedSubtree(
                    key: ValueKey(_mode),
                    child: _buildModeContent(sensor),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _connectionBadge() {
    final connected = _mqtt.isConnected;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: connected ? Colors.green.withOpacity(0.10) : Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: connected ? Colors.green.withOpacity(0.22) : Colors.red.withOpacity(0.18),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.wifi_rounded,
            size: 14,
            color: connected ? Colors.green.shade700 : Colors.red,
          ),
          const SizedBox(width: 5),
          Text(
            connected ? 'Connected' : 'Offline',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: connected ? Colors.green.shade700 : Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopPanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          _systemPowerCard(),
          const SizedBox(height: 16),
          _buildSegmented(),
        ],
      ),
    );
  }

  Widget _systemPowerCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isPowerOn ? _primary.withOpacity(0.06) : Colors.red.withOpacity(0.045),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _isPowerOn ? _primary.withOpacity(0.14) : Colors.red.withOpacity(0.12),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _isPowerOn ? _primary : Colors.grey.shade400,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.power_settings_new_rounded, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Power System',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Color(0xFF123D32),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _isPowerOn
                      ? 'Sistem aktif dan siap menjalankan mode $_mode'
                      : 'Sistem mati, semua aktuator dinonaktifkan',
                  style: TextStyle(
                    fontSize: 11,
                    color: _isPowerOn ? _primary.withOpacity(0.75) : Colors.red.shade500,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isPowerOn,
            activeColor: _primary,
            onChanged: (v) => setState(() => _isPowerOn = v),
          ),
        ],
      ),
    );
  }

  Widget _buildModeContent(SensorData sensor) {
    if (_mode == 'Otomatis') return _buildAutoSettings();
    if (_mode == 'Manual') return _buildManualSettings(sensor);
    return _buildScheduleSettings();
  }

  Widget _buildSegmented() {
    final modes = [
      _ModeOption('Otomatis', Icons.auto_mode_rounded),
      _ModeOption('Manual', Icons.touch_app_rounded),
      _ModeOption('Penjadwalan', Icons.schedule_rounded),
    ];

    return Container(
      height: 54,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F4F2),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: modes.map((option) {
          final selected = _mode == option.label;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _mode = option.label),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : [],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      option.icon,
                      size: 15,
                      color: selected ? _primary : Colors.grey.shade600,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected ? _primary : Colors.grey.shade600,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: option.label == 'Penjadwalan' ? 10.5 : 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  MODE OTOMATIS
  // ════════════════════════════════════════════════
  Widget _buildAutoSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _modeIntroCard(
          icon: Icons.auto_mode_rounded,
          title: 'Mode Otomatis',
          subtitle: 'Aktuator bekerja mengikuti nilai sensor dan batas yang ditentukan.',
          color: _primary,
        ),
        const SizedBox(height: 16),
        _settingsGroupCard(
          title: 'Pengaturan Pompa',
          subtitle: 'Kontrol penyiraman berdasarkan kelembapan tanah.',
          icon: Icons.water_drop_outlined,
          color: Colors.blue,
          children: [
            _modernSlider(
              title: 'Batas Kering',
              subtitle: 'Pompa menyala saat tanah kering',
              value: _batasKering,
              min: 0,
              max: 100,
              unit: '%',
              color: Colors.blue,
              onChanged: (v) => setState(() => _batasKering = v),
            ),
            _modernSlider(
              title: 'Batas Basah',
              subtitle: 'Pompa mati saat tanah basah',
              value: _batasBasah,
              min: 0,
              max: 100,
              unit: '%',
              color: Colors.blue,
              onChanged: (v) => setState(() => _batasBasah = v),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _settingsGroupCard(
          title: 'Pengaturan Kipas',
          subtitle: 'Kontrol sirkulasi udara berdasarkan suhu ruangan.',
          icon: Icons.air_rounded,
          color: Colors.teal,
          children: [
            _modernSlider(
              title: 'Batas Panas',
              subtitle: 'Kipas menyala saat suhu panas',
              value: _batasPanas,
              min: 0,
              max: 100,
              unit: '°',
              color: Colors.teal,
              onChanged: (v) => setState(() => _batasPanas = v),
            ),
            _modernSlider(
              title: 'Batas Dingin',
              subtitle: 'Kipas mati saat suhu dingin',
              value: _batasDingin,
              min: 0,
              max: 100,
              unit: '°',
              color: Colors.teal,
              onChanged: (v) => setState(() => _batasDingin = v),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _settingsGroupCard(
          title: 'Pengaturan Lampu',
          subtitle: 'Kontrol pencahayaan berdasarkan intensitas cahaya.',
          icon: Icons.lightbulb_outline_rounded,
          color: Colors.orange,
          children: [
            _modernSlider(
              title: 'Batas Gelap',
              subtitle: 'Lampu menyala saat kondisi gelap',
              value: _batasGelap,
              min: 0,
              max: 8090,
              unit: ' Lux',
              color: Colors.orange,
              onChanged: (v) => setState(() => _batasGelap = v),
            ),
            _modernSlider(
              title: 'Batas Terang',
              subtitle: 'Lampu mati saat kondisi terang',
              value: _batasTerang,
              min: 0,
              max: 8090,
              unit: ' Lux',
              color: Colors.orange,
              onChanged: (v) => setState(() => _batasTerang = v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _modeIntroCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withOpacity(0.78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: Colors.white, size: 25),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.84),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsGroupCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required List<Widget> children,
  }) {
    return _surfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            title: title,
            subtitle: subtitle,
            icon: icon,
            color: color,
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _sectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF123D32),
                    fontSize: 15,
                  )),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _modernSlider({
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required String unit,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAF9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${value.toInt()}$unit',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          const SizedBox(height: 6),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: color,
              inactiveTrackColor: color.withOpacity(0.14),
              thumbColor: color,
              overlayColor: color.withOpacity(0.16),
              trackHeight: 5,
            ),
            child: Slider(value: value, min: min, max: max, onChanged: onChanged),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${min.toInt()}$unit', style: const TextStyle(fontSize: 10, color: Colors.grey)),
              Text('${max.toInt()}$unit', style: const TextStyle(fontSize: 10, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  MODE MANUAL
  // ════════════════════════════════════════════════
  Widget _buildManualSettings(SensorData sensor) {
    return Column(
      children: [
        _modeIntroCard(
          icon: Icons.touch_app_rounded,
          title: 'Mode Manual',
          subtitle: 'Nyalakan atau matikan aktuator langsung dari aplikasi.',
          color: Colors.orange.shade700,
        ),
        const SizedBox(height: 16),
        _manualSwitchCard(
          title: 'Pompa Air',
          subtitle: 'Kelembapan Tanah: ${sensor.kelembapanTanah}',
          icon: Icons.water_drop_outlined,
          color: Colors.blue,
          value: _pompaOn,
          onChanged: (v) => setState(() => _pompaOn = v),
        ),
        _manualSwitchCard(
          title: 'Kipas',
          subtitle: 'Suhu Ruangan: ${sensor.suhuRuangan}',
          icon: Icons.air_rounded,
          color: Colors.teal,
          value: _kipasOn,
          onChanged: (v) => setState(() => _kipasOn = v),
        ),
        _manualSwitchCard(
          title: 'Lampu',
          subtitle: 'Intensitas Cahaya: ${sensor.intensitasCahaya}',
          icon: Icons.lightbulb_outline_rounded,
          color: Colors.orange,
          value: _lampuOn,
          onChanged: (v) => setState(() => _lampuOn = v),
        ),
      ],
    );
  }

  Widget _manualSwitchCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
        border: Border.all(
          color: value ? color.withOpacity(0.32) : Colors.grey.shade200,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: value ? color.withOpacity(0.14) : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: value ? color : Colors.grey, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: value ? _primary : const Color(0xFF123D32),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
          ),
          Column(
            children: [
              Switch(value: value, activeColor: _primary, onChanged: onChanged),
              Text(
                value ? 'ON' : 'OFF',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: value ? _primary : Colors.red.shade500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  MODE PENJADWALAN
  // ════════════════════════════════════════════════
  Widget _buildScheduleSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _modeIntroCard(
          icon: Icons.schedule_rounded,
          title: 'Mode Penjadwalan',
          subtitle: 'Buat jadwal ON dan OFF untuk setiap aktuator.',
          color: _primary,
        ),
        const SizedBox(height: 16),
        _scheduleToolbar(),
        const SizedBox(height: 14),
        if (_schedules.isEmpty)
          _emptySchedule()
        else
          ..._schedules.asMap().entries.map((entry) {
            return _scheduleCard(entry.key, entry.value);
          }),
      ],
    );
  }

  Widget _scheduleToolbar() {
    final activeCount = _schedules.where((e) => e.enabled).length;

    return _surfaceCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.event_available_rounded, color: _primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$activeCount Jadwal Aktif',
                  style: const TextStyle(
                    color: Color(0xFF123D32),
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_schedules.length} total jadwal tersimpan',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: _showAddScheduleSheet,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              'Tambah',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptySchedule() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: _primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.event_busy_rounded, color: _primary, size: 30),
          ),
          const SizedBox(height: 14),
          const Text(
            'Belum ada jadwal',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF123D32)),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tambahkan jadwal agar aktuator berjalan otomatis berdasarkan waktu.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _showAddScheduleSheet,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Tambah Jadwal'),
          ),
        ],
      ),
    );
  }

  Widget _scheduleCard(int index, ScheduleItem item) {
    final icon = _actuatorIcon(item.actuator);
    final color = _actuatorColor(item.actuator);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
        border: Border.all(
          color: item.enabled ? color.withOpacity(0.26) : Colors.grey.shade200,
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: item.enabled ? color.withOpacity(0.14) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: item.enabled ? color : Colors.grey, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF123D32),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.actuator} • ${_daysText(item.days)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.grey, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Switch(
                value: item.enabled,
                activeColor: _primary,
                onChanged: (v) => setState(() => item.enabled = v),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAF9),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _timeInfo(
                    label: 'Jam Nyala',
                    value: _timeText(item.startTime),
                    icon: Icons.play_arrow_rounded,
                    color: Colors.green,
                  ),
                ),
                Container(width: 1, height: 40, color: Colors.grey.shade300),
                Expanded(
                  child: _timeInfo(
                    label: 'Jam Mati',
                    value: _timeText(item.endTime),
                    icon: Icons.stop_rounded,
                    color: Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => _showEditScheduleSheet(index),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Edit'),
                style: TextButton.styleFrom(foregroundColor: _primary),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _deleteSchedule(index),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Hapus'),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _timeInfo({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          ],
        ),
      ],
    );
  }

  void _showAddScheduleSheet() => _showScheduleSheet();

  void _showEditScheduleSheet(int index) {
    _showScheduleSheet(index: index, oldItem: _schedules[index]);
  }

  void _showScheduleSheet({int? index, ScheduleItem? oldItem}) {
    final nameController = TextEditingController(text: oldItem?.name ?? 'Jadwal Baru');
    String selectedActuator = oldItem?.actuator ?? 'Pompa';
    TimeOfDay startTime = oldItem?.startTime ?? const TimeOfDay(hour: 7, minute: 0);
    TimeOfDay endTime = oldItem?.endTime ?? const TimeOfDay(hour: 7, minute: 10);
    List<int> selectedDays = List<int>.from(oldItem?.days ?? [1, 2, 3, 4, 5, 6, 7]);
    bool enabled = oldItem?.enabled ?? true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> pickTime(bool isStart) async {
              final picked = await showTimePicker(
                context: context,
                initialTime: isStart ? startTime : endTime,
              );
              if (picked != null) {
                setSheetState(() {
                  if (isStart) {
                    startTime = picked;
                  } else {
                    endTime = picked;
                  }
                });
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      index == null ? 'Tambah Jadwal' : 'Edit Jadwal',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 21,
                        color: _primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tentukan aktuator, waktu ON/OFF, dan hari aktif.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: nameController,
                      decoration: _inputDecoration(
                        label: 'Nama Jadwal',
                        icon: Icons.badge_outlined,
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: selectedActuator,
                      decoration: _inputDecoration(
                        label: 'Pilih Aktuator',
                        icon: _actuatorIcon(selectedActuator),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Pompa', child: Text('Pompa Air')),
                        DropdownMenuItem(value: 'Kipas', child: Text('Kipas')),
                        DropdownMenuItem(value: 'Lampu', child: Text('Lampu')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setSheetState(() => selectedActuator = v);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _timeButton(
                            label: 'Jam Nyala',
                            time: _timeText(startTime),
                            icon: Icons.play_arrow_rounded,
                            onTap: () => pickTime(true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _timeButton(
                            label: 'Jam Mati',
                            time: _timeText(endTime),
                            icon: Icons.stop_rounded,
                            onTap: () => pickTime(false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Hari Aktif',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(7, (i) {
                        final dayNumber = i + 1;
                        final selected = selectedDays.contains(dayNumber);
                        return FilterChip(
                          label: Text(_shortDayName(dayNumber)),
                          selected: selected,
                          selectedColor: _primary.withOpacity(0.14),
                          checkmarkColor: _primary,
                          backgroundColor: Colors.grey.shade100,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          labelStyle: TextStyle(
                            color: selected ? _primary : Colors.grey.shade700,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                          ),
                          onSelected: (v) {
                            setSheetState(() {
                              if (v) {
                                selectedDays.add(dayNumber);
                              } else {
                                selectedDays.remove(dayNumber);
                              }
                              selectedDays.sort();
                            });
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktifkan Jadwal', style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: const Text('Jadwal ini akan dijalankan oleh ESP32'),
                      value: enabled,
                      activeColor: _primary,
                      onChanged: (v) => setSheetState(() => enabled = v),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: selectedDays.isEmpty
                            ? null
                            : () {
                                final newItem = ScheduleItem(
                                  name: nameController.text.trim().isEmpty
                                      ? 'Jadwal Baru'
                                      : nameController.text.trim(),
                                  actuator: selectedActuator,
                                  startTime: startTime,
                                  endTime: endTime,
                                  days: selectedDays,
                                  enabled: enabled,
                                );

                                setState(() {
                                  if (index == null) {
                                    _schedules.add(newItem);
                                  } else {
                                    _schedules[index] = newItem;
                                  }
                                });

                                Navigator.pop(context);
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: const Icon(Icons.save_rounded),
                        label: Text(
                          index == null ? 'Tambah Jadwal' : 'Simpan Jadwal',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _primary),
      filled: true,
      fillColor: const Color(0xFFF8FAF9),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _primary, width: 1.4),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
  }

  Widget _timeButton({
    required String label,
    required String time,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAF9),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Icon(icon, color: _primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  const SizedBox(height: 3),
                  Text(time, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteSchedule(int index) {
    final deleted = _schedules[index];
    setState(() => _schedules.removeAt(index));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${deleted.name} dihapus'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Batal',
          textColor: Colors.white,
          onPressed: () => setState(() => _schedules.insert(index, deleted)),
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  SHARED UI
  // ════════════════════════════════════════════════
  Widget _surfaceCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }

  String _timeText(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  String _daysText(List<int> days) {
    if (days.length == 7) return 'Setiap Hari';
    return days.map(_shortDayName).join(', ');
  }

  String _shortDayName(int day) {
    switch (day) {
      case 1:
        return 'Sen';
      case 2:
        return 'Sel';
      case 3:
        return 'Rab';
      case 4:
        return 'Kam';
      case 5:
        return 'Jum';
      case 6:
        return 'Sab';
      case 7:
        return 'Min';
      default:
        return '-';
    }
  }

  IconData _actuatorIcon(String actuator) {
    switch (actuator) {
      case 'Pompa':
        return Icons.water_drop_outlined;
      case 'Kipas':
        return Icons.air_rounded;
      case 'Lampu':
        return Icons.lightbulb_outline_rounded;
      default:
        return Icons.device_hub_rounded;
    }
  }

  Color _actuatorColor(String actuator) {
    switch (actuator) {
      case 'Pompa':
        return Colors.blue;
      case 'Kipas':
        return Colors.teal;
      case 'Lampu':
        return Colors.orange;
      default:
        return _primary;
    }
  }
}

class _ModeOption {
  final String label;
  final IconData icon;

  const _ModeOption(this.label, this.icon);
}
