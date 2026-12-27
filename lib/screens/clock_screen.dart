import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'sensor_screen.dart';

const device = MethodChannel('shanclock/device');

class ClockScreen extends StatefulWidget {
  const ClockScreen({super.key});
  @override
  State<ClockScreen> createState() => _ClockState();
}

class _ClockState extends State<ClockScreen> {
  late final Timer timer;
  DateTime now = DateTime.now();
  bool analog = false, h24 = false, seconds = true;
  int? battery;

  @override
  void initState() {
    super.initState();
    readBattery();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => now = DateTime.now());
      if (now.second == 0) readBattery();
    });
  }

  Future<void> readBattery() async {
    try {
      final v = await device.invokeMethod<int>('battery');
      if (mounted) setState(() => battery = v);
    } on PlatformException {
      battery = null;
    } on MissingPluginException {
      battery = null;
    }
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  String two(int n) => '$n'.padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final h = h24 ? two(now.hour) : '${(now.hour + 11) % 12 + 1}';
    final time = '$h:${two(now.minute)}${seconds ? ':${two(now.second)}' : ''}';
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Center(
              child: analog
                  ? CustomPaint(
                      size: const Size.square(280),
                      painter: Dial(now, seconds))
                  : FittedBox(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('$time${h24 ? '' : now.hour < 12 ? ' AM' : ' PM'}',
                            style: const TextStyle(
                                fontSize: 72, fontWeight: FontWeight.w200)),
                      ),
                    ),
            ),
          ),
          Text(l.formatFullDate(now)),
          Text(battery == null ? 'Battery unavailable' : 'Battery $battery%'),
          Wrap(spacing: 8, children: [
            FilterChip(label: const Text('Analog'), selected: analog,
                onSelected: (v) => setState(() => analog = v)),
            FilterChip(label: const Text('24-hour'), selected: h24,
                onSelected: (v) => setState(() => h24 = v)),
            FilterChip(label: const Text('Seconds'), selected: seconds,
                onSelected: (v) => setState(() => seconds = v)),
          ]),
          TextButton(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SensorScreen())),
            child: const Text('Test sensors'),
          ),
        ]),
      ),
    );
  }
}

class Dial extends CustomPainter {
  Dial(this.t, this.seconds);
  final DateTime t;
  final bool seconds;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    Offset at(double turn, double len) =>
        c + Offset(sin(turn * 2 * pi), -cos(turn * 2 * pi)) * (r * len);
    final p = Paint()..strokeCap = StrokeCap.round..color = Colors.white70;
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(at(i / 12, .9), at(i / 12, 1), p..strokeWidth = 2);
    }
    canvas.drawLine(c, at((t.hour % 12 + t.minute / 60) / 12, .5), p..strokeWidth = 6);
    canvas.drawLine(c, at(t.minute / 60, .75), p..strokeWidth = 4);
    if (seconds) {
      canvas.drawLine(c, at(t.second / 60, .85),
          p..strokeWidth = 1.5..color = const Color(0xFF7FA7D9));
    }
  }

  @override
  bool shouldRepaint(Dial old) => old.t != t || old.seconds != seconds;
}
