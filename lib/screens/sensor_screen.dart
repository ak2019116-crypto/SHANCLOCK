import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../sensors/presence_engine.dart';
import 'clock_screen.dart' show device;

const names = ['proximity', 'light', 'accelerometer', 'gyroscope', 'magnetometer'];

class SensorScreen extends StatefulWidget {
  const SensorScreen({super.key});
  @override
  State<SensorScreen> createState() => _SensorState();
}

class _SensorState extends State<SensorScreen> {
  final engine = PresenceEngine();
  final subs = <StreamSubscription>[];
  final readings = <String, String>{};
  Map<String, bool> available = {};
  late final AppLifecycleListener life;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    life = AppLifecycleListener(onPause: stop, onResume: start);
    timer = Timer.periodic(const Duration(seconds: 1),
        (_) => setState(() => engine.tick(DateTime.now())));
    start();
  }

  Future<void> start() async {
    try {
      final found = await device.invokeMapMethod<String, bool>('sensors');
      if (!mounted) return;
      stop();
      setState(() => available = found ?? {});
      for (final n in names.where((n) => available[n] == true)) {
        subs.add(EventChannel('shanclock/$n').receiveBroadcastStream().listen((e) {
          final v = (e as Map)['values'] as List;
          final x = v.cast<double>();
          setState(() {
            readings[n] = x.map((d) => d.toStringAsFixed(1)).join(', ');
            if (n == 'proximity') engine.proximity(e['near'] == true);
            if (n == 'accelerometer') {
              final g = sqrt(x.fold(0.0, (s, d) => s + d * d));
              engine.motion((g - 9.81).abs(), DateTime.now());
            }
          });
        }, onError: (_) => setState(() => readings[n] = 'Read failed')));
      }
    } on MissingPluginException {
      // No native bridge on this platform: everything shows unavailable.
    }
  }

  void stop() {
    for (final s in subs) {
      s.cancel();
    }
    subs.clear();
  }

  @override
  void dispose() {
    stop();
    timer.cancel();
    life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sensors'), backgroundColor: Colors.black),
        body: ListView(children: [
          ListTile(title: const Text('Presence'), subtitle: Text(engine.state.name)),
          for (final n in names)
            ListTile(
              title: Text(n),
              subtitle: Text(available[n] == true
                  ? readings[n] ?? 'Waiting for a reading'
                  : 'Unavailable'),
            ),
        ]),
      );
}
