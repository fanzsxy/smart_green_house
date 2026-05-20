import 'package:flutter/material.dart';

class CustomCards {
  // ════════════════════════════════════════════════
  //  WEATHER CARD
  // ════════════════════════════════════════════════
  static Widget buildWeatherCard({
    required String temp,
    required String condition,
    required String feelsLike,
    required String location,
    required String currentDate,
    required String currentIconCode,
    required List<Map<String, dynamic>> forecast,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Lokasi & Tanggal ───────────────────────
          Row(children: [
            const Icon(Icons.location_on, size: 18, color: Colors.black87),
            const SizedBox(width: 6),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(location,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)),
              Text(currentDate,
                  style: const TextStyle(color: Colors.grey, fontSize: 10)),
            ]),
          ]),
          const SizedBox(height: 16),

          // ── Suhu, Ikon Utama & Kondisi ─────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Menggunakan helper pemetaan ikon yang lebih profesional
              _getWeatherIcon(currentIconCode, size: 56),

              Text(temp,
                  style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5)),

              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(condition,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black54)),
                const SizedBox(height: 2),
                Text('Terasa Seperti $feelsLike',
                    style: const TextStyle(fontSize: 10, color: Colors.grey)),
              ]),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Color(0xFFEEEEEE)),
          ),

          // ── Forecast Per Jam ───────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: forecast
                .map((item) => _buildHourlyWeather(item['time'], item['icon']))
                .toList(),
          ),
        ],
      ),
    );
  }

  static Widget _buildHourlyWeather(String time, String iconCode) {
    return Column(children: [
      Text(time,
          style: const TextStyle(
              fontSize: 11, color: Colors.black87, fontWeight: FontWeight.w500)),
      const SizedBox(height: 8),
      // Menggunakan ikon vektor, bukan gambar dari URL yang pecah
      _getWeatherIcon(iconCode, size: 28),
    ]);
  }

  // ════════════════════════════════════════════════
  //  HELPER: WEATHER ICON MAPPER
  // ════════════════════════════════════════════════
  static Widget _getWeatherIcon(String code, {double size = 30}) {
    IconData iconData;
    Color iconColor;

    switch (code) {
      case '01d': // Clear sky day
        iconData = Icons.wb_sunny_rounded;
        iconColor = Colors.orangeAccent;
        break;
      case '01n': // Clear sky night
        iconData = Icons.nightlight_round;
        iconColor = Colors.indigo.shade300;
        break;
      case '02d': // Few clouds day
        iconData = Icons.wb_cloudy_rounded;
        iconColor = Colors.orange.shade300;
        break;
      case '02n': // Few clouds night
      case '03d': // Scattered clouds
      case '03n':
      case '04d': // Broken clouds
      case '04n':
        iconData = Icons.cloud_rounded;
        iconColor = Colors.blueGrey.shade300;
        break;
      case '09d': // Shower rain
      case '09n':
      case '10d': // Rain
      case '10n':
        iconData = Icons.water_drop_rounded;
        iconColor = Colors.lightBlue;
        break;
      case '11d': // Thunderstorm
      case '11n':
        iconData = Icons.thunderstorm_rounded;
        iconColor = Colors.deepPurple.shade400;
        break;
      case '13d': // Snow
      case '13n':
        iconData = Icons.ac_unit_rounded;
        iconColor = Colors.cyan.shade300;
        break;
      case '50d': // Mist
      case '50n':
        iconData = Icons.dehaze_rounded;
        iconColor = Colors.grey.shade400;
        break;
      default:
        iconData = Icons.cloud_rounded;
        iconColor = Colors.blueGrey;
    }

    return Icon(iconData, size: size, color: iconColor);
  }

  // ════════════════════════════════════════════════
  //  SENSOR CARD
  // ════════════════════════════════════════════════
  static Widget buildSensorCard(
    IconData icon,
    String value,
    String label,
    Color iconColor, {
    bool isFullWidth = false,
    String? extraInfo,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(icon, color: iconColor, size: 24),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
              Text(label,
                  style: const TextStyle(fontSize: 9, color: Colors.grey)),
            ],
          ),
        ),
        if (extraInfo != null)
          Text(extraInfo,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 9, color: Colors.grey)),
      ]),
    );
  }

  // ════════════════════════════════════════════════
  //  ACTUATOR CARD
  // ════════════════════════════════════════════════
  static Widget buildActuatorCard({
    required String title,
    required String targetLabel,
    required String startVal,
    required String stopVal,
    required String startLabel,
    required String stopLabel,
    String mode = 'Otomatis',
    bool isPowerOn = true,
    bool isActuatorOn = false,
  }) {
    final bool isOtomatis = mode == 'Otomatis';

    return Container(
      width: 280,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Judul ────────────────────────────────
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B4E3B),
                  fontSize: 14)),
          const SizedBox(height: 12),

          // ── Baris Mode + Power ───────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Mode badge
              _badge(
                label: isOtomatis ? 'Otomatis' : 'Manual',
                icon: Icons.settings,
                color: const Color(0xFF1B4E3B),
              ),

              // Power badge
              _badge(
                label: isPowerOn ? 'Sistem ON' : 'Sistem OFF',
                icon: isPowerOn
                    ? Icons.power_settings_new
                    : Icons.power_settings_new_outlined,
                color: isPowerOn ? Colors.green : Colors.grey,
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(),
          ),

          // ════════════════════════════════════════
          //  KONTEN BERBEDA PER MODE
          // ════════════════════════════════════════
          if (isOtomatis) ...[
            // ── Mode Otomatis: tampilkan threshold ─
            Row(children: [
              const Icon(Icons.tune, size: 14, color: Color(0xFF1B4E3B)),
              const SizedBox(width: 4),
              Flexible(
                child: Text(targetLabel,
                    style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1B4E3B))),
              ),
            ]),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _thresholdCol('Start', startVal, startLabel, Colors.green),
                Container(height: 30, width: 1, color: Colors.grey.shade300),
                _thresholdCol('Stop', stopVal, stopLabel, Colors.red),
              ],
            ),
          ] else ...[
            // ── Mode Manual: tampilkan status ON/OFF ─
            Center(
              child: Column(children: [
                // Lingkaran status besar
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: !isPowerOn
                        ? Colors.grey.shade200
                        : isActuatorOn
                            ? Colors.green.withOpacity(0.12)
                            : Colors.red.withOpacity(0.10),
                  ),
                  child: Icon(
                    Icons.power_settings_new,
                    size: 32,
                    color: !isPowerOn
                        ? Colors.grey
                        : isActuatorOn
                            ? Colors.green
                            : Colors.red,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  !isPowerOn
                      ? 'SYSTEM OFF'
                      : isActuatorOn
                          ? 'ON'
                          : 'OFF',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: !isPowerOn
                        ? Colors.grey
                        : isActuatorOn
                            ? Colors.green
                            : Colors.red,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  !isPowerOn
                      ? 'Sistem dimatikan'
                      : isActuatorOn
                          ? '$title sedang aktif'
                          : '$title sedang tidak aktif',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  // ── Helper: badge kecil ──────────────────────────
  static Widget _badge({
    required String label,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.bold, color: color)),
      ]),
    );
  }

  // ── Helper: kolom threshold ──────────────────────
  static Widget _thresholdCol(
      String header, String value, String label, Color color) {
    return Column(children: [
      Text(header,
          style: TextStyle(
              fontSize: 9, color: color, fontWeight: FontWeight.bold)),
      const SizedBox(height: 2),
      Text(value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey)),
    ]);
  }
}