import 'package:flutter/material.dart';
import '../screens/main_navigation.dart'; 
import 'auth_service.dart';               
import 'register_screen.dart';            

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const Icon(Icons.eco, size: 80, color: Color(0xFF1B4E3B)),
              const Text('Selamat Datang', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1B4E3B))),
              const SizedBox(height: 40),
              TextField(controller: _emailController, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
              const SizedBox(height: 16),
              TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline))),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B4E3B), minimumSize: const Size(double.infinity, 50)),
                onPressed: _isLoading ? null : () async {
                  setState(() => _isLoading = true);
                  final result = await AuthService().login(email: _emailController.text, password: _passwordController.text);
                  setState(() => _isLoading = false);

                  if (result['success']) {
                    if (mounted) {
                      // MEMAKSA PINDAH KE MAIN NAVIGATION
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
                      );
                    }
                  } else {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message']), backgroundColor: Colors.red));
                  }
                },
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('LOGIN', style: TextStyle(color: Colors.white)),
              ),
              TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const RegisterScreen())), child: const Text("Daftar Sekarang")),
            ],
          ),
        ),
      ),
    );
  }
}