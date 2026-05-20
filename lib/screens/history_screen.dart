import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({Key? key}) : super(key: key);

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  DateTime _selectedDate = DateTime.now();
  
  // Stream global agar data tidak ditarik ulang secara paksa saat pindah tab
  late Stream<DatabaseEvent> _sensorStream;
  late Stream<DatabaseEvent> _actuatorStream;

  @override
  void initState() {
    super.initState();
    
    final FirebaseDatabase database = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: 'https://smart-green-house-63f11-default-rtdb.asia-southeast1.firebasedatabase.app'
    );

    // Inisialisasi query dan kunci sebagai BroadcastStream
    _sensorStream = database.ref('sensor_history').orderByKey().limitToLast(150).onValue.asBroadcastStream();
    _actuatorStream = database.ref('actuator_history').orderByKey().limitToLast(100).onValue.asBroadcastStream();
  }

  String _getFormattedDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return "$d-$m-$y";
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1B4E3B),
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String targetDateStr = _getFormattedDate(_selectedDate);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6F8),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'Riwayat Sistem',
            style: TextStyle(color: Color(0xFF1B4E3B), fontWeight: FontWeight.bold, fontSize: 24),
          ),
          bottom: const TabBar(
            labelColor: Color(0xFF1B4E3B),
            unselectedLabelColor: Colors.grey,
            indicatorColor: Color(0xFF1B4E3B),
            indicatorWeight: 3,
            tabs: [
              Tab(icon: Icon(Icons.analytics_outlined), text: 'Grafik Sensor'),
              Tab(icon: Icon(Icons.developer_board), text: 'Log Aktuator'),
            ],
          ),
        ),
        body: Column(
          children: [
            // ── HEADER GLOBAL: PEMILIH TANGGAL ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              color: Colors.white,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Data pada tanggal:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      const SizedBox(height: 2),
                      Text(
                        targetDateStr,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1B4E3B)),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _pickDate(context),
                    icon: const Icon(Icons.calendar_month, size: 16, color: Colors.white),
                    label: const Text('Pilih Tanggal', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B4E3B),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 1),

            Expanded(
              child: TabBarView(
                children: [
                  SensorTabWidget(stream: _sensorStream, targetDateStr: targetDateStr),
                  ActuatorTabWidget(stream: _actuatorStream, targetDateStr: targetDateStr),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════
  //  WIDGET UTAMA KARTU PEMBUNGKUS GRAFIK (FIXED OVERFLOW)
  // ════════════════════════════════════════════════
  static Widget buildChartCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget chart,
    Widget? legend,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(20),
      height: 340, 
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 12, offset: const Offset(0, 6))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B4E3B).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: const Color(0xFF1B4E3B)),
              ),
              const SizedBox(width: 12),
              
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title, 
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1B4E3B))
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle, 
                      style: const TextStyle(fontSize: 10, color: Colors.grey)
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (legend != null) ...[
            const SizedBox(height: 12),
            Center(child: legend), 
          ],
          const SizedBox(height: 16),
          Expanded(child: chart),
        ],
      ),
    );
  }

  static Widget buildEmptyState(String date) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_toggle_off, size: 54, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            'Tidak ada riwayat data pada\ntanggal $date',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════
//  WIDGET TAB SENSOR (KEEP ALIVE AKTIF)
// ════════════════════════════════════════════════
class SensorTabWidget extends StatefulWidget {
  final Stream<DatabaseEvent> stream;
  final String targetDateStr;

  const SensorTabWidget({Key? key, required this.stream, required this.targetDateStr}) : super(key: key);

  @override
  State<SensorTabWidget> createState() => _SensorTabWidgetState();
}

class _SensorTabWidgetState extends State<SensorTabWidget> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true; 

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    return StreamBuilder<DatabaseEvent>(
      stream: widget.stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Gagal memuat grafik', style: TextStyle(color: Colors.red)));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Color(0xFF1B4E3B)));
        if (!snapshot.hasData || snapshot.data?.snapshot.value == null) return _HistoryScreenState.buildEmptyState(widget.targetDateStr);

        final Map<dynamic, dynamic> rawData = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
        final sortedKeys = rawData.keys.toList()..sort();

        List<FlSpot> tanahSpots  = [];
        List<FlSpot> suhuSpots   = [];
        List<FlSpot> lembabSpots = [];
        List<FlSpot> cahayaSpots = [];
        List<FlSpot> airSpots    = []; // 👈 Menampung koordinat chart ultrasonik air
        List<String> timeLabels  = [];

        int index = 0;
        for (var key in sortedKeys) {
          final data = rawData[key];
          if (data == null) continue;

          String tanggalData = (data['tanggal'] ?? data['tanggal '] ?? "").toString().trim();
          final String cleanTargetDate = widget.targetDateStr.trim();

          if (tanggalData == cleanTargetDate) {
            double tanah  = double.tryParse((data['tanah'] ?? data['tanah '] ?? '0').toString()) ?? 0;
            double suhu   = double.tryParse((data['suhu'] ?? data['suhu '] ?? '0').toString()) ?? 0;
            double lembab = double.tryParse((data['lembab'] ?? data['lembab '] ?? '0').toString()) ?? 0;
            double cahaya = double.tryParse((data['cahaya'] ?? data['cahaya '] ?? '0').toString()) ?? 0;
            double air    = double.tryParse((data['air'] ?? data['air '] ?? '0').toString()) ?? 0; // 👈 Extract field air dari database
            String waktu  = (data['waktu'] ?? data['waktu '] ?? '00:00').toString().trim();

            if (tanah < 0 || tanah > 100 || suhu < -10 || suhu > 100 || lembab < 0 || lembab > 100 || cahaya < 0 || air < 0) {
              continue;
            }

            tanahSpots.add(FlSpot(index.toDouble(), tanah));
            suhuSpots.add(FlSpot(index.toDouble(), suhu));
            lembabSpots.add(FlSpot(index.toDouble(), lembab));
            cahayaSpots.add(FlSpot(index.toDouble(), cahaya));
            airSpots.add(FlSpot(index.toDouble(), air)); // 👈 Simpan titik FlSpot air
            timeLabels.add(waktu);
            index++;
          }
        }

        if (tanahSpots.isEmpty) return _HistoryScreenState.buildEmptyState(widget.targetDateStr);

        return ListView(
          padding: const EdgeInsets.all(20),
          physics: const BouncingScrollPhysics(),
          children: [
            _HistoryScreenState.buildChartCard(
              title: 'Kelembapan Tanah',
              subtitle: 'Persentase kandungan air dalam tanah (Soil Moisture)',
              icon: Icons.grass,
              chart: _buildPercentageChart(tanahSpots, const Color(0xFF1B4E3B), timeLabels),
            ),
            _HistoryScreenState.buildChartCard(
              title: 'Suhu & Kelembapan Udara',
              subtitle: 'Perbandingan suhu lingkungan dan kelembapan udara (DHT22)',
              icon: Icons.thermostat,
              legend: _buildDoubleLegend('Suhu (°C)', Colors.redAccent, 'Kelembapan (%)', Colors.blueAccent),
              chart: _buildDoubleLineChart(suhuSpots, Colors.redAccent, lembabSpots, Colors.blueAccent, timeLabels),
            ),
            _HistoryScreenState.buildChartCard(
              title: 'Intensitas Cahaya',
              subtitle: 'Tingkat kekuatan radiasi cahaya dalam Lux (LDR)',
              icon: Icons.lightbulb,
              chart: _buildLuxChart(cahayaSpots, Colors.orange, timeLabels),
            ),
            // ── GRAPH ADDITION: ULTRASONIK (KETINGGIAN AIR) ──
            _HistoryScreenState.buildChartCard(
              title: 'Ketinggian Air',
              subtitle: 'Grafik pemantauan kapasitas air dalam tandon (Ultrasonik)',
              icon: Icons.waves,
              chart: _buildPercentageChart(airSpots, Colors.blue, timeLabels),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPercentageChart(List<FlSpot> spots, Color color, List<String> timeLabels) {
    return LineChart(LineChartData(
      clipData: const FlClipData.all(), // 👈 Mencegah kebocoran kurva keluar batas box card grafik
      minY: 0, maxY: 100,
      gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 20, getDrawingHorizontalLine: (v) => FlLine(color: Colors.grey.withOpacity(0.12), strokeWidth: 1)),
      titlesData: FlTitlesData(
        show: true, rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)), topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 35, getTitlesWidget: (v, m) => v % 20 != 0 ? const Text('') : Text(v.toInt().toString(), style: const TextStyle(fontSize: 10, color: Colors.grey)))),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 25, interval: timeLabels.length > 6 ? (timeLabels.length / 5).floorToDouble() : 1, getTitlesWidget: (v, m) => (v.toInt() >= 0 && v.toInt() < timeLabels.length) ? Padding(padding: const EdgeInsets.only(top: 6.0), child: Text(timeLabels[v.toInt()], style: const TextStyle(fontSize: 9, color: Colors.grey))) : const Text(''))),
      ),
      borderData: FlBorderData(show: false),
      lineBarsData: [LineChartBarData(spots: spots, isCurved: true, color: color, barWidth: 3, isStrokeCapRound: true, dotData: const FlDotData(show: false), belowBarData: BarAreaData(show: true, gradient: LinearGradient(colors: [color.withOpacity(0.18), color.withOpacity(0.0)], begin: Alignment.topCenter, end: Alignment.bottomCenter)))],
    ));
  }

  Widget _buildDoubleLineChart(List<FlSpot> spots1, Color color1, List<FlSpot> spots2, Color color2, List<String> timeLabels) {
    return LineChart(LineChartData(
      clipData: const FlClipData.all(), // 👈 Amankan kurva ganda dht22 dari overflow
      minY: 0, maxY: 100,
      gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 20, getDrawingHorizontalLine: (v) => FlLine(color: Colors.grey.withOpacity(0.12), strokeWidth: 1)),
      titlesData: FlTitlesData(
        show: true, rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)), topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 35, getTitlesWidget: (v, m) => v % 20 != 0 ? const Text('') : Text(v.toInt().toString(), style: const TextStyle(fontSize: 10, color: Colors.grey)))),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 25, interval: timeLabels.length > 6 ? (timeLabels.length / 5).floorToDouble() : 1, getTitlesWidget: (v, m) => (v.toInt() >= 0 && v.toInt() < timeLabels.length) ? Padding(padding: const EdgeInsets.only(top: 6.0), child: Text(timeLabels[v.toInt()], style: const TextStyle(fontSize: 9, color: Colors.grey))) : const Text(''))),
      ),
      borderData: FlBorderData(show: false),
      lineBarsData: [
        LineChartBarData(spots: spots1, isCurved: true, color: color1, barWidth: 3, isStrokeCapRound: true, dotData: const FlDotData(show: false)),
        LineChartBarData(spots: spots2, isCurved: true, color: color2, barWidth: 3, isStrokeCapRound: true, dotData: const FlDotData(show: false)),
      ],
    ));
  }

  Widget _buildLuxChart(List<FlSpot> spots, Color color, List<String> timeLabels) {
    return LineChart(LineChartData(
      clipData: const FlClipData.all(), // 👈 Amankan kurva ldr lux dari overflow
      minY: 0,
      gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 5000, getDrawingHorizontalLine: (v) => FlLine(color: Colors.grey.withOpacity(0.12), strokeWidth: 1)),
      titlesData: FlTitlesData(
        show: true, rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)), topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 42, getTitlesWidget: (v, m) => v % 5000 != 0 ? const Text('') : Text(v.toInt().toString(), style: const TextStyle(fontSize: 9, color: Colors.grey)))),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 25, interval: timeLabels.length > 6 ? (timeLabels.length / 5).floorToDouble() : 1, getTitlesWidget: (v, m) => (v.toInt() >= 0 && v.toInt() < timeLabels.length) ? Padding(padding: const EdgeInsets.only(top: 6.0), child: Text(timeLabels[v.toInt()], style: const TextStyle(fontSize: 9, color: Colors.grey))) : const Text(''))),
      ),
      borderData: FlBorderData(show: false),
      lineBarsData: [LineChartBarData(spots: spots, isCurved: true, color: color, barWidth: 3, isStrokeCapRound: true, dotData: const FlDotData(show: false), belowBarData: BarAreaData(show: true, gradient: LinearGradient(colors: [color.withOpacity(0.18), color.withOpacity(0.0)], begin: Alignment.topCenter, end: Alignment.bottomCenter)))],
    ));
  }

  Widget _buildDoubleLegend(String v1, Color c1, String v2, Color c2) {
    return Wrap(
      spacing: 16, 
      runSpacing: 6, 
      alignment: WrapAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 8, color: c1),
            const SizedBox(width: 6),
            Text(v1, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 8, color: c2),
            const SizedBox(width: 6),
            Text(v2, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          ],
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════
// ════════════════════════════════════════════════
//  WIDGET TAB LOG AKTUATOR (FIXED MODE + HISTORY)
// ════════════════════════════════════════════════
class ActuatorTabWidget extends StatefulWidget {
  final Stream<DatabaseEvent> stream;
  final String targetDateStr;

  const ActuatorTabWidget({
    Key? key,
    required this.stream,
    required this.targetDateStr,
  }) : super(key: key);

  @override
  State<ActuatorTabWidget> createState() => _ActuatorTabWidgetState();
}

class _ActuatorTabWidgetState extends State<ActuatorTabWidget>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return StreamBuilder<DatabaseEvent>(
      stream: widget.stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Gagal memuat log aktivitas',
              style: TextStyle(color: Colors.red),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF1B4E3B)),
          );
        }

        if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
          return _HistoryScreenState.buildEmptyState(widget.targetDateStr);
        }

        final Map<dynamic, dynamic> rawData =
            snapshot.data!.snapshot.value as Map<dynamic, dynamic>;

        final sortedKeys = rawData.keys.toList();
        sortedKeys.sort((a, b) => b.toString().compareTo(a.toString()));

        final List<Map<String, dynamic>> logList = [];
        final String cleanTargetDate = widget.targetDateStr.trim();

        for (final key in sortedKeys) {
          final data = rawData[key];
          if (data == null) continue;

          final String tanggalData =
              (data['tanggal'] ?? data['tanggal '] ?? '').toString().trim();

          if (tanggalData == cleanTargetDate) {
            final alat = (data['alat'] ??
                    data['alat '] ??
                    data['aktuator'] ??
                    data['actuator'] ??
                    'Alat Tidak Diketahui')
                .toString()
                .trim();

            final status = (data['status'] ?? data['status '] ?? 'UNKNOWN')
                .toString()
                .trim();

            final mode = (data['mode'] ?? data['source'] ?? '-')
                .toString()
                .trim();

            logList.add({
              'alat': alat,
              'status': status,
              'mode': mode,
              'keterangan': (data['keterangan'] ??
                      data['keterangan '] ??
                      '$alat $status melalui mode $mode')
                  .toString()
                  .trim(),
              'waktu': (data['waktu'] ?? data['waktu '] ?? '00:00')
                  .toString()
                  .trim(),
            });
          }
        }

        if (logList.isEmpty) {
          return _HistoryScreenState.buildEmptyState(widget.targetDateStr);
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          physics: const BouncingScrollPhysics(),
          itemCount: logList.length,
          itemBuilder: (context, index) {
            final log = logList[index];
            final bool isOn = log['status'].toString().toUpperCase() == 'ON';

            IconData itemIcon = Icons.device_unknown;
            Color itemColor = Colors.grey;

            final String namaAlat = log['alat'].toString().toLowerCase();
            if (namaAlat.contains('pompa')) {
              itemIcon = Icons.water_drop;
              itemColor = Colors.blue;
            } else if (namaAlat.contains('kipas')) {
              itemIcon = Icons.wind_power;
              itemColor = Colors.teal;
            } else if (namaAlat.contains('lampu')) {
              itemIcon = Icons.lightbulb;
              itemColor = Colors.orange;
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isOn
                              ? itemColor.withOpacity(0.12)
                              : Colors.grey.shade100,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          itemIcon,
                          color: isOn ? itemColor : Colors.grey,
                          size: 20,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        log['waktu'],
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                log['alat'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Color(0xFF1B4E3B),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isOn
                                    ? Colors.green.withOpacity(0.10)
                                    : Colors.red.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                log['status'].toString().toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isOn ? Colors.green : Colors.red,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          log['keterangan'],
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B4E3B).withOpacity(0.08),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Mode: ${log['mode']}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF1B4E3B),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
