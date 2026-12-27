import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'sensor_screen.dart';

const device = MethodChannel('shanclock/device');
const screen = MethodChannel('shanclock/screen');
const themes = [
  [Color(0xFF06B6D4), Color(0xFF8B5CF6)],
  [Color(0xFFF43F5E), Color(0xFFF59E0B)],
  [Color(0xFF22C55E), Color(0xFF14B8A6)],
  [Color(0xFFEC4899), Color(0xFF6366F1)],
  [Color(0xFFD4AF37), Color(0xFFFFF1B8)],
];

class ClockScreen extends StatefulWidget {
  const ClockScreen({super.key});
  @override
  State<ClockScreen> createState() => _ClockState();
}

class _ClockState extends State<ClockScreen> {
  late final Timer timer;
  DateTime now = DateTime.now();
  bool analog = false, h24 = false, seconds = true, black = false;
  int theme = 0, delay = 1;
  int? battery;
  StreamSubscription? face;
  Timer? away;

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
    } catch (_) {}
  }

  void dim(bool value) {
    if (black == value) return;
    setState(() => black = value);
    screen.invokeMethod('dim', value);
  }

  void stopFace() {
    away?.cancel();
    away = null;
    face?.cancel();
    face = null;
    setState(() => black = false);
  }

  void startFace() {
    face = const EventChannel('shanclock/face').receiveBroadcastStream().listen(
      (seen) {
        if (seen == true) {
          away?.cancel();
          away = null;
          dim(false);
        } else {
          away ??= Timer(Duration(seconds: delay), () => dim(true));
        }
      },
      onError: (e) {
        stopFace();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Camera permission allow karein, phir dobara dabayein')));
      },
    );
    setState(() {});
  }

  void settings() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => StatefulBuilder(builder: (context, refresh) {
          void set(VoidCallback change) {
            setState(change);
            refresh(() {});
          }

          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 16),
              Wrap(spacing: 14, children: [
                for (var i = 0; i < themes.length; i++)
                  GestureDetector(
                    onTap: () => set(() => theme = i),
                    child: CircleAvatar(
                      backgroundColor: themes[i][0],
                      child: theme == i ? const Icon(Icons.check) : null,
                    ),
                  ),
              ]),
              SwitchListTile(title: const Text('Analog'), value: analog,
                  onChanged: (v) => set(() => analog = v)),
              SwitchListTile(title: const Text('24 ghante'), value: h24,
                  onChanged: (v) => set(() => h24 = v)),
              SwitchListTile(title: const Text('Seconds'), value: seconds,
                  onChanged: (v) => set(() => seconds = v)),
              ListTile(
                title: const Text('Face hatne par black'),
                trailing: DropdownButton<int>(
                  value: delay,
                  items: [1, 3, 5, 10]
                      .map((s) => DropdownMenuItem(value: s, child: Text('$s sec')))
                      .toList(),
                  onChanged: (v) => set(() => delay = v!),
                ),
              ),
            ]),
          );
        }),
      );

  @override
  void dispose() {
    timer.cancel();
    away?.cancel();
    face?.cancel();
    super.dispose();
  }

  String two(int n) => '$n'.padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final colors = themes[theme];
    final h = h24 ? two(now.hour) : two((now.hour + 11) % 12 + 1);
    final time = '$h:${two(now.minute)}${seconds ? ':${two(now.second)}' : ''}';
    if (black) {
      return GestureDetector(
          onTap: stopFace, child: const ColoredBox(color: Colors.black));
    }
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.topRight,
            child: IconButton(onPressed: settings, icon: const Icon(Icons.settings)),
          ),
          Expanded(
            child: Center(
              child: analog
                  ? CustomPaint(
                      size: const Size.square(280),
                      painter: Dial(now, seconds, colors[0]))
                  : Container(
                      margin: const EdgeInsets.all(20),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: colors),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: colors[1], blurRadius: 32)],
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(21),
                        ),
                        child: FittedBox(
                          child: Text(
                            '$time${h24 ? '' : now.hour < 12 ? ' AM' : ' PM'}',
                            style: TextStyle(
                                fontSize: 56,
                                fontWeight: FontWeight.bold,
                                shadows: [Shadow(color: colors[0], blurRadius: 16)]),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          Text(MaterialLocalizations.of(context).formatFullDate(now),
              style: TextStyle(color: colors[0], fontSize: 18)),
          Text(battery == null ? 'Battery unavailable' : 'Battery $battery%'),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: colors[0]),
            onPressed: face == null ? startFace : stopFace,
            icon: const Icon(Icons.face),
            label: Text(face == null ? 'Face Mode on' : 'Face Mode off'),
          ),
          TextButton(
            onPressed: () {
              stopFace();
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SensorScreen()));
            },
            child: const Text('Test sensors'),
          ),
        ]),
      ),
    );
  }
}

class Dial extends CustomPainter {
  Dial(this.t, this.seconds, this.color);
  final DateTime t;
  final bool seconds;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    Offset at(double turn, double len) =>
        c + Offset(sin(turn * 2 * pi), -cos(turn * 2 * pi)) * (r * len);
    final p = Paint()..strokeCap = StrokeCap.round..color = color;
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(at(i / 12, .9), at(i / 12, 1), p..strokeWidth = 3);
    }
    p.color = Colors.white;
    canvas.drawLine(c, at((t.hour % 12 + t.minute / 60) / 12, .5), p..strokeWidth = 6);
    canvas.drawLine(c, at(t.minute / 60, .75), p..strokeWidth = 4);
    if (seconds) {
      canvas.drawLine(c, at(t.second / 60, .85), p..strokeWidth = 2..color = color);
    }
  }

  @override
  bool shouldRepaint(Dial old) => true;
}
