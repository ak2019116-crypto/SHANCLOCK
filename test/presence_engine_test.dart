import 'package:flutter_test/flutter_test.dart';
import 'package:shanclock/sensors/presence_engine.dart';

void main() {
  final t = DateTime(2027);
  DateTime at(int s) => t.add(Duration(seconds: s));

  test('repeated movement activates, then times out', () {
    final e = PresenceEngine();
    for (var s = 0; s < 3; s++) {
      e.motion(3, at(s));
    }
    expect(e.state, Presence.active);
    e.tick(at(30));
    expect(e.state, Presence.timeout);
  });

  test('a covered phone stays idle', () {
    final e = PresenceEngine()..proximity(true);
    e.motion(3, at(0));
    expect(e.state, Presence.idle);
  });
}
