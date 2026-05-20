import 'package:flutter/material.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'history_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({Key? key}) : super(key: key);

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 1; 

  final List<Widget> _screens = [
    const HistoryScreen(),            
    const DashboardScreen(),          
    const SettingsScreen(),     
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 👈 GANTI BAGIAN INI: Menggunakan IndexedStack agar state halaman tetap terjaga & tidak di-load ulang
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        backgroundColor: Colors.white, 
        type: BottomNavigationBarType.fixed, 
        elevation: 10, 
        selectedItemColor: const Color(0xFF1B4E3B), 
        unselectedItemColor: Colors.grey, 
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.insert_chart_outlined), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}