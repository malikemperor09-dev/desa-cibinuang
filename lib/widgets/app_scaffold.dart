import 'package:flutter/material.dart';
import 'navbar.dart';
import 'footer.dart';

class AppScaffold extends StatelessWidget {
  final Widget child;

  const AppScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: const NetworkImage(
              'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcRLV3A2a6K_14kAItbsNCVd60AxlgzLSu6-S7EC-lvr1TM0Q1tMQD2Xs-Q&s=10',
            ),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withOpacity(0.45),
              BlendMode.darken,
            ),
          ),
        ),
        child: Column(
          children: [
            const Navbar(),
            // Konten Utama dibungkus Expanded & SingleChildScrollView agar bisa digulir
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 20), // Jarak aman agar konten tidak tertutup footer
                  child: child,
                ),
              ),
            ),
            // Footer diposisikan di luar scroll, sehingga menetap permanen di bawah
            const Footer(),
          ],
        ),
      ),
    );
  }
}