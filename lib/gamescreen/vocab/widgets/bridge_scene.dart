import 'dart:math';

import 'package:flutter/material.dart';

/// What the runner is doing right now.
enum RunnerMood { running, hop, stumble, fall, won }

/// A side-scrolling rope-bridge scene drawn entirely in code: sky, drifting
/// clouds, hills, a river with waves, posts, planks, a running character
/// facing the flag, splash and confetti. Everything is animated by one
/// ticker so it looks alive even between answers.
class BridgeScene extends StatefulWidget {
  /// Planks crossed so far.
  final int step;
  final int length;
  final RunnerMood mood;
  final Color accent;

  const BridgeScene({
    super.key,
    required this.step,
    required this.length,
    required this.mood,
    required this.accent,
  });

  @override
  State<BridgeScene> createState() => _BridgeSceneState();
}

class _BridgeSceneState extends State<BridgeScene>
    with TickerProviderStateMixin {
  /// Free-running clock for clouds, waves and the run cycle.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 20),
  )..repeat();

  /// Runner's position along the bridge, eased on every step.
  late final AnimationController _pos = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: widget.step / widget.length,
  );

  /// One-shot: hop / stumble / fall / win, from 0 to 1.
  late final AnimationController _act = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  RunnerMood _playing = RunnerMood.running;

  @override
  void didUpdateWidget(BridgeScene old) {
    super.didUpdateWidget(old);
    if (old.step != widget.step) {
      _pos.animateTo(widget.step / widget.length, curve: Curves.easeInOut);
    }
    if (old.mood != widget.mood && widget.mood != RunnerMood.running) {
      _playing = widget.mood;
      _act
        ..duration = Duration(
          milliseconds: switch (widget.mood) {
            RunnerMood.fall => 2400,
            RunnerMood.won => 2600,
            _ => 1100,
          },
        )
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _pos.dispose();
    _act.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_clock, _pos, _act]),
    builder: (_, __) => CustomPaint(
      painter: _ScenePainter(
        t: _clock.value,
        progress: _pos.value,
        step: widget.step,
        length: widget.length,
        act: _act.isAnimating || _act.isCompleted ? _act.value : 0,
        mood: _act.isAnimating || _act.isCompleted
            ? _playing
            : RunnerMood.running,
        accent: widget.accent,
      ),
      size: Size.infinite,
    ),
  );
}

class _ScenePainter extends CustomPainter {
  final double t; // 0..1 looping
  final double progress; // 0..1 along the bridge
  final int step;
  final int length;
  final double act; // 0..1 of the current one-shot
  final RunnerMood mood;
  final Color accent;

  _ScenePainter({
    required this.t,
    required this.progress,
    required this.step,
    required this.length,
    required this.act,
    required this.mood,
    required this.accent,
  });

  static const _sky1 = Color(0xFF8FD3FF);
  static const _sky2 = Color(0xFFE8F7FF);
  static const _hillFar = Color(0xFFB6E3A8);
  static const _hillNear = Color(0xFF7CC96B);
  static const _water1 = Color(0xFF4FB3F6);
  static const _water2 = Color(0xFF2E8FDB);
  static const _wood = Color(0xFFC98A4B);
  static const _woodDark = Color(0xFF8D5A2B);
  static const _rope = Color(0xFF9C6B3C);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final waterTop = h * 0.9; // a good drop below the bridge
    final deckY = h * 0.6; // where planks sit

    // Side-scrolling camera: planks have a fixed width and the camera keeps
    // the runner in the middle of the screen; the bridge scrolls past.
    final span = max(110.0, w / 9);
    final runnerWorld = span * (_runnerPlank + 0.5) + _winRun(span);
    final cam = runnerWorld - w / 2;
    final left = -cam, right = span * length - cam;

    _sky(c, w, h);
    _clouds(c, w, h, cam);
    _hills(c, w, waterTop, cam);
    _water(c, w, h, waterTop, cam);
    _banks(c, w, h, left, right, deckY, waterTop);
    _bridge(c, w, h, left, right, deckY, waterTop);
    _flag(c, right + span * 1.5 + 20, deckY);
    _runner(c, w, h, left, right, deckY, waterTop);
    // The near railing is drawn last, so the runner walks between the rails.
    _rail(c, left, right, deckY, front: true);
    if (mood == RunnerMood.won && act > _winRunEnd) {
      _confetti(c, w, h, (act - _winRunEnd) / (1 - _winRunEnd));
    }
  }

  void _sky(Canvas c, double w, double h) {
    c.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_sky1, _sky2],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    // Sun.
    c.drawCircle(
      Offset(w * 0.85, h * 0.14),
      34,
      Paint()..color = const Color(0xFFFFE27A),
    );
  }

  void _clouds(Canvas c, double w, double h, double cam) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.9);
    void cloud(double x, double y, double r) {
      c.drawCircle(Offset(x, y), r, p);
      c.drawCircle(Offset(x + r * 0.9, y - r * 0.3), r * 0.8, p);
      c.drawCircle(Offset(x + r * 1.8, y), r * 0.9, p);
      c.drawRect(Rect.fromLTWH(x, y, r * 1.8, r), p);
    }

    // Three clouds at different speeds (parallax).
    for (var i = 0; i < 4; i++) {
      final speed = 0.3 + i * 0.2;
      // Slow drift plus parallax: far clouds move less than the bridge.
      final raw = (t * speed + i * 0.29) * (w + 220) - cam * (0.1 + i * 0.05);
      final x = raw % (w + 220) - 110;
      cloud(x, 16 + (i % 2) * 22.0, 13 + i * 3);
    }
  }

  void _hills(Canvas c, double w, double top, double cam) {
    Path hill(double offset, double amp, double period) {
      final p = Path()..moveTo(0, top);
      for (var x = 0.0; x <= w; x += 8) {
        p.lineTo(x, top - amp * (0.6 + 0.4 * sin((x + offset) / period)));
      }
      p
        ..lineTo(w, top)
        ..close();
      return p;
    }

    c.drawPath(hill(40 + cam * 0.15, 120, 160), Paint()..color = _hillFar);
    c.drawPath(hill(220 + cam * 0.35, 70, 110), Paint()..color = _hillNear);
  }

  void _water(Canvas c, double w, double h, double top, double cam) {
    c.drawRect(
      Rect.fromLTWH(0, top, w, h - top),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [_water1, _water2],
        ).createShader(Rect.fromLTWH(0, top, w, h - top)),
    );
    // Two layers of moving waves.
    for (var layer = 0; layer < 2; layer++) {
      final p = Path()..moveTo(0, top + 6 + layer * 18);
      final phase = t * 2 * pi * (layer == 0 ? 1 : -1.4);
      for (var x = 0.0; x <= w; x += 6) {
        final wx = x + cam * (layer == 0 ? 0.9 : 0.7);
        p.lineTo(x, top + 6 + layer * 18 + sin(wx / 28 + phase) * 4);
      }
      c.drawPath(
        p,
        Paint()
          ..color = Colors.white.withValues(alpha: layer == 0 ? 0.55 : 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  /// Grassy cliffs at both ends of the bridge.
  void _banks(
    Canvas c,
    double w,
    double h,
    double left,
    double right,
    double deckY,
    double waterTop,
  ) {
    const grass = Color(0xFF5DBB4C);
    const grassDark = Color(0xFF4AA23B);
    const dirt = Color(0xFFA0703F);
    void bank(double from, double to, {required bool leftSide}) {
      if (to < 0 || from > w) return; // off screen
      final body = RRect.fromRectAndCorners(
        Rect.fromLTRB(from, deckY + 2, to, waterTop + 30),
        topLeft: leftSide ? Radius.zero : const Radius.circular(18),
        topRight: leftSide ? const Radius.circular(18) : Radius.zero,
      );
      c.drawRRect(body, Paint()..color = dirt);
      // Stones in the dirt.
      final stone = Paint()..color = const Color(0x33000000);
      for (var x = from + 20; x < to - 10; x += 46) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(x, deckY + 40 + (x % 3) * 8),
            width: 16,
            height: 9,
          ),
          stone,
        );
      }
      // Grass cap with little tufts.
      final cap = RRect.fromRectAndCorners(
        Rect.fromLTRB(from, deckY - 4, to, deckY + 12),
        topLeft: leftSide ? Radius.zero : const Radius.circular(10),
        topRight: leftSide ? const Radius.circular(10) : Radius.zero,
      );
      c.drawRRect(cap, Paint()..color = grass);
      final tuft = Paint()
        ..color = grassDark
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (var x = from + 12; x < to - 8; x += 34) {
        c.drawLine(Offset(x, deckY - 3), Offset(x - 3, deckY - 11), tuft);
        c.drawLine(Offset(x + 5, deckY - 3), Offset(x + 7, deckY - 12), tuft);
      }
    }

    bank(-40, left - 2, leftSide: true);
    bank(right + 2, w + 40, leftSide: false);
  }

  void _bridge(
    Canvas c,
    double w,
    double h,
    double left,
    double right,
    double deckY,
    double waterTop,
  ) {
    // Posts.
    final post = Paint()..color = _woodDark;
    for (final x in [left - 10, right + 10]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 8, deckY - 120, 16, waterTop - deckY + 120),
          const Radius.circular(5),
        ),
        post,
      );
    }
    // Far railing, behind the runner.
    _rail(c, left, right, deckY, front: false);
    final rope = Paint()
      ..color = _rope
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    // Deck rope.
    c.drawLine(
      Offset(left - 10, deckY + 8),
      Offset(right + 10, deckY + 8),
      rope,
    );

    // Planks: crossed ones solid, ahead faded; the plank under the runner
    // dips a little (sag), a cracked plank hangs broken.
    final span = (right - left) / length;
    final standing = _plankAt(progress);
    for (var i = 0; i < length; i++) {
      final x = left + span * i + 4;
      final crossed = i <= standing && mood != RunnerMood.fall || i < standing;
      final under = standing == i;
      var y = deckY + (under ? 4 : 0);
      if (mood == RunnerMood.fall && under) y += act * 40; // plank gives way
      final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, span - 8, 14),
        const Radius.circular(4),
      );
      c.drawRRect(
        rr,
        Paint()..color = crossed ? _wood : _wood.withValues(alpha: 0.45),
      );
      c.drawRRect(
        rr,
        Paint()
          ..color = _woodDark.withValues(alpha: crossed ? 0.9 : 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  /// Which plank the runner stands on, from 0 (first) to length-1 (last).
  int _plankAt(double p) => (p * length).round().clamp(0, length - 1);

  /// The runner's position in planks: after crossing `step` planks it
  /// stands on the centre of plank `step` (the last one once all are
  /// crossed), gliding smoothly in between while it runs.
  double get _runnerPlank => min(progress * length, length - 1.0);

  /// Share of the win animation spent running off the bridge onto the grass;
  /// the rest is celebrating there.
  static const _winRunEnd = 0.4;

  /// How far past the last plank the runner has run (onto the far bank).
  double _winRun(double span) => mood == RunnerMood.won
      ? span * 1.4 * Curves.easeInOut.transform((act / _winRunEnd).clamp(0, 1))
      : 0;

  /// One railing: a rope with a gentle sag and ties down to the deck. The far
  /// rail is higher and thinner (perspective); the near rail is drawn in
  /// front of the runner.
  void _rail(
    Canvas c,
    double left,
    double right,
    double deckY, {
    required bool front,
  }) {
    final top = deckY - (front ? 62 : 104);
    final sag = front ? 12.0 : 10.0;
    final rope = Paint()
      ..color = front ? _rope : _rope.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = front ? 5 : 3.5;
    final path = Path()
      ..moveTo(left - 10, top)
      ..quadraticBezierTo((left + right) / 2, top + sag * 2, right + 10, top);
    c.drawPath(path, rope);
    // Ties from the rope down to each plank joint.
    final span = (right - left) / length;
    final tie = Paint()
      ..color = rope.color
      ..strokeWidth = front ? 2.5 : 2;
    for (var i = 1; i < length; i++) {
      final x = left + span * i;
      final k = (x - left) / (right - left);
      final ropeY = top + sag * 2 * 2 * k * (1 - k); // on the curve
      c.drawLine(Offset(x, ropeY), Offset(x, deckY + 2), tie);
    }
  }

  void _flag(Canvas c, double x, double deckY) {
    c.drawRect(
      Rect.fromLTWH(x - 3, deckY - 110, 6, 110),
      Paint()..color = _woodDark,
    );
    // Waving flag.
    final p = Path()..moveTo(x + 3, deckY - 110);
    for (var i = 0; i <= 10; i++) {
      final fx = x + 3 + i * 6.0;
      p.lineTo(fx, deckY - 110 + sin(t * 2 * pi * 3 + i * 0.6) * 4);
    }
    for (var i = 10; i >= 0; i--) {
      final fx = x + 3 + i * 6.0;
      p.lineTo(fx, deckY - 70 + sin(t * 2 * pi * 3 + i * 0.6) * 4);
    }
    p.close();
    c.drawPath(p, Paint()..color = accent);
    // Checker squares.
    final sq = Paint()..color = Colors.white;
    for (var r = 0; r < 2; r++) {
      for (var col = 0; col < 5; col++) {
        if ((r + col).isEven) {
          c.drawRect(
            Rect.fromLTWH(x + 3 + col * 12.0, deckY - 110 + r * 20.0, 12, 20),
            sq,
          );
        }
      }
    }
  }

  void _runner(
    Canvas c,
    double w,
    double h,
    double left,
    double right,
    double deckY,
    double waterTop,
  ) {
    // On a plank centre (or running onto the far bank after winning). The
    // camera keeps this in the middle of the screen.
    final span = (right - left) / length;
    final x = left + span * (_runnerPlank + 0.5) + _winRun(span);
    var y = deckY + 1; // feet on the plank
    var angle = 0.0;
    var runPhase = t * 2 * pi * 6; // legs cycle
    var pose = mood;

    switch (mood) {
      case RunnerMood.running:
        // Idle bob while waiting.
        y += sin(t * 2 * pi * 2) * 2;
        runPhase = sin(t * 2 * pi) * 0.5; // small sway, not full run
      case RunnerMood.hop:
        // Runs to the next plank: fast leg cycle, light bob, no jump cut.
        runPhase = act * 2 * pi * 3;
        y -= sin(act * pi * 6).abs() * 6;
      case RunnerMood.stumble:
        // Wobble side to side, then recover.
        angle = sin(act * pi * 4) * 0.35 * (1 - act);
        runPhase = 0;
      case RunnerMood.won:
        if (act < _winRunEnd) {
          // Run off the bridge onto the grass.
          pose = RunnerMood.hop;
          runPhase = act * 2 * pi * 7;
          y -= sin(act * pi * 14).abs() * 5;
        } else {
          // Jump for joy by the flag, arms up.
          final v = (act - _winRunEnd) / (1 - _winRunEnd);
          y -= sin(v * pi * 3).abs() * 60;
          runPhase = 0;
        }
      case RunnerMood.fall:
        return _fallIn(c, x, deckY, waterTop);
    }

    // Soft shadow on the plank or the grass.
    final lift = (deckY + 1 - y).clamp(0, 80) / 80;
    c.drawOval(
      Rect.fromCenter(
        center: Offset(x, deckY + 2),
        width: 46 * (1 - lift * 0.5),
        height: 8 * (1 - lift * 0.5),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.18 * (1 - lift)),
    );

    c.save();
    c.translate(x, y);
    c.rotate(angle);
    c.scale(_kidScale);
    _drawKid(c, runPhase, pose: pose);
    c.restore();
  }

  static const _kidScale = 1.3;

  /// Losing, the friendly way: the plank gives way, a "whoa!" drop, a big
  /// splash, then the kid pops up in a swim ring, bobbing and waving.
  void _fallIn(Canvas c, double x, double deckY, double waterTop) {
    const dropStart = 0.12, dropEnd = 0.38;
    // Water reaches the kid's waist (36 units above the feet).
    final floatY = waterTop + 36 * _kidScale;

    if (act < dropEnd) {
      // Wobble on the cracking plank, then drop with arms up.
      final d = ((act - dropStart) / (dropEnd - dropStart)).clamp(0.0, 1.0);
      final y = deckY + 1 + Curves.easeIn.transform(d) * (floatY - deckY);
      c.save();
      c.clipRect(Rect.fromLTRB(x - 200, -10000, x + 200, waterTop + 9));
      c.translate(x, y);
      c.rotate(act < dropStart ? sin(act * 80) * 0.12 : 0.1);
      c.scale(_kidScale);
      _drawKid(c, 0, pose: RunnerMood.stumble);
      c.restore();
      return;
    }

    // In the water: dip a little, pop back up, then bob gently.
    final u = (act - dropEnd) / (1 - dropEnd);
    final dip = 26 * exp(-5 * u) * cos(u * pi * 3);
    final y = floatY + dip + sin(t * 2 * pi * 3) * 2.5;

    if (u < 0.45) _splash(c, x, waterTop, u / 0.45);

    // Ripples spreading around the kid.
    for (var i = 0; i < 2; i++) {
      final k = (t * 2 + i * 0.5) % 1.0;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(x, waterTop + 6),
          width: 70 + k * 90,
          height: 12 + k * 8,
        ),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.5 * (1 - k))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // Back half of the swim ring, behind the kid.
    final ring = Rect.fromCenter(
      center: Offset(x, y - 36 * _kidScale + 4),
      width: 78,
      height: 24,
    );
    _ringHalf(c, ring, back: true);

    // Only the part above the water line is drawn: the river (already
    // painted) shows where the legs are.
    c.save();
    c.clipRect(Rect.fromLTRB(x - 200, -10000, x + 200, waterTop + 9));
    c.translate(x, y);
    c.scale(_kidScale);
    _drawKid(c, 0, pose: RunnerMood.fall);
    c.restore();
    // Front half of the ring, over the kid.
    _ringHalf(c, ring, back: false);
  }

  /// Half of a red-and-white swim ring (the back half sits behind the kid).
  void _ringHalf(Canvas c, Rect r, {required bool back}) {
    final base = back ? pi : 0.0;
    for (var i = 0; i < 4; i++) {
      c.drawArc(
        r,
        base + i * pi / 4,
        pi / 4,
        false,
        Paint()
          ..color = i.isEven ? const Color(0xFFFF5252) : Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12,
      );
    }
  }

  /// A cheerful kid, feet at (0,0), facing right (towards the flag).
  /// [phase] drives a run cycle with bending knees and elbows; [pose]
  /// changes the arms (flailing when stumbling, raised when winning).
  void _drawKid(
    Canvas c,
    double phase, {
    RunnerMood pose = RunnerMood.running,
  }) {
    const skin = Color(0xFFFFD2A8);
    const skinBack = Color(0xFFF0B98C);
    const hair = Color(0xFF3E2723);
    const shirt = Color(0xFF29B6F6);
    const shirtStripe = Color(0xFFFFFFFF);
    const shorts = Color(0xFF5C6BC0);
    const pack = Color(0xFFFFB300);
    const shoe = Color(0xFFFFFFFF);
    const sole = Color(0xFFE53935);
    const ink = Color(0xFF2E2A47);

    final running = pose == RunnerMood.hop;
    // Leg angles from vertical (radians): front and back legs in opposition.
    final swing = running ? 0.75 : 0.06;
    final legA = sin(phase) * swing;
    final legB = -sin(phase) * swing;
    // Knees bend most when the leg swings forward-up.
    double knee(double a) => running ? 0.25 + max(0, -a) * 1.1 : 0.04;
    // Body bob at twice the step rate.
    final bob = running ? -cos(phase * 2).abs() * 3 : 0.0;

    Paint limb(Color col, double width) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width;

    // Two-segment limb from [root]: returns the end point.
    Offset seg(
      Canvas c,
      Offset root,
      double a1,
      double a2,
      double l1,
      double l2,
      Paint p,
    ) {
      final mid = root + Offset(sin(a1) * l1, cos(a1) * l1);
      final end = mid + Offset(sin(a2) * l2, cos(a2) * l2);
      c.drawPath(
        Path()
          ..moveTo(root.dx, root.dy)
          ..lineTo(mid.dx, mid.dy)
          ..lineTo(end.dx, end.dy),
        p,
      );
      return end;
    }

    void sneaker(Offset at, {bool back = false}) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(at.dx - 5, at.dy - 5, 17, 9),
        const Radius.circular(4.5),
      );
      c.drawRRect(r, Paint()..color = back ? const Color(0xFFE0E0E0) : shoe);
      c.drawRect(
        Rect.fromLTWH(at.dx - 5, at.dy + 2, 17, 2.5),
        Paint()..color = sole,
      );
    }

    final hip = Offset(0, -34 + bob);
    final shoulder = Offset(1, -58 + bob);

    // Back leg (darker), back arm, backpack: drawn first.
    final backFoot = seg(
      c,
      hip,
      legB,
      legB - knee(legB),
      16,
      17,
      limb(skinBack, 7.5),
    );
    sneaker(backFoot, back: true);

    // Arms: swinging while running (drawn in depth order here), or posed
    // (cheering / flailing), which are drawn last so nothing hides them.
    final posed =
        pose == RunnerMood.won ||
        pose == RunnerMood.stumble ||
        pose == RunnerMood.fall;
    void arm(Offset root, double upper, double fore, Color col) =>
        seg(c, root, upper, fore, 13, 13, limb(col, 6.5));
    if (!posed) {
      final a = -legB * 0.9; // arms swing against the legs
      arm(shoulder, a, a + (running ? 1.4 : 0.3), skinBack);
    }

    // Backpack.
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-21, -60 + bob, 13, 22),
        const Radius.circular(5),
      ),
      Paint()..color = pack,
    );

    // Torso (T-shirt with a stripe) and shorts.
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-11, -62 + bob, 23, 30),
        const Radius.circular(8),
      ),
      Paint()..color = shirt,
    );
    c.drawRect(
      Rect.fromLTWH(-11, -50 + bob, 23, 4),
      Paint()..color = shirtStripe,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-10, -37 + bob, 21, 10),
        const Radius.circular(4),
      ),
      Paint()..color = shorts,
    );
    // Backpack strap over the shoulder.
    c.drawLine(
      Offset(-6, -60 + bob),
      Offset(2, -40 + bob),
      limb(const Color(0xFFE69500), 3),
    );

    // Front leg.
    final frontFoot = seg(
      c,
      hip + const Offset(2, 0),
      legA,
      legA - knee(legA),
      16,
      17,
      limb(skin, 7.5),
    );
    // Shorts cover the top of the front leg.
    c.drawCircle(hip + const Offset(2, 1), 5, Paint()..color = shorts);
    sneaker(frontFoot);

    // Front arm.
    if (!posed) {
      final a = -legA * 0.9;
      arm(shoulder + const Offset(3, 1), a, a + (running ? 1.4 : 0.3), skin);
    }

    // Head.
    final head = Offset(3, -80 + bob);
    c.drawCircle(head, 18, Paint()..color = skin);
    // Hair: a cap over the top and back, with a fringe at the front.
    final hairPath = Path()
      ..moveTo(head.dx - 18, head.dy + 4)
      ..quadraticBezierTo(head.dx - 22, head.dy - 20, head.dx, head.dy - 20)
      ..quadraticBezierTo(head.dx + 20, head.dy - 20, head.dx + 18, head.dy - 6)
      ..quadraticBezierTo(head.dx + 10, head.dy - 12, head.dx + 4, head.dy - 8)
      ..quadraticBezierTo(head.dx - 4, head.dy - 6, head.dx - 8, head.dy)
      ..quadraticBezierTo(head.dx - 12, head.dy + 6, head.dx - 18, head.dy + 4)
      ..close();
    c.drawPath(hairPath, Paint()..color = hair);
    // Ear.
    c.drawCircle(head + const Offset(-5, 2), 4, Paint()..color = skinBack);
    // Eye with a highlight, cheek, smile (all on the right: facing the flag).
    final eye = head + const Offset(9, -1);
    c.drawOval(
      Rect.fromCenter(center: eye, width: 5.5, height: 7),
      Paint()..color = ink,
    );
    c.drawCircle(
      eye + const Offset(1, -1.5),
      1.3,
      Paint()..color = Colors.white,
    );
    c.drawCircle(
      head + const Offset(10, 7),
      3.5,
      Paint()..color = const Color(0x66FF7A85),
    );
    final mouth = pose == RunnerMood.stumble
        ? (Path()..addOval(
            Rect.fromCenter(
              center: head + const Offset(13, 9),
              width: 4,
              height: 5,
            ),
          ))
        : (Path()..addArc(
            Rect.fromCircle(center: head + const Offset(12, 6), radius: 4.5),
            0.3,
            pi * 0.75,
          ));
    c.drawPath(
      mouth,
      Paint()
        ..color = ink
        ..style = pose == RunnerMood.stumble
            ? PaintingStyle.fill
            : PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    if (pose == RunnerMood.won) {
      // Both arms up in a V.
      arm(shoulder, -2.0, -2.6, skinBack);
      arm(shoulder + const Offset(3, 1), 2.0, 2.6, skin);
    } else if (pose == RunnerMood.stumble) {
      // Arms flung out for balance.
      arm(shoulder, -1.7, -2.5, skinBack);
      arm(shoulder + const Offset(3, 1), 1.7, 2.4, skin);
    } else if (pose == RunnerMood.fall) {
      // Floating: one arm resting on the ring, the other waving hello.
      arm(shoulder, -1.2, -1.7, skinBack);
      arm(
        shoulder + const Offset(3, 1),
        1.5,
        2.7 + sin(t * 2 * pi * 4) * 0.4,
        skin,
      );
    }
  }

  void _splash(Canvas c, double x, double top, double k) {
    final p = Paint()..color = Colors.white.withValues(alpha: (1 - k) * 0.95);
    for (var i = 0; i < 13; i++) {
      final a = -pi / 2 + (i - 6) * 0.22;
      final d = 30 + k * 120;
      c.drawCircle(
        Offset(x + cos(a) * d, top + sin(a) * d * 0.9 + k * 40),
        10 - k * 5,
        p,
      );
    }
    // Ring spreading on the water.
    c.drawOval(
      Rect.fromCenter(
        center: Offset(x, top + 6),
        width: 50 + k * 140,
        height: 14 + k * 6,
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: (1 - k) * 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  void _confetti(Canvas c, double w, double h, double k) {
    final rng = Random(7);
    const colors = [
      Color(0xFFFF5C7A),
      Color(0xFFFFC53D),
      Color(0xFF3CC46B),
      Color(0xFF3FA7F5),
      Color(0xFFA06CF2),
    ];
    for (var i = 0; i < 70; i++) {
      final x = rng.nextDouble() * w;
      final speed = 0.6 + rng.nextDouble();
      final y = ((k * speed + rng.nextDouble()) % 1) * h;
      final spin = rng.nextDouble() * pi;
      c.save();
      c.translate(x, y);
      c.rotate(spin + k * 6);
      c.drawRect(
        const Rect.fromLTWH(-5, -3, 10, 6),
        Paint()..color = colors[i % colors.length],
      );
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_ScenePainter o) => true;
}
