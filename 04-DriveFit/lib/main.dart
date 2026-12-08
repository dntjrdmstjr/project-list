import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

void main() => runApp(const DriveFitApp());

class DriveFitApp extends StatelessWidget {
  const DriveFitApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Drive Fit',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeScreen(),
      );
}
