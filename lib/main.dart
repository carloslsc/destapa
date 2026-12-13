import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio.dart';
import 'fonts.dart';
import 'main_menu.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const DestapaApp());
}

class DestapaApp extends StatefulWidget {
  const DestapaApp({super.key});

  @override
  State<DestapaApp> createState() => _DestapaAppState();
}

class _DestapaAppState extends State<DestapaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// La música se pausa con la app en segundo plano o la pestaña oculta.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        GameAudio.shared.back();
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        GameAudio.shared.leave();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Destapa',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: const Color(0xFF155E57),
        fontFamily: GameFonts.bodyFamily,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF155E57),
        fontFamily: GameFonts.bodyFamily,
      ),
      // Cualquier toque puede arrancar la música (los navegadores no dejan
      // sonar nada antes del primer toque).
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => GameAudio.shared.userGesture(),
        child: child,
      ),
      home: const MainMenu(),
    );
  }
}
