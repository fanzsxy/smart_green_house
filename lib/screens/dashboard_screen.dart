import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../widgets/custom_cards.dart';
import '../services/mqtt_service.dart';
import '../auth/auth_service.dart';
import '../auth/login_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // ── Weather ──────────────────────────────────────
  String _temp        = '--°C';
  String _condition   = 'Memuat...';
  String _feelsLike   = '--°C';
  String _location    = 'Mundurejo';
  String _currentDate = 'Memuat waktu...';
  String _iconCode    = '02d'; // 👈 [DIPERBAIKI] Variabel _iconCode sudah ditambahkan
  List<Map<String, dynamic>> _hourlyForecast = [];

  final _mqtt = MqttService();
  late DatabaseReference _dbRef;

  // ── State Chart Interaktif ────────────────────────
  String _selectedSensorChart = 'Soil Moisture'; 
  List<FlSpot> _chartSpots = [];        
  List<FlSpot> _chartSpotsSuhu = [];    
  List<FlSpot> _chartSpotsLembab = [];  
  List<String> _chartLabels = [];
  bool _isLoadingChart = true;

  @override
  void initState() {
    super.initState();
    _mqtt.init(); 
    fetchWeather();
    
    _dbRef = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: 'https://smart-green-house-63f11-default-rtdb.asia-southeast1.firebasedatabase.app'
    ).ref('sensor_history');

    _mqtt.connectionNotifier.addListener(_onUpdate);
    _mqtt.sensorNotifier.addListener(_onUpdate);
    _mqtt.settingsNotifier.addListener(_onUpdate);
    try {
      final dynamic mqttDynamic = _mqtt;
      mqttDynamic.scheduleNotifier.addListener(_onUpdate);
    } catch (_) {}

    _listenToChartData();
  }

  @override
  void dispose() {
    _mqtt.connectionNotifier.removeListener(_onUpdate);
    _mqtt.sensorNotifier.removeListener(_onUpdate);
    _mqtt.settingsNotifier.removeListener(_onUpdate);
    try {
      final dynamic mqttDynamic = _mqtt;
      mqttDynamic.scheduleNotifier.removeListener(_onUpdate);
    } catch (_) {}
    super.dispose();
  }

  void _onUpdate() { if (mounted) setState(() {}); }

  String _getTodayDateStr() {
    final now = DateTime.now();
    return "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";
  }

  // ════════════════════════════════════════════════
  //  AMBIL DATA CHART (HANYA HARI INI)
  // ════════════════════════════════════════════════
  void _listenToChartData() {
    _dbRef.orderByKey().limitToLast(150).onValue.listen((event) {
      if (!mounted) return;
      if (event.snapshot.value == null) {
        setState(() { 
          _isLoadingChart = false; 
          _chartSpots = []; 
          _chartSpotsSuhu = []; 
          _chartSpotsLembab = []; 
        });
        return;
      }

      final Map<dynamic, dynamic> rawData = event.snapshot.value as Map<dynamic, dynamic>;
      
      List<Map<String, dynamic>> records = [];
      rawData.forEach((key, value) {
        if (value is Map) {
          records.add(Map<String, dynamic>.from(value));
        }
      });

      final String todayStr = _getTodayDateStr();
      records = records.where((data) {
        String tanggalData = (data['tanggal'] ?? data['tanggal '] ?? "").toString().trim();
        return tanggalData == todayStr;
      }).toList();

      records.sort((a, b) {
        int tsA = int.tryParse((a['timestamp'] ?? '0').toString()) ?? 0;
        int tsB = int.tryParse((b['timestamp'] ?? '0').toString()) ?? 0;
        return tsA.compareTo(tsB);
      });

      List<FlSpot> spots = [];
      List<FlSpot> spotsSuhu = [];
      List<FlSpot> spotsLembab = [];
      List<String> labels = [];
      
      for (int i = 0; i < records.length; i++) {
        final data = records[i];
        String waktu = (data['waktu'] ?? data['waktu '] ?? '00:00').toString().trim();
        labels.add(waktu);

        if (_selectedSensorChart == 'DHT22 (Suhu & Kelembapan)') {
          double sVal = double.tryParse((data['suhu'] ?? '0').toString()) ?? 0;
          double lVal = double.tryParse((data['lembab'] ?? '0').toString()) ?? 0;
          spotsSuhu.add(FlSpot(i.toDouble(), sVal));
          spotsLembab.add(FlSpot(i.toDouble(), lVal));
        } else {
          double value = 0;
          switch (_selectedSensorChart) {
            case 'Soil Moisture':
              value = double.tryParse((data['tanah'] ?? '0').toString()) ?? 0;
              break;
            case 'LDR (Cahaya)':
              value = double.tryParse((data['cahaya'] ?? '0').toString()) ?? 0;
              break;
            case 'Ultrasonik (Air)':
              value = double.tryParse((data['air'] ?? '0').toString()) ?? 0;
              break;
          }
          spots.add(FlSpot(i.toDouble(), value));
        }
      }

      setState(() {
        _chartSpots = spots;
        _chartSpotsSuhu = spotsSuhu;
        _chartSpotsLembab = spotsLembab;
        _chartLabels = labels;
        _isLoadingChart = false;
      });
    });
  }

  // ════════════════════════════════════════════════
  //  WEATHER API
  // ════════════════════════════════════════════════
  Future<void> fetchWeather() async {
    final now = DateTime.now();
    final days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    final dayName = days[now.weekday - 1];
    final monthName = months[now.month - 1];
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');

    setState(() {
      _currentDate = '$dayName, ${now.day} $monthName $hour.$minute';
    });

    const apiKey = '84b9408da4ccd936151361ef0e21c8f1';
    final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/forecast?q=Jember&appid=$apiKey&units=metric');
    try {
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final data    = jsonDecode(res.body);
        final current = data['list'][0];
        setState(() {
          _temp      = '${current['main']['temp'].round()}°C';
          _feelsLike = '${current['main']['feels_like'].round()}°C';
          _condition = current['weather'][0]['description'];
          _location  = data['city']['name'];
          _iconCode  = current['weather'][0]['icon']; // 👈 [DIPERBAIKI] Mengambil ikon cuaca saat ini dari API
          _hourlyForecast = List<Map<String, dynamic>>.from(
            data['list'].take(5).map((item) {
              final dt = DateTime.fromMillisecondsSinceEpoch(item['dt'] * 1000);
              return {
                'time': '${dt.hour.toString().padLeft(2, '0')}.00',
                'icon': item['weather'][0]['icon'],
              };
            }),
          );
        });
      }
    } catch (e) { debugPrint('Weather: $e'); }
  }

  // ════════════════════════════════════════════════
  //  FUNGSI MEMBUAT BOTTOM SHEET PEMILIH SENSOR
  // ════════════════════════════════════════════════
  void _showSensorPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pilih Sensor Monitor',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Color(0xFF1B4E3B),
                  ),
                ),
                const Text(
                  'Tentukan data grafik realtime yang ingin Anda pantau',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                _buildSheetItem(context, 'Soil Moisture', Icons.grass, Colors.green),
                _buildSheetItem(context, 'DHT22 (Suhu & Kelembapan)', Icons.thermostat, Colors.redAccent),
                _buildSheetItem(context, 'LDR (Cahaya)', Icons.lightbulb, Colors.orange),
                _buildSheetItem(context, 'Ultrasonik (Air)', Icons.waves, Colors.blue),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSheetItem(BuildContext context, String value, IconData icon, Color color) {
    final bool isSelected = _selectedSensorChart == value;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF1B4E3B).withOpacity(0.06) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Icon(icon, color: isSelected ? color : Colors.grey, size: 22),
        title: Text(
          value,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? const Color(0xFF1B4E3B) : Colors.black87,
            fontSize: 14,
          ),
        ),
        trailing: isSelected 
            ? const Icon(Icons.check_circle, color: Color(0xFF1B4E3B), size: 20) 
            : const Icon(Icons.chevron_right, color: Colors.grey, size: 18),
        onTap: () {
          Navigator.pop(context);
          setState(() {
            _selectedSensorChart = value;
            _isLoadingChart = true;
          });
          _listenToChartData();
        },
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  BUILD METHOD
  // ════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final sensor   = _mqtt.sensorData;
    final settings = _mqtt.settingsData;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      drawer: _buildDrawer(),
      body: Stack(
        children: [
          Container(
            height: 240,
            decoration: const BoxDecoration(
              color: Color(0xFF2E3B32), 
              image: DecorationImage(
                image: AssetImage("assets/greenhouse.jpeg"),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  Colors.black45,
                  BlendMode.darken,
                ),
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildAppBar(),
                Padding(
                  padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                  child: CustomCards.buildWeatherCard(
                    temp: _temp, 
                    condition: _condition,
                    feelsLike: _feelsLike, 
                    location: _location,
                    currentDate: _currentDate,
                    forecast: _hourlyForecast,
                    currentIconCode: _iconCode,
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        _buildInteractiveChartCard(),
                        const SizedBox(height: 16),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 2.1,
                          children: [
                            CustomCards.buildSensorCard(Icons.grass,
                                sensor.kelembapanTanah, 'Kelembapan Tanah', Colors.green),
                            CustomCards.buildSensorCard(Icons.lightbulb,
                                sensor.intensitasCahaya, 'Intensitas Cahaya', Colors.orange),
                            CustomCards.buildSensorCard(Icons.thermostat,
                                sensor.suhuRuangan, 'Suhu Ruangan', Colors.redAccent),
                            CustomCards.buildSensorCard(Icons.water_drop,
                                sensor.kelembapanRuangan, 'Kelembapan Ruangan', Colors.blue),
                          ],
                        ),
                        const SizedBox(height: 12),
                        CustomCards.buildSensorCard(
                          Icons.waves, sensor.ketinggianAir, 'Ketinggian Air',
                          Colors.blue, isFullWidth: true, extraInfo: 'Kritis\n20%',
                        ),
                        const SizedBox(height: 20),
                        _buildActuatorSection(settings),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  WIDGET CHART INTERAKTIF (DASHBOARD)
  // ════════════════════════════════════════════════
  Widget _buildInteractiveChartCard() {
    Color chartColor = const Color(0xFF1B4E3B);
    double maxGraphY = 100;

    if (_selectedSensorChart == 'LDR (Cahaya)') {
      chartColor = Colors.orange;
      maxGraphY = 8090; 
    } else if (_selectedSensorChart == 'Ultrasonik (Air)') {
      chartColor = Colors.blue;
      maxGraphY = 100; 
    }

    List<LineChartBarData> lineBarsData = [];

    if (_selectedSensorChart == 'DHT22 (Suhu & Kelembapan)') {
      lineBarsData = [
        LineChartBarData(
          spots: _chartSpotsSuhu,
          isCurved: true,
          color: Colors.redAccent,
          barWidth: 3,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: false),
        ),
        LineChartBarData(
          spots: _chartSpotsLembab,
          isCurved: true,
          color: Colors.blueAccent,
          barWidth: 3,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: false),
        ),
      ];
    } else {
      lineBarsData = [
        LineChartBarData(
          spots: _chartSpots,
          isCurved: true,
          color: chartColor,
          barWidth: 3,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              colors: [chartColor.withOpacity(0.15), chartColor.withOpacity(0.0)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
      ];
    }

    return Container(
      padding: const EdgeInsets.all(16),
      height: 340,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Grafik Monitor', 
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B4E3B)),
                    ),
                    const SizedBox(height: 2),
                    _selectedSensorChart == 'DHT22 (Suhu & Kelembapan)'
                        ? const Row(
                            children: [
                              Icon(Icons.circle, size: 8, color: Colors.redAccent),
                              SizedBox(width: 4),
                              Text('Suhu', style: TextStyle(fontSize: 10, color: Colors.grey)),
                              SizedBox(width: 8),
                              Icon(Icons.circle, size: 8, color: Colors.blueAccent),
                              SizedBox(width: 4),
                              Text('Lembab', style: TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          )
                        : const Text('Data Realtime Hari Ini', style: TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _showSensorPicker(context),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B4E3B).withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF1B4E3B).withOpacity(0.1), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _selectedSensorChart,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF1B4E3B), fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.unfold_more_rounded, size: 14, color: Color(0xFF1B4E3B)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          Expanded(
            child: _isLoadingChart
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF1B4E3B)))
                : (_chartSpots.isEmpty && _chartSpotsSuhu.isEmpty)
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.stacked_line_chart, size: 40, color: Colors.grey.shade300),
                            const SizedBox(height: 8),
                            const Text('Belum ada data sensor masuk hari ini', style: TextStyle(color: Colors.grey, fontSize: 11)),
                          ],
                        ),
                      )
                    : LineChart(
                        LineChartData(
                          clipData: const FlClipData.all(), 
                          minY: 0,
                          maxY: maxGraphY,
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval: maxGraphY / 5,
                            getDrawingHorizontalLine: (v) => FlLine(color: Colors.grey.withOpacity(0.12), strokeWidth: 1),
                          ),
                          titlesData: FlTitlesData(
                            show: true,
                            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: _selectedSensorChart == 'LDR (Cahaya)' ? 40 : 30,
                                getTitlesWidget: (v, m) {
                                  return Text(v.toInt().toString(), style: const TextStyle(fontSize: 9, color: Colors.grey));
                                },
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 22,
                                interval: _chartLabels.length > 6 ? (_chartLabels.length / 5).floorToDouble() : 1,
                                getTitlesWidget: (v, m) {
                                  int idx = v.toInt();
                                  if (idx >= 0 && idx < _chartLabels.length) {
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6.0),
                                      child: Text(_chartLabels[idx], style: const TextStyle(fontSize: 8, color: Colors.grey)),
                                    );
                                  }
                                  return const Text('');
                                },
                              ),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          lineBarsData: lineBarsData,
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  UI COMPONENTS (APPBAR, DRAWER, ACTUATOR)
  // ════════════════════════════════════════════════
  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Builder(builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          )),
          Column(children: [
            const Text('Smart Green House',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            Row(children: [
              Icon(Icons.wifi, size: 12,
                  color: _mqtt.isConnected ? Colors.greenAccent : Colors.red),
              const SizedBox(width: 4),
              Text(_mqtt.isConnected ? 'Connected' : 'Disconnected',
                  style: const TextStyle(color: Colors.white, fontSize: 10)),
            ]),
          ]),
          IconButton(
            icon: const Icon(Icons.sync, color: Colors.white),
            onPressed: () {
              fetchWeather();
              _mqtt.reconnect();
              _listenToChartData();

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Menyegarkan data cuaca & chart...'),
                  backgroundColor: const Color(0xFF1B4E3B),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 60, left: 24, bottom: 24),
            decoration: const BoxDecoration(color: Color(0xFF2E3B32)),
            child: const Text('ADMIN - Smart Green House',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: Color(0xFF1B4E3B)),
            title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
            onTap: () async {
              await AuthService().logout();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActuatorSection(SettingsData s) {
    if (s.mode == 'Penjadwalan') {
      return _buildScheduleActuatorSection(s);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomCards.buildActuatorCard(
            title       : 'Pompa Air',
            targetLabel : 'Target Kelembapan Tanah',
            startVal    : '${s.startTanah}%',
            stopVal     : '${s.stopTanah}%',
            startLabel  : 'Batas Kering',
            stopLabel   : 'Batas Basah',
            mode        : s.mode,
            isPowerOn   : s.isPowerOn,
            isActuatorOn: s.isPowerOn && s.pompaOn,
          ),
          const SizedBox(width: 12),
          CustomCards.buildActuatorCard(
            title       : 'Kipas',
            targetLabel : 'Target Suhu Ruangan',
            startVal    : '${s.startSuhu}°',
            stopVal     : '${s.stopSuhu}°',
            startLabel  : 'Batas Panas',
            stopLabel   : 'Batas Dingin',
            mode        : s.mode,
            isPowerOn   : s.isPowerOn,
            isActuatorOn: s.isPowerOn && s.kipasOn,
          ),
          const SizedBox(width: 12),
          CustomCards.buildActuatorCard(
            title       : 'Lampu',
            targetLabel : 'Target Intensitas Cahaya',
            startVal    : '${s.startLux} Lux',
            stopVal     : '${s.stopLux} Lux',
            startLabel  : 'Batas Gelap',
            stopLabel   : 'Batas Terang',
            mode        : s.mode,
            isPowerOn   : s.isPowerOn,
            isActuatorOn: s.isPowerOn && s.lampuOn,
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleActuatorSection(SettingsData s) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildScheduleActuatorCard(
            title: 'Pompa Air',
            actuator: 'pompa',
            icon: Icons.water_drop_outlined,
            color: Colors.blue,
            isSystemOn: s.isPowerOn,
          ),
          const SizedBox(width: 12),
          _buildScheduleActuatorCard(
            title: 'Kipas',
            actuator: 'kipas',
            icon: Icons.air_rounded,
            color: Colors.teal,
            isSystemOn: s.isPowerOn,
          ),
          const SizedBox(width: 12),
          _buildScheduleActuatorCard(
            title: 'Lampu',
            actuator: 'lampu',
            icon: Icons.lightbulb_outline_rounded,
            color: Colors.orange,
            isSystemOn: s.isPowerOn,
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleActuatorCard({
    required String title,
    required String actuator,
    required IconData icon,
    required Color color,
    required bool isSystemOn,
  }) {
    final now = DateTime.now();
    final today = now.weekday;
    final currentMinute = now.hour * 60 + now.minute;

    final allSchedules = _getSchedulesSafe();

    final todaySchedules = allSchedules.where((item) {
      final itemActuator = _scheduleString(item, 'actuator').toLowerCase();
      final enabled = _scheduleBool(item, 'enabled');
      final days = _scheduleDays(item);
      return enabled && itemActuator == actuator.toLowerCase() && days.contains(today);
    }).toList();

    todaySchedules.sort((a, b) {
      return _scheduleString(a, 'startTime').compareTo(_scheduleString(b, 'startTime'));
    });

    dynamic runningSchedule;
    dynamic nextSchedule;

    for (final item in todaySchedules) {
      final startTime = _scheduleString(item, 'startTime');
      final endTime = _scheduleString(item, 'endTime');

      if (_isNowBetween(startTime, endTime)) {
        runningSchedule = item;
        break;
      }

      if (_timeToMinute(startTime) > currentMinute && nextSchedule == null) {
        nextSchedule = item;
      }
    }

    return Container(
      width: 280,
      height: 390,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF123D32),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _pillBadge(
                icon: Icons.schedule_rounded,
                label: 'Penjadwalan',
                color: const Color(0xFF1B4E3B),
              ),
              _pillBadge(
                icon: Icons.power_settings_new_rounded,
                label: isSystemOn ? 'Sistem ON' : 'Sistem OFF',
                color: isSystemOn ? Colors.green : Colors.grey,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(color: Colors.grey.shade300),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Status Jadwal',
                style: TextStyle(
                  color: Color(0xFF123D32),
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            !isSystemOn
                ? 'Sistem Nonaktif'
                : (runningSchedule != null ? 'Sedang Berjalan' : 'Berikutnya'),
            style: const TextStyle(
              color: Color(0xFF1B4E3B),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          if (!isSystemOn)
            _infoBox('Power System sedang OFF')
          else if (runningSchedule != null)
            _scheduleMainInfo(runningSchedule, Colors.green)
          else if (nextSchedule != null)
            _scheduleMainInfo(nextSchedule, color)
          else
            _infoBox('Tidak ada jadwal berikutnya hari ini'),
          const SizedBox(height: 16),
          const Text(
            'Jadwal Hari Ini',
            style: TextStyle(
              color: Color(0xFF123D32),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: todaySchedules.isEmpty
                ? const Text(
                    'Belum ada jadwal aktif',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  )
                : SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: todaySchedules
                          .map((item) => _todayScheduleRow(item))
                          .toList(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _infoBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: Colors.grey),
      ),
    );
  }

  Widget _scheduleMainInfo(dynamic item, Color color) {
    final name = _scheduleString(item, 'name');
    final startTime = _scheduleString(item, 'startTime');
    final endTime = _scheduleString(item, 'endTime');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name.isEmpty ? 'Jadwal' : name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$startTime - $endTime',
            style: const TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayScheduleRow(dynamic item) {
    final nowMinute = DateTime.now().hour * 60 + DateTime.now().minute;
    final startTime = _scheduleString(item, 'startTime');
    final endTime = _scheduleString(item, 'endTime');
    final end = _timeToMinute(endTime);
    final name = _scheduleString(item, 'name');

    IconData rowIcon;
    Color rowColor;

    if (_isNowBetween(startTime, endTime)) {
      rowIcon = Icons.circle;
      rowColor = Colors.green;
    } else if (nowMinute > end) {
      rowIcon = Icons.check_circle;
      rowColor = Colors.grey;
    } else {
      rowIcon = Icons.radio_button_unchecked;
      rowColor = Colors.orange;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Icon(rowIcon, size: 14, color: rowColor),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              '$startTime - $endTime $name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  List<dynamic> _getSchedulesSafe() {
    try {
      final dynamic mqttDynamic = _mqtt;
      final schedules = mqttDynamic.schedules;
      if (schedules is List) return schedules;
    } catch (_) {}
    return [];
  }

  String _scheduleString(dynamic item, String key) {
    try {
      if (item is Map) return item[key]?.toString() ?? '';
      final dynamic d = item;
      switch (key) {
        case 'name':
          return d.name?.toString() ?? '';
        case 'actuator':
          return d.actuator?.toString() ?? '';
        case 'startTime':
          return d.startTime?.toString() ?? '';
        case 'endTime':
          return d.endTime?.toString() ?? '';
      }
    } catch (_) {}
    return '';
  }

  bool _scheduleBool(dynamic item, String key) {
    try {
      if (item is Map) return item[key] == true;
      final dynamic d = item;
      if (key == 'enabled') return d.enabled == true;
    } catch (_) {}
    return false;
  }

  List<int> _scheduleDays(dynamic item) {
    try {
      dynamic raw;
      if (item is Map) {
        raw = item['days'];
      } else {
        final dynamic d = item;
        raw = d.days;
      }

      if (raw is List) {
        return raw
            .map((e) => int.tryParse(e.toString()) ?? 0)
            .where((e) => e > 0)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  int _timeToMinute(String time) {
    final parts = time.split(':');
    if (parts.length < 2) return 0;

    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    return hour * 60 + minute;
  }

  bool _isNowBetween(String startTime, String endTime) {
    final now = DateTime.now();
    final current = now.hour * 60 + now.minute;

    final start = _timeToMinute(startTime);
    final end = _timeToMinute(endTime);

    if (start <= end) {
      return current >= start && current < end;
    } else {
      return current >= start || current < end;
    }
  }
}