import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const DesaCibinuangApp());
}

class DesaCibinuangApp extends StatelessWidget {
  const DesaCibinuangApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Desa Cibinuang',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: Colors.transparent,
        fontFamily: 'GoogleFonts',
      ),
      // Menerapkan perilaku scroll yang halus & elastis di semua platform
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}