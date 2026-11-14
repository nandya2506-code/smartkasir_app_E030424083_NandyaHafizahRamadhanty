// Mengimpor antarmuka Flutter, pustaka dart async, dan halaman navigasi utama
import 'dart:async';
import 'package:flutter/material.dart';
import 'main_navigation_page.dart';

// Halaman Animasi Layar Pembuka (Splash Screen) Aplikasi SmartKasir
class SplashScreenPage extends StatefulWidget {
  const SplashScreenPage({super.key});

  @override
  State<SplashScreenPage> createState() => _SplashScreenPageState();
}

class _SplashScreenPageState extends State<SplashScreenPage> {
  Timer? _timer;
  int _durasiDetik = 3; // Hitung mundur splash screen 3 detik

  @override
  void initState() {
    super.initState();
    _mulaiHitungMundur();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _mulaiHitungMundur() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_durasiDetik > 1) {
        setState(() {
          _durasiDetik--;
        });
      } else {
        _timer?.cancel();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => MainNavigationPage()),
        );
      }
    }); // Timer.periodic
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E3A8A), // Warna latar biru navy elegan
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Ikon Logo Toko SmartKasir
            const ContainerLogo(),
            const SizedBox(height: 24),
            const Text(
              'SmartKasir Poliban',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Aplikasi Kasir & Manajemen Toko UMKM',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 40),
            // Indikator loading melingkar & hitung mundur
            const CircularProgressIndicator(
              color: Colors.amber,
              strokeWidth: 3,
            ),
            const SizedBox(height: 16),
            Text(
              'Memuat aplikasi dalam $_durasiDetik detik...',
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget bantu opsional untuk wadah ikon logo splash screen
class ContainerLogo extends StatelessWidget {
  const ContainerLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white30, width: 2),
      ),
      child: const Icon(
        Icons.storefront_rounded,
        size: 64,
        color: Colors.amber,
      ),
    );
  }
}