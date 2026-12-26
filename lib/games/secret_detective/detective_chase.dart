import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/sound_service.dart';
import 'detective_3d.dart';
import 'detective_ui.dart';

/// The thief makes a run for it! Tap them three times as they pop out from
/// behind the doors. If time runs out, the police catch them instead, so
/// you never lose a case you've solved.
class DetectiveChase extends StatefulWidget {
  final Look thief;
  final String name;
  final int seed;

  /// Called with true if you caught them yourself.
  final void Function(bool) onDone;
  const DetectiveChase({
    super.key,
    required this.thief,
    required this.name,
    required this.seed,
    required this.onDone,
  });

  static const int needed = 3;

  @override
  State<DetectiveChase> createState() => DetectiveChaseState();
}

class DetectiveChaseState extends State<DetectiveChase>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final Random _rnd = Random(widget.seed);
  Duration _last = Duration.zero;
  double time = 0;
  double _next = 1.2;

  /// Which door somebody is behind, or -1.
  int door = -1;
  bool police = false;
  double _up = 0;
  int caught = 0;
  String shout = 'Tap the thief 3 times!';
  bool _done = false;
  static const double _length = 16;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_done) return;
    setState(() {
      time += dt;
      _up = min(1, _up + dt * 7);
      if (time >= _next) {
        if (door >= 0) {
          door = -1;
          _next = time + 0.25;
        } else {
          door = _rnd.nextInt(6);
          police = caught > 0 && _rnd.nextInt(4) == 0;
          _up = 0;
          _next = time + 1.15;
        }
      }
      if (time > _length) _finish(false);
    });
  }

  void _finish(bool byYou) {
    _done = true;
    widget.onDone(byYou);
  }

  void _tap(int i) {
    if (_done || i != door) return;
    if (police) {
      SoundService.instance.play(GameSound.noMatch);
      setState(() {
        shout = 'Oi! I am a police officer!';
        door = -1;
        _next = time + 0.4;
      });
      return;
    }
    SoundService.instance.play(GameSound.hit);
    setState(() {
      caught++;
      shout = const ['', 'Nearly got them!', 'One more!', 'GOTCHA!'][min(3, caught)];
      door = -1;
      _next = time + 0.35;
    });
    if (caught >= DetectiveChase.needed) _finish(true);
  }

  @override
  Widget build(BuildContext context) => Container(
    color: kNight,
    padding: const EdgeInsets.all(12),
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth > box.maxHeight;
          final cols = wide ? 6 : 3;
          final rows = wide ? 1 : 2;
          return Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${widget.name} is running away!',
                  style: const TextStyle(
                    color: kLamp,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$shout   $caught / ${DetectiveChase.needed}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: max(0, 1 - time / _length),
                color: kStop,
                backgroundColor: Colors.white24,
                minHeight: 8,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Column(
                  children: [
                    for (var r = 0; r < rows; r++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var c = 0; c < cols; c++)
                              Expanded(child: _door(r * cols + c)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _door(int i) {
    final here = i == door;
    return GestureDetector(
      key: Key('door_$i'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _tap(i),
      child: Center(
        child: AspectRatio(
          aspectRatio: 0.55,
          child: Container(
            margin: const EdgeInsets.all(5),
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: here ? const Color(0xFFFFE9A8) : const Color(0xFF8D5A34),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              border: Border.all(color: kPaperDark, width: 4),
            ),
            child: here
                ? FractionalTranslation(
                    translation: Offset(0, 1 - _up),
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: FacePainter(
                        police ? kPoliceLook : widget.thief,
                        whole: true,
                        time: time,
                        turn: sin(time * 12) * 0.3,
                      ),
                    ),
                  )
                : const Align(
                    alignment: Alignment(0.75, 0.1),
                    child: CircleAvatar(radius: 6, backgroundColor: kLamp),
                  ),
          ),
        ),
      ),
    );
  }
}
