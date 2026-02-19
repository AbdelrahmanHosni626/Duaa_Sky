// lib/main.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

import 'models/person.dart';
import 'providers/prayer_provider.dart';
import 'screens/sky_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Force portrait orientation for the immersive starfield experience
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Transparent status bar to bleed the night sky to the top
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  // ── Hive initialisation ──────────────────────────────────────────────────
  await Hive.initFlutter();
  Hive.registerAdapter(PersonAdapter());
  await Hive.openBox<Person>('people');
  // Generic settings box — stores simple key/value pairs (strings, ints…).
  await Hive.openBox<String>('settings');

  runApp(
    ChangeNotifierProvider(
      create: (_) => PrayerProvider()..init(),
      child: const DuaaSkyApp(),
    ),
  );
}

class DuaaSkyApp extends StatelessWidget {
  const DuaaSkyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ramadan Duaa Sky',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4A7FD4),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF060C18),
        sliderTheme: const SliderThemeData(
          thumbColor: Color(0xFF4A7FD4),
          overlayColor: Color(0x334A7FD4),
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: Color(0xFF0D1B3E),
        ),
      ),
      home: const SkyScreen(),
    );
  }
}