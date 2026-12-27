import 'package:flutter/material.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hero_section.dart';
import '../widgets/info_section.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppScaffold(
      child: Column(
        children: [
          HeroSection(),
          InfoSection(),
        ],
      ),
    );
  }
}