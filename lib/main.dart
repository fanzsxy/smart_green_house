import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart'; 
import 'auth/login_screen.dart';
import 'screens/main_navigation.dart'; 

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(); 
  runApp(const SmartGreenHouseApp());
}

class SmartGreenHouseApp extends StatefulWidget {
  const SmartGreenHouseApp({Key? key}) : super(key: key);

  @override
  State<SmartGreenHouseApp> createState() => _SmartGreenHouseAppState();
}

class _SmartGreenHouseAppState extends State<SmartGreenHouseApp> {
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 👈 MEMASUKKAN GAMBAR KE CACHE MEMORI SEJAK APLIKASI DIBUKA
    precacheImage(const AssetImage("assets/greenhouse.jpeg"), context);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Green House',
      theme: ThemeData(
        primaryColor: const Color(0xFF1B4E3B),
        scaffoldBackgroundColor: const Color(0xFFF5F6F8),
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: Color(0xFF1B4E3B)),
              ),
            );
          }
          if (snapshot.hasData) {
            return const MainNavigationScreen();
          }
          return const LoginScreen();
        },
      ), 
    );
  }
}