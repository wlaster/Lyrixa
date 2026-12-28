import 'package:flutter/material.dart';

import 'models/poem_document.dart';
import 'ui/poetry_studio_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PoetryStudioApp());
}

class PoetryStudioApp extends StatefulWidget {
  const PoetryStudioApp({
    super.key,
    this.initialDocuments,
  });

  final List<PoemDocument>? initialDocuments;

  @override
  State<PoetryStudioApp> createState() => _PoetryStudioAppState();
}

class _PoetryStudioAppState extends State<PoetryStudioApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF5D4037); // Warm literary ink & parchment palette

    return MaterialApp(
      title: 'Lyrixa Studio',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD7CCC8),
          brightness: Brightness.dark,
        ),
      ),
      home: PoetryStudioScreen(
        isDarkMode: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
        initialDocuments: widget.initialDocuments,
      ),
    );
  }
}
