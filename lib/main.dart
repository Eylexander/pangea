import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home.dart';
import 'stamps.dart';
import 'store.dart';
import 'world.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Future.wait([World.load(), Store.load()]);
  if (Store.instance.stampsSeen == null) takeNewStamps(); // first start with stamps: note what's already earned
  runApp(const PangeaApp());
}

/// Neutral surfaces with a hint of the sea; each game brings its own accent (`Mode.color`).
ThemeData _theme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF17536F), brightness: b).copyWith(
    surface: dark ? const Color(0xFF0A1119) : const Color(0xFFF1F5F8),
    surfaceContainerLowest: dark ? const Color(0xFF141D27) : Colors.white,
    surfaceContainerHighest: dark ? const Color(0xFF202C38) : const Color(0xFFE3EAF0),
    outlineVariant: dark ? const Color(0xFF25313D) : const Color(0xFFDAE2E9),
    onSurface: dark ? const Color(0xFFEDF3F8) : const Color(0xFF10202E),
    onSurfaceVariant: dark ? const Color(0xFF94A3B1) : const Color(0xFF546473),
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Jakarta',
    scaffoldBackgroundColor: scheme.surface,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: scheme.surface),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
  );
}

class PangeaApp extends StatelessWidget {
  const PangeaApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Store.instance,
    builder: (context, _) => MaterialApp(
      title: 'Pangea',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: switch (Store.instance.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      home: const Home(),
    ),
  );
}
