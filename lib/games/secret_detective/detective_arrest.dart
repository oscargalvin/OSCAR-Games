import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/sound_service.dart';
import '../boost_ball/boost_ball_3d.dart' show V3;
import '../outplay/outplay_3d.dart' show Scene3D;
import 'detective_3d.dart';
import 'detective_ui.dart';

/// The end of the case, like a little film. If you were right, a police
/// officer runs in, jumps on the thief and arrests them. If you blamed
/// somebody innocent, the real thief runs off with the treasure.
class DetectiveArrest extends StatefulWidget {
  final Look me, blamed, thief;
  final Color? blamedScarf, thiefScarf;
  final String blamedName, place;
  final RoomLook room;
  final bool right;
  final VoidCallback onDone;
  const DetectiveArrest({
    super.key,
    required this.me,
    required this.blamed,
    required this.thief,
    this.blamedScarf,
    this.thiefScarf,
    required this.blamedName,
    required this.place,
    required this.room,
    required this.right,
    required this.onDone,
  });

  static const double length = 7;

  @override
  State<DetectiveArrest> createState() => _DetectiveArrestState();
}

class _DetectiveArrestState extends State<DetectiveArrest>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  Duration _last = Duration.zero;
  bool _done = false;
  int _part = -1;

  /// When each bit starts, what it says and what it sounds like.
  late final List<(double, String, GameSound)> _parts = widget.right
      ? [
          (0, '"It was YOU, ${widget.blamedName}!"', GameSound.levelComplete),
          (1.3, 'The thief makes a run for it!', GameSound.shoot),
          (2.3, 'STOP! POLICE!', GameSound.bowTwang),
          (3.0, 'BONK! Got them!', GameSound.hit),
          (4.7, '"You are under ARREST!"', GameSound.win),
        ]
      : [
          (0, '"It was YOU, ${widget.blamedName}!"', GameSound.levelComplete),
          (1.4, '"Me? I didn\'t do it!"', GameSound.noMatch),
          (2.6, '"Hee hee hee! Bye bye, detective!"', GameSound.shoot),
          (4.9, 'Oh no! The real thief got away!', GameSound.levelFail),
        ];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_done) return;
    _time.value += dt;
    final next = _part + 1;
    if (next < _parts.length && _time.value >= _parts[next].$1) {
      SoundService.instance.play(_parts[next].$3);
      setState(() => _part = next);
    }
    if (_time.value >= DetectiveArrest.length) _finish();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: CustomPaint(painter: _ArrestPainter(widget, _time)),
      ),
      SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: CaseButton(
                  'Skip',
                  key: const Key('skip'),
                  size: 13,
                  color: kPaperDark,
                  onTap: _finish,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
              child: PaperCard(
                child: Text(
                  _parts[max(0, _part)].$2,
                  key: const Key('arrest_line'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ArrestPainter extends CustomPainter {
  final DetectiveArrest a;
  final ValueNotifier<double> time;
  _ArrestPainter(this.a, this.time) : super(repaint: time);

  static const V3 _side = V3(0, 1, 0);

  /// 0 before [from], 1 after [to].
  double _k(double from, double to) =>
      ((time.value - from) / (to - from)).clamp(0.0, 1.0);
  double _mix(double x, double y, double k) => x + (y - x) * k;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = a.room.outside
            ? a.room.wall
            : Color.lerp(a.room.wall, kNight, 0.75)!,
    );
    final wide = size.width > size.height;
    // The camera slides along with the action.
    final camX = a.right
        ? _mix(-0.5, 1.7, Curves.easeInOut.transform(_k(1.4, 3.0)))
        : 0.0;
    final shake = a.right && t > 3.0 ? sin(t * 70) * 0.06 * (1 - _k(3.0, 3.5)) : 0.0;
    final s = Scene3D(
      V3(camX, -4.8, 2.3 + shake),
      const V3(0, 1, -0.17),
      6.4 * min(size.width / (a.right ? 3.4 : 4.6), size.height / (wide ? 3.5 : 5.5)),
      Offset(size.width / 2, size.height * (wide ? 0.42 : 0.44)),
      fogFar: 1e9,
      fogMax: 0,
    )..decalsInOrder = true;
    addRoom(s, a.room, 0);
    for (var i = 0; i < 3; i++) {
      addProp(s, a.room.props[i], kPropSpots[i].dx, kPropSpots[i].dy, t);
    }
    Offset? treasure;
    if (a.right) {
      treasure = _arrest(s, t);
    } else {
      treasure = _getaway(s, t);
    }
    s.draw(canvas);
    if (treasure != null) {
      final h = size.shortestSide * 0.24;
      canvas.save();
      canvas.translate(treasure.dx - h * 0.6, treasure.dy - h * 0.6);
      TreasurePainter(a.place, t * 2).paint(canvas, Size(h * 1.2, h));
      canvas.restore();
    }
    if (a.right) {
      _bonk(canvas, s, size, t);
      // Blue lights.
      if (t > 2.2) {
        final blue = sin(t * 9) > 0;
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..color = (blue ? const Color(0xFF1E88E5) : const Color(0xFFE53935))
                .withValues(alpha: 0.13),
        );
      }
    }
  }

  Offset? _arrest(Scene3D s, double t) {
    // You point, then jump for joy.
    final joy = t > 4.7 ? sin((t - 4.7) * 8).abs() * 0.35 : 0.0;
    addDetectivePerson(
      s,
      a.me,
      _mix(-1.5, 0.2, Curves.easeInOut.transform(_k(3.5, 4.6))),
      1.2,
      t > 4.7 ? -pi / 2 : 0,
      z: joy,
      walk: t > 3.5 && t < 4.6 ? t * 12 : 0,
      time: t,
      talking: t < 1.2,
    );

    // The thief runs, gets flattened, then has to stand up in handcuffs.
    final run = _k(1.3, 2.9);
    final x = _mix(0.1, 1.5, run);
    final fall = Curves.easeIn.transform(_k(2.85, 3.1));
    final up = Curves.easeInOut.transform(_k(4.2, 4.8));
    final down = fall * (1 - up);
    s.tip = (V3(x, 2, 0.25 * down), _side, down * pi / 2);
    addDetectivePerson(
      s,
      a.blamed,
      x,
      2,
      t < 1.3 ? pi * 1.2 : _mix(0, -pi / 2, up),
      z: 0.25 * down,
      walk: run > 0 && run < 1 ? t * 16 : 0,
      time: t,
      eyes: t < 1.3 || t > 4.6 ? sin(t * 8).sign : 0,
      talking: t > 4.8,
      scarf: a.blamedScarf,
    );
    s.tip = null;
    if (t > 4.6) {
      // Handcuffs.
      final m = a.blamed.size;
      s.group(() {
        for (final d in [-0.28, 0.0, 0.28]) {
          s.box(
            V3(x + d * m, 1.78, 0.74 * m),
            const V3(1, 0, 0),
            _side,
            const V3(0, 0, 1),
            d == 0 ? 0.24 * m : 0.075,
            0.03,
            d == 0 ? 0.018 : 0.06,
            const Color(0xFFCFD8DC),
          );
        }
      }, depth: s.depthOf(V3(x, 1.5, 0.8)));
    }

    // The officer sprints in, leaps and lands on top of them.
    if (t > 1.7) {
      final sprint = _k(1.7, 2.45);
      final leap = _k(2.45, 3.0);
      final off = Curves.easeInOut.transform(_k(4.0, 4.6));
      var cx = _mix(-4.6, 0.0, sprint);
      cx = _mix(cx, 1.55, leap);
      cx = _mix(cx, 2.55, off);
      final lying = Curves.easeOut.transform(leap) * (1 - off);
      final bounce = t > 3.0 && t < 3.9 ? sin((t - 3.0) * 14).abs() * 0.12 * (1 - _k(3.0, 3.9)) : 0.0;
      final z = sin(leap * pi) * 1.0 + 0.72 * lying + bounce;
      s.tip = (V3(cx, 1.95, z), _side, lying * pi * 0.46);
      addDetectivePerson(
        s,
        kPoliceLook,
        cx,
        1.95,
        _mix(0, -pi / 2 - 0.4, off),
        z: z,
        walk: sprint < 1 || (leap > 0 && leap < 1) ? t * 18 : 0,
        time: t,
        talking: (t > 2.2 && t < 3) || t > 4.7,
      );
      s.tip = null;
    }
    return t > 4.9 ? s.project(V3(0.2, 1.2, 2.5 + joy)) : null;
  }

  Offset? _getaway(Scene3D s, double t) {
    addDetectivePerson(
      s,
      a.me,
      -1.2,
      2.0,
      t > 2.6 ? -pi / 2 + sin(t * 5) * 0.6 : 0,
      time: t,
      talking: t < 1.2,
    );
    addDetectivePerson(
      s,
      a.blamed,
      0.7,
      2.1,
      t < 2.6 ? pi + 0.5 + (t > 1.4 ? sin(t * 9) * 0.25 : 0) : -pi / 2,
      time: t,
      talking: t > 1.4 && t < 2.6,
      scarf: a.blamedScarf,
    );
    // The real thief tiptoes past with the treasure.
    Offset? treasure;
    final sneak = _k(2.6, 5.4);
    if (sneak > 0 && sneak < 1) {
      final x = _mix(-4.2, 4.6, sneak);
      final hop = sin(t * 11).abs() * 0.14;
      addDetectivePerson(
        s,
        a.thief,
        x,
        0.7,
        -0.45,
        z: hop,
        walk: t * 14,
        time: t,
        talking: true,
        scarf: a.thiefScarf,
      );
      treasure = s.project(V3(x, 0.6, 2.35 * a.thief.size + hop));
    }
    // And the police officer runs after them, and trips over.
    if (t > 3.6) {
      final run = _k(3.6, 5.1);
      final x = _mix(-4.6, 0.0, run);
      final trip = Curves.easeIn.transform(_k(5.1, 5.45));
      s.tip = (V3(x, 0.9, 0.25 * trip), _side, trip * pi / 2);
      addDetectivePerson(
        s,
        kPoliceLook,
        x,
        0.9,
        0,
        z: 0.25 * trip,
        walk: run < 1 ? t * 16 : 0,
        time: t,
        talking: run < 1,
      );
      s.tip = null;
    }
    return treasure;
  }

  /// A comic-book splat when the officer lands.
  void _bonk(Canvas c, Scene3D s, Size size, double t) {
    final k = _k(3.0, 3.6);
    if (k <= 0 || k >= 1) return;
    final at = s.project(const V3(1.9, 1.6, 2.35));
    if (at == null) return;
    final r = size.shortestSide * 0.2 * Curves.elasticOut.transform(min(1, k * 1.8));
    final star = Path();
    for (var i = 0; i < 24; i++) {
      final q = at + Offset.fromDirection(i * pi / 12, r * (i.isEven ? 1 : 0.68));
      i == 0 ? star.moveTo(q.dx, q.dy) : star.lineTo(q.dx, q.dy);
    }
    star.close();
    c.drawPath(star, Paint()..color = kLamp);
    c.drawPath(
      star,
      Paint()
        ..color = kInkBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: 'BONK!',
        style: TextStyle(
          fontFamily: 'Inter',
          color: kStop,
          fontSize: max(1, r * 0.42),
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_ArrestPainter old) => true;
}
