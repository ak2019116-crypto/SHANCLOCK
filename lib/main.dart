import 'package:flutter/material.dart';
import 'screens/clock_screen.dart';

void main() => runApp(MaterialApp(
      title: 'SHANCLOCK',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorSchemeSeed: const Color(0xFF7FA7D9),
      ),
      home: const ClockScreen(),
    ));
