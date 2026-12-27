enum Presence { idle, movement, suspected, ready, active, timeout }

/// Pure state machine. Proximity only means "covered", never "a face".
class PresenceEngine {
  PresenceEngine({
    this.threshold = 1.2,
    this.window = const Duration(seconds: 3),
    this.displayTimeout = const Duration(seconds: 15),
  });
  final double threshold; // m/s² away from gravity
  final Duration window, displayTimeout;
  Presence state = Presence.idle;
  DateTime? _last;
  bool _covered = false;

  void proximity(bool near) {
    _covered = near;
    if (near) state = Presence.idle;
  }

  void motion(double delta, DateTime now) {
    if (_covered || delta < threshold) return;
    final recent = _last != null && now.difference(_last!) <= window;
    // Ignore samples from the same jolt.
    if (recent && now.difference(_last!).inMilliseconds < 250) return;
    _last = now;
    if (state == Presence.active) return;
    state = switch (state) {
      Presence.movement when recent => Presence.suspected,
      Presence.suspected when recent => Presence.ready,
      _ => Presence.movement,
    };
    if (state == Presence.ready) state = Presence.active;
  }

  void tick(DateTime now) {
    if (state == Presence.timeout) state = Presence.idle;
    if (_last == null) return;
    final quiet = now.difference(_last!);
    if (state == Presence.active && quiet > displayTimeout) {
      state = Presence.timeout;
    } else if (state != Presence.active && quiet > window) {
      state = Presence.idle;
    }
  }
}
