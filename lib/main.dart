// lib/main.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

import 'models/person.dart';
import 'providers/prayer_provider.dart';
import 'screens/sky_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Orientation & status bar ──────────────────────────────────────────────
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor:           Colors.transparent,
      statusBarBrightness:      Brightness.dark,
      statusBarIconBrightness:  Brightness.light,
    ),
  );

  // ── Hive ──────────────────────────────────────────────────────────────────
  await Hive.initFlutter();
  Hive.registerAdapter(PersonAdapter());
  await Hive.openBox<Person>('people');
  await Hive.openBox<String>('settings');

  // ── Notification service ──────────────────────────────────────────────────
  // Must be initialised before the provider so the timezone database is ready
  // when the provider's init() auto-schedules Fajr on first launch.
  await NotificationService.instance.init();

  // Request notification permission on first run.
  // We do it here (at startup) so the system dialog appears once, naturally,
  // before the user needs to wonder why alarms aren't firing.
  await NotificationService.instance.requestPermissions();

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
          thumbColor:   Color(0xFF4A7FD4),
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