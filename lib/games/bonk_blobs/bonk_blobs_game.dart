import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../services/save_service.dart';
import '../../services/sound_service.dart';
import '../../widgets/full_screen_game.dart';
import 'bonk_world.dart';

const Color kBonkInk = Color(0xFF1A1A2E);

/// Where you actually play Bonk Blobs.
class BonkBlobsGameScreen extends StatefulWidget {
  final int humans;
  final int bots;
  final int difficulty;
  final BonkArena arena;
  final int? seed;

  const BonkBlobsGameScreen({
    super.key,
    this.humans = 1,
    this.bots = 3,
    this.difficulty = 1,
    this.arena = BonkArena.pizza,
    this.seed,
  });

  @override
  State<BonkBlobsGameScreen> createState() => _BonkBlobsGameScreenState();
}

class _BonkBlobsGameScreenState extends State<BonkBlobsGameScreen>
    with SingleTickerProviderStateMixin, FullScreenGame {
  late BonkWorld _world;
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final FocusNode _focus = FocusNode();
  Duration _last = Duration.zero;
  double _clock = 0;
  bool _saved = false;
  BonkPhase _lastPhase = BonkPhase.countdown;
  int _lastTick = -1;

  @override
  void initState() {
    super.initState();
    _newWorld();
    _ticker = createTicker(_tick)..start();
  }

  void _newWorld() {
    _world = BonkWorld(
      humans: widget.humans,
      bots: widget.bots,
      arena: widget.arena,
      difficulty: widget.difficulty,
      seed: widget.seed,
    );
    _saved = false;
    _lastPhase = _world.phase;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    _clock += dt;
    _world.step(dt);
    _sounds();
    _frame.value++;
  }

  void _sounds() {
    final w = _world;
    final sound = SoundService.instance;
    if (w.bonksThisStep > 0) sound.play(GameSound.hit);
    if (w.splashesThisStep > 0) sound.play(GameSound.place);
    if (w.boomsThisStep > 0) sound.play(GameSound.shoot);
    if (w.phase == BonkPhase.countdown) {
      final t = (BonkWorld.countdownTime - w.phaseTime).ceil();
      if (t != _lastTick && t > 0 && t <= 3)
        sound.play(GameSound.countdownTick);
      _lastTick = t;
    }
    if (w.phase != _lastPhase) {
      if (w.phase == BonkPhase.playing) sound.play(GameSound.countdown);
      if (w.phase == BonkPhase.roundOver) {
        final winner = w.roundWinner;
        sound.play(
          winner != null && winner.human
              ? GameSound.levelComplete
              : GameSound.levelFail,
        );
      }
      if (w.phase == BonkPhase.matchOver) {
        final winner = w.matchWinner;
        sound.play(
          winner != null && winner.human ? GameSound.win : GameSound.gameOver,
        );
        _saveWin();
      }
      _lastPhase = w.phase;
    }
  }

  void _saveWin() {
    if (_saved) return;
    _saved = true;
    final winner = _world.matchWinner;
    // Count matches won against bots.
    if (winner != null && winner.human && widget.bots > 0) {
      final save = SaveService.instance;
      save.saveHighScore(kBonkBlobsId, save.getHighScore(kBonkBlobsId) + 1);
    }
  }

  void _press(int player) {
    _world.tap(player);
  }

  // ------------------------------------------------------------ controls
  //
  // Drag to walk (a joystick that appears where you put your finger down),
  // a quick tap to DASH. Each player has their own touches.

  final Map<int, Map<int, _Touch>> _touches = {};

  void _down(int player, PointerDownEvent e) {
    _touches.putIfAbsent(player, () => {})[e.pointer] = _Touch(
      e.position,
      e.timeStamp,
    );
  }

  void _move(int player, PointerMoveEvent e) {
    final t = _touches[player]?[e.pointer];
    if (t == null) return;
    t.now = e.position;
    if ((t.now - t.start).distance > 10) t.moved = true;
    _updateWalk(player);
  }

  void _up(int player, PointerEvent e) {
    final t = _touches[player]?.remove(e.pointer);
    if (t == null) return;
    final quick = (e.timeStamp - t.at).inMilliseconds < 350;
    if (e is PointerUpEvent && !t.moved && quick) _press(player);
    _updateWalk(player);
  }

  _Touch? _stick(int player) {
    final touches = _touches[player];
    if (touches == null) return null;
    for (final t in touches.values) {
      if (t.moved) return t;
    }
    return null;
  }

  static const double _stickReach = 40;

  Offset _stickVector(_Touch t) {
    final v = (t.now - t.start) / _stickReach;
    final d = v.distance;
    return d > 1 ? v / d : v;
  }

  void _updateWalk(int player) {
    final t = _stick(player);
    _world.setWalk(player, t == null ? Offset.zero : _stickVector(t));
  }

  Widget _controls(int player, Widget child) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _down(player, e),
      onPointerMove: (e) => _move(player, e),
      onPointerUp: (e) => _up(player, e),
      onPointerCancel: (e) => _up(player, e),
      child: child,
    );
  }

  final Set<LogicalKeyboardKey> _held = {};

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final k = event.logicalKey;
    final moveKeys = {
      LogicalKeyboardKey.keyW: Offset(0, -1),
      LogicalKeyboardKey.keyA: Offset(-1, 0),
      LogicalKeyboardKey.keyS: Offset(0, 1),
      LogicalKeyboardKey.keyD: Offset(1, 0),
      LogicalKeyboardKey.arrowUp: Offset(0, -1),
      LogicalKeyboardKey.arrowLeft: Offset(-1, 0),
      LogicalKeyboardKey.arrowDown: Offset(0, 1),
      LogicalKeyboardKey.arrowRight: Offset(1, 0),
    };
    if (moveKeys.containsKey(k)) {
      if (event is KeyDownEvent) _held.add(k);
      if (event is KeyUpEvent) _held.remove(k);
      var v = Offset.zero;
      for (final h in _held) {
        v += moveKeys[h]!;
      }
      _world.setWalk(0, v);
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    int? p;
    if (k == LogicalKeyboardKey.space) p = 0;
    if (k == LogicalKeyboardKey.keyL || k == LogicalKeyboardKey.enter) p = 1;
    if (k == LogicalKeyboardKey.keyZ) p = 2;
    if (k == LogicalKeyboardKey.keyM) p = 3;
    if (p == null || p >= widget.humans) return KeyEventResult.ignored;
    _press(p);
    return KeyEventResult.handled;
  }

  void _playAgain() {
    setState(_newWorld);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: seaColor(widget.arena),
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final pad = MediaQuery.paddingOf(context);
            return ValueListenableBuilder<int>(
              valueListenable: _frame,
              builder: (context, _, _) => _buildFrame(size, pad),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFrame(Size size, EdgeInsets pad) {
    final w = _world;
    const topBar = 56.0;
    final top = pad.top + topBar;
    final btn = (min(size.width, size.height) * 0.24).clamp(74.0, 120.0);
    final edge = 12.0;
    final bottom = pad.bottom + edge;

    final children = <Widget>[
      Positioned.fill(
        child: CustomPaint(
          painter: BonkPainter(w, _clock, top: top, bottom: pad.bottom),
        ),
      ),
    ];

    if (widget.humans == 1) {
      // One player: drag ANYWHERE to walk, tap anywhere to dash.
      children.add(
        Positioned.fill(
          top: top,
          child: _controls(
            0,
            const SizedBox.expand(key: Key('bonk_tap_anywhere')),
          ),
        ),
      );
      final t = _stick(0);
      if (t != null) {
        const ring = _stickReach * 2;
        final knob = t.start + _stickVector(t) * _stickReach;
        children.add(
          Positioned(
            left: t.start.dx - ring / 2,
            top: t.start.dy - ring / 2,
            child: IgnorePointer(
              child: Container(
                width: ring,
                height: ring,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.15),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.6),
                    width: 3,
                  ),
                ),
              ),
            ),
          ),
        );
        children.add(
          Positioned(
            left: knob.dx - 24,
            top: knob.dy - 24,
            child: IgnorePointer(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: w.blobs[0].look.color,
                  border: Border.all(color: kBonkInk, width: 3),
                ),
              ),
            ),
          ),
        );
      }
      children.add(
        Positioned(
          right: edge + pad.right,
          bottom: bottom,
          child: Listener(
            key: const Key('bonk_dash'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => _press(0),
            child: _button(w.blobs[0], btn * 1.1, 'DASH'),
          ),
        ),
      );
    } else {
      // Party: everyone gets a button in their own corner.
      for (var i = 0; i < widget.humans && i < w.blobs.length; i++) {
        final b = w.blobs[i];
        final atTop = i == 1 || i == 3;
        final atLeft = i == 0 || i == 3;
        children.add(
          Positioned(
            left: atLeft ? edge + pad.left : null,
            right: atLeft ? null : edge + pad.right,
            top: atTop ? top + 4 : null,
            bottom: atTop ? null : bottom,
            child: KeyedSubtree(
              key: Key('bonk_button_$i'),
              child: _controls(
                i,
                RotatedBox(
                  quarterTurns: atTop ? 2 : 0,
                  child: _button(
                    b,
                    btn,
                    'P${i + 1}',
                    knob: _stick(i) == null
                        ? Offset.zero
                        : _stickVector(_stick(i)!) * (atTop ? -1 : 1),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    children.add(
      Positioned(
        left: 0,
        right: 0,
        top: pad.top,
        height: topBar,
        child: _topBar(),
      ),
    );

    final banner = _banner();
    if (banner != null) children.add(banner);
    if (w.phase == BonkPhase.matchOver) children.add(_matchOver());

    return Stack(children: children);
  }

  Widget _button(
    Blob b,
    double size,
    String label, {
    Offset knob = Offset.zero,
  }) {
    final cool = b.cooldown / BonkWorld.dashCooldown;
    final out = !b.alive || b.falling >= 0;
    return Opacity(
      opacity: out ? 0.35 : 1,
      child: Transform.translate(
        offset: knob * size * 0.22,
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ButtonPainter(b.look, cool.clamp(0.0, 1.0)),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: kBonkInk,
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    out ? 'OUT' : (label == 'DASH' ? 'TAP!' : 'DASH'),
                    style: TextStyle(
                      color: kBonkInk.withValues(alpha: 0.75),
                      fontSize: size * 0.13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    final w = _world;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          GestureDetector(
            key: const Key('bonk_back'),
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: kBonkInk, width: 2.5),
              ),
              child: const Icon(Icons.arrow_back_rounded, color: kBonkInk),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: kBonkInk, width: 2.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Round ${w.round}',
                      style: const TextStyle(
                        color: kBonkInk,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    for (final b in w.blobs) ...[
                      const SizedBox(width: 10),
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: b.alive ? b.look.color : Colors.grey.shade400,
                          shape: BoxShape.circle,
                          border: Border.all(color: kBonkInk, width: 2),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${b.wins}',
                        style: const TextStyle(
                          color: kBonkInk,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Text(
                      '/ ${w.winsNeeded} 👑',
                      style: const TextStyle(
                        color: kBonkInk,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 52),
        ],
      ),
    );
  }

  Widget? _banner() {
    final w = _world;
    String? big;
    String? small;
    Color color = Colors.white;
    switch (w.phase) {
      case BonkPhase.countdown:
        final t = (BonkWorld.countdownTime - w.phaseTime).ceil();
        big = t >= 3 ? 'Round ${w.round}' : '$t';
        small = widget.humans == 1
            ? 'Drag to walk. TAP to dash and BONK!'
            : 'Drag your button to walk. TAP it to dash and BONK!';
      case BonkPhase.playing:
        if (w.phaseTime < 0.7) {
          big = 'BONK!';
          color = const Color(0xFFFFEB3B);
        } else if (w.collapsed && w.roundTime < BonkWorld.collapseTime + 1.5) {
          big = 'COLLAPSE!';
          color = const Color(0xFFFF6D00);
        } else if (w.collapseComing) {
          small = '🌋 The volcano is going to COLLAPSE!';
        } else if (w.rumbling) {
          small = '🌋 The volcano is rumbling! Get ready to dodge!';
        } else if (w.humansAllOut && widget.humans == 1) {
          small = "You're out! Who will win?";
        } else if (w.roundTime > BonkWorld.shrinkStart - 2 &&
            w.roundTime < BonkWorld.shrinkStart + 2) {
          small = 'The island is shrinking!';
        }
      case BonkPhase.roundOver:
        final winner = w.roundWinner;
        if (winner == null) {
          big = 'Nobody wins!';
        } else {
          big = winner.human && widget.humans == 1
              ? 'You win the round!'
              : '${winner.name} wins the round!';
          color = winner.look.color;
        }
      case BonkPhase.matchOver:
        return null;
    }
    if (big == null && small == null) return null;
    // While playing, little messages sit at the top so they don't hide
    // the island.
    final atTop = big == null && w.phase == BonkPhase.playing;
    return Positioned(
      left: 16,
      right: 16,
      top: atTop ? MediaQuery.paddingOf(context).top + 62 : 0,
      bottom: atTop ? null : 0,
      child: IgnorePointer(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (big != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    big,
                    style: TextStyle(
                      color: color,
                      fontSize: 52,
                      fontWeight: FontWeight.w900,
                      shadows: const [
                        Shadow(color: kBonkInk, offset: Offset(3, 3)),
                        Shadow(color: kBonkInk, blurRadius: 8),
                      ],
                    ),
                  ),
                ),
              if (small != null)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kBonkInk, width: 2.5),
                  ),
                  child: Text(
                    small,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: kBonkInk,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _matchOver() {
    final winner = _world.matchWinner;
    final youWon = winner != null && winner.human;
    final title = winner == null
        ? 'Nobody wins!'
        : widget.humans == 1
        ? (youWon ? 'YOU WIN! 🏆' : '${winner.name} wins!')
        : '${winner.name} wins! 🏆';
    final line = winner == null
        ? 'Everyone fell in. Splash!'
        : youWon && widget.humans == 1
        ? 'Bonk champion of ${widget.arena.title}!'
        : widget.humans == 1
        ? 'Better luck next time. Bonk harder!'
        : 'The best bonker on ${widget.arena.title}!';
    return Positioned.fill(
      child: Container(
        color: const Color(0x99000000),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 380),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: kBonkInk, width: 3),
              boxShadow: const [
                BoxShadow(color: kBonkInk, offset: Offset(0, 6)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (winner != null)
                  SizedBox(
                    width: 90,
                    height: 90,
                    child: CustomPaint(
                      painter: BlobPainter(winner.look, _clock, crown: true),
                    ),
                  ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: kBonkInk,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  line,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kBonkInk, fontSize: 16),
                ),
                const SizedBox(height: 18),
                _bigButton(
                  'PLAY AGAIN',
                  const Color(0xFFFF4081),
                  _playAgain,
                  const Key('bonk_again'),
                ),
                const SizedBox(height: 10),
                _bigButton(
                  'MENU',
                  const Color(0xFF40C4FF),
                  () => Navigator.of(context).maybePop(),
                  const Key('bonk_menu'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bigButton(String text, Color color, VoidCallback onTap, Key key) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kBonkInk, width: 3),
          boxShadow: const [BoxShadow(color: kBonkInk, offset: Offset(0, 4))],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ art

Color seaColor(BonkArena arena) => switch (arena) {
  BonkArena.pizza => const Color(0xFFD84315),
  BonkArena.ice => const Color(0xFF0D47A1),
  BonkArena.donut => const Color(0xFF6D4C41),
  BonkArena.volcano => const Color(0xFFE65100),
};

class _ButtonPainter extends CustomPainter {
  final BlobLook look;
  final double cool;
  _ButtonPainter(this.look, this.cool);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c + const Offset(0, 4), r - 2, Paint()..color = kBonkInk);
    canvas.drawCircle(c, r - 2, Paint()..color = look.color);
    canvas.drawCircle(
      c,
      r - 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = kBonkInk,
    );
    if (cool > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 9),
        -pi / 2,
        pi * 2 * cool,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(_ButtonPainter old) =>
      old.cool != cool || old.look != look;
}

/// A single blob for menus and the winner box.
class BlobPainter extends CustomPainter {
  final BlobLook look;
  final double time;
  final bool crown;
  BlobPainter(this.look, this.time, {this.crown = false});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * 0.36;
    final c = size.center(Offset(0, crown ? r * 0.25 : 0));
    drawBlob(
      canvas,
      c,
      r,
      look,
      look: sin(time * 2) * 0.8,
      squish: (sin(time * 5) + 1) * 0.15,
    );
    if (crown) _drawCrown(canvas, c - Offset(0, r * 1.05), r * 0.7);
  }

  @override
  bool shouldRepaint(BlobPainter old) => old.time != time;
}

void _drawCrown(Canvas canvas, Offset at, double w) {
  final h = w * 0.6;
  final path = Path()
    ..moveTo(at.dx - w / 2, at.dy)
    ..lineTo(at.dx - w / 2, at.dy - h)
    ..lineTo(at.dx - w / 4, at.dy - h * 0.5)
    ..lineTo(at.dx, at.dy - h * 1.1)
    ..lineTo(at.dx + w / 4, at.dy - h * 0.5)
    ..lineTo(at.dx + w / 2, at.dy - h)
    ..lineTo(at.dx + w / 2, at.dy)
    ..close();
  canvas.drawPath(path, Paint()..color = const Color(0xFFFFD600));
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..color = kBonkInk,
  );
}

/// Draws a jelly blob with googly eyes looking towards [look] (radians).
void drawBlob(
  Canvas canvas,
  Offset c,
  double r,
  BlobLook blob, {
  double look = 0,
  double squish = 0,
  double alpha = 1,
  bool worried = false,
}) {
  final wobble = 1 + squish * 0.25;
  final rect = Rect.fromCenter(
    center: c,
    width: r * 2 * wobble,
    height: r * 2 / wobble,
  );
  // Shadow.
  canvas.drawOval(
    rect.shift(Offset(0, r * 0.25)),
    Paint()..color = Colors.black.withValues(alpha: 0.25 * alpha),
  );
  canvas.drawOval(rect, Paint()..color = blob.color.withValues(alpha: alpha));
  canvas.drawOval(
    rect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, r * 0.1)
      ..color = kBonkInk.withValues(alpha: alpha),
  );
  // Shine.
  canvas.drawOval(
    Rect.fromCenter(
      center: c + Offset(-r * 0.4, -r * 0.45),
      width: r * 0.45,
      height: r * 0.28,
    ),
    Paint()..color = Colors.white.withValues(alpha: 0.6 * alpha),
  );
  // Googly eyes.
  final eyeDir = Offset(cos(look), sin(look));
  for (final side in [-1.0, 1.0]) {
    final e = c + Offset(side * r * 0.36, -r * 0.15);
    canvas.drawCircle(
      e,
      r * 0.27,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      e,
      r * 0.27,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1, r * 0.06)
        ..color = kBonkInk.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      e + eyeDir * r * 0.12,
      r * 0.12,
      Paint()..color = kBonkInk.withValues(alpha: alpha),
    );
  }
  // Mouth.
  final m = c + Offset(0, r * 0.4);
  final mouth = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = max(1.2, r * 0.09)
    ..strokeCap = StrokeCap.round
    ..color = kBonkInk.withValues(alpha: alpha);
  if (worried) {
    canvas.drawCircle(m, r * 0.14, mouth..style = PaintingStyle.fill);
  } else {
    canvas.drawArc(
      Rect.fromCenter(
        center: m - Offset(0, r * 0.12),
        width: r * 0.6,
        height: r * 0.3,
      ),
      0.2,
      pi - 0.4,
      false,
      mouth,
    );
  }
}

/// Paints the sea, the island, the blobs and all the BONK!s.
class BonkPainter extends CustomPainter {
  final BonkWorld world;
  final double time;
  final double top;
  final double bottom;

  BonkPainter(this.world, this.time, {required this.top, required this.bottom});

  late Offset _c;
  late double _s;

  /// How squashed the ground looks: we look at the island from an angle.
  static const double tilt = 0.66;

  /// How thick the island looks, in pixels.
  double get _depth => _s * 0.16;

  /// Height of the volcano cone, in pixels.
  double get _coneH => _s * 0.3;

  /// A point on the ground, on screen.
  Offset _p(Offset world) => _c + Offset(world.dx * _s, world.dy * _s * tilt);

  /// A point on the ground inside [_ground] drawing (before squashing).
  Offset _g(Offset world) => _c + world * _s;

  /// Draws flat things lying on the ground: circles become ovals.
  void _ground(Canvas canvas, void Function() draw, {double drop = 0}) {
    canvas.save();
    canvas.translate(_c.dx, _c.dy + drop);
    canvas.scale(1, tilt);
    canvas.translate(-_c.dx, -_c.dy);
    draw();
    canvas.restore();
  }

  void _oval(Canvas canvas, Offset at, double r, Paint paint) {
    canvas.drawOval(
      Rect.fromCenter(center: at, width: r * 2, height: r * 2 * tilt),
      paint,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final availH = size.height - top - bottom;
    _s = min(size.width / 2, availH / (2 * tilt + 0.16)) * 0.9;
    _c = Offset(size.width / 2, top + availH / 2 - _depth / 2);

    _sea(canvas, size);
    for (final s in world.splashes) {
      _splash(canvas, s);
    }
    // Blobs falling off the back edge go behind the island.
    final falling = world.blobs.where((b) => b.alive && b.falling >= 0);
    for (final b in falling.where((b) => b.pos.dy < 0)) {
      _blob(canvas, b);
    }
    _island(canvas);
    _ground(canvas, () {
      for (final f in world.fireballs) {
        _fireMarker(canvas, f);
      }
    });
    for (final p in world.powerUps) {
      _powerUp(canvas, p);
    }
    // Things further back are drawn first, so nearer ones stand in front.
    final standing = world.blobs.where((b) => b.onIsland).toList()
      ..sort((a, b) => a.pos.dy.compareTo(b.pos.dy));
    final cone = world.arena == BonkArena.volcano && !world.collapsed;
    for (final b in standing.where((b) => !cone || b.pos.dy < 0)) {
      _blob(canvas, b);
    }
    if (cone) _volcanoCone(canvas);
    for (final b in standing.where((b) => cone && b.pos.dy >= 0)) {
      _blob(canvas, b);
    }
    for (final b in falling.where((b) => b.pos.dy >= 0)) {
      _blob(canvas, b);
    }
    for (final f in world.fireballs) {
      _fireball(canvas, f);
    }
    for (final b in world.booms) {
      _boom(canvas, b);
    }
    for (final p in world.pops) {
      _pop(canvas, p);
    }
  }

  /// The side of the island, so it looks like a thick slab floating in
  /// the sea.
  void _islandSide(Canvas canvas, double r, Color side, Color dark) {
    final d = _depth;
    // Shadow on the sea.
    canvas.drawOval(
      Rect.fromCenter(
        center: _c + Offset(0, d * 1.3),
        width: r * 2.1,
        height: r * 2 * tilt * 1.05,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    final body = Path()
      ..addRect(Rect.fromLTRB(_c.dx - r, _c.dy, _c.dx + r, _c.dy + d))
      ..addOval(
        Rect.fromCenter(
          center: _c + Offset(0, d),
          width: r * 2,
          height: r * 2 * tilt,
        ),
      );
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [dark, side, side, dark],
          stops: const [0, 0.3, 0.65, 1],
        ).createShader(Rect.fromLTRB(_c.dx - r, 0, _c.dx + r, 1)),
    );
    // A darker band near the bottom, like rock or crust.
    canvas.drawOval(
      Rect.fromCenter(
        center: _c + Offset(0, d),
        width: r * 2,
        height: r * 2 * tilt,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(2, d * 0.12)
        ..color = kBonkInk.withValues(alpha: 0.35),
    );
  }

  /// The inside wall of a hole in the middle of the island.
  void _holeWall(Canvas canvas, double hr, Color wall, Color bottom) {
    _ground(canvas, () {
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: _c, radius: hr)));
      canvas.drawCircle(_c, hr, Paint()..color = wall);
      canvas.drawCircle(
        _c + Offset(0, _depth / tilt),
        hr,
        Paint()..color = bottom,
      );
      canvas.restore();
      canvas.drawCircle(
        _c,
        hr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(2, hr * 0.06)
          ..color = kBonkInk.withValues(alpha: 0.4),
      );
    });
  }

  // ---------------------------------------------------------- volcano art

  void _volcanoIsland(Canvas canvas, double r) {
    canvas.drawCircle(_c, r, Paint()..color = const Color(0xFF3E3B3B));
    canvas.drawCircle(_c, r * 0.97, Paint()..color = const Color(0xFF575050));
    // Glowing cracks.
    final glow = 0.6 + 0.4 * sin(time * 3);
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, r * 0.012)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFF9100).withValues(alpha: glow);
    final rnd = Random(5);
    for (var i = 0; i < 12; i++) {
      final a = rnd.nextDouble() * pi * 2;
      var d = 0.3 + rnd.nextDouble() * 0.55;
      var p = Offset(cos(a), sin(a)) * d;
      final path = Path()..moveTo(_c.dx + p.dx * r, _c.dy + p.dy * r);
      for (var j = 0; j < 3; j++) {
        final b = a + (rnd.nextDouble() - 0.5) * 0.8;
        d += 0.05 + rnd.nextDouble() * 0.05;
        p = Offset(cos(b), sin(b)) * d;
        path.lineTo(_c.dx + p.dx * r, _c.dy + p.dy * r);
      }
      canvas.drawPath(path, crack);
    }
    // Rocks.
    for (var i = 0; i < 10; i++) {
      final a = rnd.nextDouble() * pi * 2;
      final d = 0.3 + rnd.nextDouble() * 0.6;
      canvas.drawCircle(
        _c + Offset(cos(a), sin(a)) * d * r,
        r * 0.03,
        Paint()..color = const Color(0xFF2B2828),
      );
    }

    if (world.collapsed) {
      // A bubbling lava pit where the volcano used to be.
      final hole = world.holeNow * _s;
      canvas.drawCircle(
        _c,
        hole * 1.1,
        Paint()..color = const Color(0xFF2B2828),
      );
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: _c, radius: hole)),
      );
      canvas.drawCircle(_c, hole, Paint()..color = const Color(0xFF3E3B3B));
      canvas.drawCircle(
        _c + Offset(0, _depth / tilt),
        hole,
        Paint()..color = const Color(0xFFFF6D00),
      );
      canvas.restore();
      for (var i = 0; i < 5; i++) {
        final t = (time * 0.7 + i / 5) % 1;
        final a = i * 2.4;
        canvas.drawCircle(
          _c + Offset(cos(a), sin(a)) * hole * 0.5,
          hole * 0.15 * t,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xFFFFEB3B).withValues(alpha: 1 - t),
        );
      }
    }
  }

  /// The volcano cone, standing up out of the island.
  void _volcanoCone(Canvas canvas) {
    final v = BonkWorld.volcanoRadius * _s;
    final h = _coneH;
    final shake = world.rumbling
        ? Offset(sin(time * 55), cos(time * 47)) * _s * 0.01
        : Offset.zero;
    final c = _c + shake;
    final topC = c - Offset(0, h);
    final tw = v * 0.42;
    final cone = Path()
      ..moveTo(c.dx - v, c.dy)
      ..quadraticBezierTo(
        c.dx - v * 0.6,
        c.dy - h * 0.55,
        topC.dx - tw,
        topC.dy,
      )
      ..lineTo(topC.dx + tw, topC.dy)
      ..quadraticBezierTo(c.dx + v * 0.6, c.dy - h * 0.55, c.dx + v, c.dy)
      ..arcTo(
        Rect.fromCenter(center: c, width: v * 2, height: v * 2 * tilt),
        0,
        pi,
        false,
      )
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF3E2723), Color(0xFF795548), Color(0xFF4E342E)],
          stops: [0, 0.45, 1],
        ).createShader(Rect.fromLTRB(c.dx - v, 0, c.dx + v, 1)),
    );
    // Lava dribbling down the front.
    final drip = Paint()
      ..strokeWidth = max(2, v * 0.12)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFF6D00);
    for (var i = 0; i < 4; i++) {
      final x = (i - 1.5) / 1.5;
      final from = topC + Offset(x * tw * 0.8, tw * tilt * 0.5);
      final len = 0.45 + 0.25 * ((i * 37) % 5) / 5 + 0.05 * sin(time * 2 + i);
      final to = Offset.lerp(
        from,
        c + Offset(x * v * 0.85, v * tilt * 0.5),
        len,
      )!;
      canvas.drawLine(from, to, drip);
    }
    canvas.drawPath(
      cone,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(2, v * 0.05)
        ..color = kBonkInk.withValues(alpha: 0.6),
    );
    // Glowing crater.
    final hot = world.rumbling ? 1.0 : 0.6 + 0.2 * sin(time * 4);
    _oval(canvas, topC, tw, Paint()..color = const Color(0xFF3E2723));
    _oval(
      canvas,
      topC,
      tw * 0.8,
      Paint()
        ..color = Color.lerp(
          const Color(0xFFBF360C),
          const Color(0xFFFFAB00),
          hot,
        )!,
    );
    _oval(
      canvas,
      topC,
      tw * 0.45,
      Paint()..color = const Color(0xFFFFEB3B).withValues(alpha: hot),
    );
    if (world.rumbling) {
      // Glow above the crater.
      canvas.drawCircle(
        topC - Offset(0, tw * 0.6),
        tw * (1.2 + 0.3 * sin(time * 20)),
        Paint()..color = const Color(0x55FF9100),
      );
    }
    // Smoke puffs.
    for (var i = 0; i < 3; i++) {
      final t = (time * 0.4 + i / 3) % 1;
      canvas.drawCircle(
        topC + Offset(sin(time + i) * v * 0.3, -v * 0.2 - t * v * 1.6),
        v * (0.2 + t * 0.35),
        Paint()..color = Colors.grey.shade300.withValues(alpha: 0.45 * (1 - t)),
      );
    }
  }

  /// A red target on the ground where a fireball will land.
  void _fireMarker(Canvas canvas, Fireball f) {
    if (world.roundTime < f.launch) return;
    final t = ((world.roundTime - f.launch) / f.flight).clamp(0.0, 1.0);
    final at = _g(f.target);
    final r = (f.mega ? 0.2 : 0.16) * _s;
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..color = const Color(0xFFFF1744).withValues(alpha: 0.12 + 0.25 * t),
    );
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(2, _s * 0.012)
        ..color = const Color(
          0xFFFF1744,
        ).withValues(alpha: 0.5 + 0.5 * sin(time * 18).abs()),
    );
    canvas.drawCircle(
      at,
      r * t,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, _s * 0.008)
        ..color = Colors.white.withValues(alpha: 0.7),
    );
  }

  Offset _fireAt(Fireball f, double t) {
    final ground = Offset.lerp(Offset.zero, f.target, t)!;
    final height = sin(pi * t) * (f.mega ? 0.7 : 0.55) * _s + (1 - t) * _coneH;
    return _p(ground) - Offset(0, height);
  }

  void _fireball(Canvas canvas, Fireball f) {
    if (world.roundTime < f.launch) return;
    final t = ((world.roundTime - f.launch) / f.flight).clamp(0.0, 1.0);
    final r = (f.mega ? 0.06 : 0.045) * _s;
    // Trail.
    for (var i = 4; i >= 1; i--) {
      final tt = (t - i * 0.04).clamp(0.0, 1.0);
      canvas.drawCircle(
        _fireAt(f, tt),
        r * (1 - i * 0.15),
        Paint()
          ..color = const Color(0xFFFF6D00).withValues(alpha: 0.5 - i * 0.1),
      );
    }
    final at = _fireAt(f, t);
    canvas.drawCircle(at, r * 1.4, Paint()..color = const Color(0x66FFAB00));
    canvas.drawCircle(at, r, Paint()..color = const Color(0xFFFF3D00));
    canvas.drawCircle(at, r * 0.6, Paint()..color = const Color(0xFFFFC400));
    canvas.drawCircle(at, r * 0.3, Paint()..color = const Color(0xFFFFF59D));
  }

  void _boom(Canvas canvas, Boom b) {
    final t = b.age / 0.7;
    final at = _p(b.pos);
    final r = b.size * _s * (0.6 + t * 0.7);
    _oval(
      canvas,
      at,
      r,
      Paint()..color = const Color(0xFFFF6D00).withValues(alpha: 0.7 * (1 - t)),
    );
    _oval(
      canvas,
      at,
      r * 0.6,
      Paint()..color = const Color(0xFFFFEB3B).withValues(alpha: 0.8 * (1 - t)),
    );
    _oval(
      canvas,
      at,
      r * 1.15,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(2, _s * 0.015)
        ..color = Colors.white.withValues(alpha: 1 - t),
    );
  }

  void _sea(Canvas canvas, Size size) {
    final sea = seaColor(world.arena);
    canvas.drawRect(Offset.zero & size, Paint()..color = sea);
    final light = Color.lerp(sea, Colors.white, 0.18)!;
    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2, _s * 0.02)
      ..color = light.withValues(alpha: 0.5);
    for (var i = 0; i < 4; i++) {
      final t = (time * 0.25 + i / 4) % 1;
      final r = world.islandRadius * _s * (1.05 + t * 0.8);
      ripple.color = light.withValues(alpha: 0.5 * (1 - t));
      _oval(canvas, _c + Offset(0, _depth), r, ripple);
    }
  }

  void _island(Canvas canvas) {
    final r = world.islandRadius * _s;
    // A warning glow before it starts shrinking, and while it shrinks.
    final warn =
        world.phase == BonkPhase.playing &&
        world.roundTime > BonkWorld.shrinkStart - 2 &&
        world.islandRadius > BonkWorld.minRadius;
    final (side, dark) = switch (world.arena) {
      BonkArena.pizza => (const Color(0xFFD9A05B), const Color(0xFF8D5A26)),
      BonkArena.ice => (const Color(0xFF90CAF9), const Color(0xFF42A5F5)),
      BonkArena.donut => (const Color(0xFFC98B45), const Color(0xFF7B4A1C)),
      BonkArena.volcano => (const Color(0xFF4E4545), const Color(0xFF221E1E)),
    };
    _islandSide(canvas, r, side, dark);
    _ground(canvas, () => _islandTop(canvas, r, warn));
    if (world.arena == BonkArena.donut) {
      _holeWall(canvas, world.holeNow * _s, dark, seaColor(world.arena));
    }
  }

  void _islandTop(Canvas canvas, double r, bool warn) {
    switch (world.arena) {
      case BonkArena.pizza:
        canvas.drawCircle(_c, r, Paint()..color = const Color(0xFFC68A3E));
        canvas.drawCircle(
          _c,
          r * 0.9,
          Paint()..color = const Color(0xFFFFCA28),
        );
        canvas.drawCircle(
          _c,
          r * 0.9,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.03
            ..color = const Color(0xFFE64A19).withValues(alpha: 0.6),
        );
        final rnd = Random(7);
        for (var i = 0; i < 14; i++) {
          final a = rnd.nextDouble() * pi * 2;
          final d = sqrt(rnd.nextDouble()) * 0.78;
          final p = Offset(cos(a), sin(a)) * d;
          if (p.distance * 1 > 0.82) continue;
          canvas.drawCircle(
            _c + p * r,
            r * 0.075,
            Paint()..color = const Color(0xFFC62828),
          );
          canvas.drawCircle(
            _c + p * r + Offset(-r * 0.02, -r * 0.02),
            r * 0.02,
            Paint()..color = const Color(0x66FFFFFF),
          );
        }
        // Slice lines.
        final cut = Paint()
          ..strokeWidth = max(1, r * 0.012)
          ..color = const Color(0x55A0522D);
        for (var i = 0; i < 4; i++) {
          final a = i * pi / 4;
          canvas.drawLine(
            _c + Offset(cos(a), sin(a)) * r * 0.9,
            _c - Offset(cos(a), sin(a)) * r * 0.9,
            cut,
          );
        }
      case BonkArena.ice:
        canvas.drawCircle(_c, r, Paint()..color = const Color(0xFFE3F2FD));
        canvas.drawCircle(
          _c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.05
            ..color = const Color(0xFF90CAF9),
        );
        final shine = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, r * 0.02)
          ..strokeCap = StrokeCap.round
          ..color = Colors.white;
        final rnd = Random(3);
        for (var i = 0; i < 9; i++) {
          final a = rnd.nextDouble() * pi * 2;
          final d = rnd.nextDouble() * 0.7;
          final p = _c + Offset(cos(a), sin(a)) * d * r;
          final dir = Offset(cos(a + 1), sin(a + 1)) * r * 0.12;
          canvas.drawLine(p - dir, p + dir, shine);
        }
      case BonkArena.volcano:
        _volcanoIsland(canvas, r);
      case BonkArena.donut:
        final hole = world.holeNow;
        canvas.drawCircle(_c, r, Paint()..color = const Color(0xFFD7A15E));
        // Icing with wavy edge.
        final icing = Path();
        for (var i = 0; i <= 48; i++) {
          final a = i / 48 * pi * 2;
          final rr = r * (0.86 + 0.04 * sin(a * 9));
          final p = _c + Offset(cos(a), sin(a)) * rr;
          i == 0 ? icing.moveTo(p.dx, p.dy) : icing.lineTo(p.dx, p.dy);
        }
        icing.close();
        canvas.drawPath(icing, Paint()..color = const Color(0xFFFF80AB));
        final rnd = Random(11);
        const sprinkles = [
          Color(0xFFFFFFFF),
          Color(0xFF40C4FF),
          Color(0xFFFFEB3B),
          Color(0xFF69F0AE),
        ];
        for (var i = 0; i < 40; i++) {
          final a = rnd.nextDouble() * pi * 2;
          final d = 0.35 + rnd.nextDouble() * 0.45;
          final p = _c + Offset(cos(a), sin(a)) * d * r;
          final dir = Offset(cos(a * 3), sin(a * 3)) * r * 0.025;
          canvas.drawLine(
            p - dir,
            p + dir,
            Paint()
              ..strokeWidth = max(2, r * 0.02)
              ..strokeCap = StrokeCap.round
              ..color = sprinkles[i % 4],
          );
        }
        final hr = hole * _s;
        canvas.drawCircle(
          _c,
          hr * 1.12,
          Paint()..color = const Color(0xFFD7A15E),
        );
    }
    if (warn) {
      final flash = (sin(time * 10) + 1) / 2;
      canvas.drawCircle(
        _c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(3, r * 0.025)
          ..color = const Color(
            0xFFFF1744,
          ).withValues(alpha: 0.4 + 0.5 * flash),
      );
    }
  }

  void _powerUp(Canvas canvas, PowerUp p) {
    final bob = sin(time * 4 + p.pos.dx * 10) * _s * 0.015;
    final r = _s * 0.07;
    final fade = p.age > 7 ? ((sin(time * 20) + 1) / 2) : 1.0;
    _oval(
      canvas,
      _p(p.pos),
      r * 0.9,
      Paint()..color = Colors.black.withValues(alpha: 0.25 * fade),
    );
    final at = _p(p.pos) - Offset(0, r * 1.3) + Offset(0, bob);
    canvas.drawCircle(
      at,
      r * 1.3,
      Paint()..color = Colors.white.withValues(alpha: 0.5 * fade),
    );
    canvas.drawCircle(
      at,
      r,
      Paint()..color = Colors.white.withValues(alpha: fade),
    );
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = kBonkInk.withValues(alpha: fade),
    );
    _text(
      canvas,
      p.kind.emoji,
      at,
      r * 1.2,
      Colors.black.withValues(alpha: fade),
    );
  }

  void _splash(Canvas canvas, Splash s) {
    final at = _p(s.pos) + Offset(0, _depth);
    final t = s.age / 0.9;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2, _s * 0.015)
      ..color = (s.lava ? const Color(0xFFFFAB00) : Colors.white).withValues(
        alpha: 1 - t,
      );
    _oval(canvas, at, _s * (0.05 + t * 0.2), ring);
    _oval(canvas, at, _s * (0.02 + t * 0.1), ring);
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final d = _s * t * 0.18;
      final up = sin(t * pi) * _s * 0.08;
      canvas.drawCircle(
        at + Offset(cos(a) * d, sin(a) * d * 0.6 - up),
        _s * 0.012 * (1 - t) + 1,
        Paint()
          ..color = (s.lava ? const Color(0xFFFFEB3B) : Colors.white)
              .withValues(alpha: 1 - t),
      );
    }
  }

  void _blob(Canvas canvas, Blob b) {
    var r = b.radius * _s;
    var alpha = 1.0;
    final falling = b.falling >= 0;
    if (falling) {
      final t = (b.falling / 0.7).clamp(0.0, 1.0);
      r *= 1 - t * 0.7;
      alpha = 1 - t * 0.6;
    }
    var ground = _p(b.pos);
    if (falling) {
      // Sinking down past the side of the island.
      ground += Offset(0, _depth * (b.falling / 0.7).clamp(0.0, 1.0) * 1.5);
    }
    // The blob stands on the ground.
    final at = ground - Offset(0, r * 0.75);
    if (!falling) {
      _oval(
        canvas,
        ground + Offset(0, r * 0.1),
        r * 0.95,
        Paint()..color = Colors.black.withValues(alpha: 0.3),
      );
    }

    // Power aura.
    if (b.power == PowerKind.zoom) {
      canvas.drawCircle(
        at,
        r * 1.35,
        Paint()
          ..color = const Color(
            0xFFFFEB3B,
          ).withValues(alpha: 0.35 + 0.2 * sin(time * 15)),
      );
    }
    if (b.spicyReady) {
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4 + time * 3;
        canvas.drawCircle(
          at + Offset(cos(a), sin(a)) * r * 1.15,
          r * 0.25,
          Paint()..color = const Color(0xFFFF6D00).withValues(alpha: 0.8),
        );
      }
    }

    // Arrow, lying flat on the ground.
    if (!falling && world.phase != BonkPhase.matchOver) {
      final rr = b.radius * _s;
      _ground(canvas, () {
        final g = _g(b.pos);
        final dir = b.aim;
        final side = Offset(-dir.dy, dir.dx);
        final ready = b.cooldown <= 0;
        final big = b.human ? 1.0 : 0.75;
        final tip = g + dir * (rr + _s * 0.17 * big + rr * 0.2);
        final base = g + dir * (rr + _s * 0.03);
        final half = _s * 0.065 * big;
        final path = Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo((base + side * half).dx, (base + side * half).dy)
          ..lineTo((base - side * half).dx, (base - side * half).dy)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..color = (ready ? b.look.color : Colors.white).withValues(
              alpha: ready ? 1 : 0.5,
            ),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(2, _s * 0.01)
            ..strokeJoin = StrokeJoin.round
            ..color = kBonkInk.withValues(alpha: ready ? 1 : 0.4),
        );
      });
    }

    // Speed lines when dashing.
    if (b.dashing > 0 && !falling) {
      final back = -b.vel / (b.vel.distance + 1e-6);
      final side = Offset(-back.dy, back.dx);
      final line = Paint()
        ..strokeWidth = max(1.5, r * 0.12)
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.8);
      for (final s in [-0.5, 0.0, 0.5]) {
        final from = at + back * r * 1.2 + side * r * s;
        canvas.drawLine(from, from + back * r * 0.9, line);
      }
    }

    drawBlob(
      canvas,
      at,
      r,
      b.look,
      look: b.arrow,
      squish: b.squish,
      alpha: alpha,
      worried: falling || !world.onLand(b.pos, 0.1),
    );

    if (b.wins > 0 && !falling) {
      // Little crowns for rounds won.
      for (var i = 0; i < b.wins; i++) {
        final x = (i - (b.wins - 1) / 2) * r * 0.55;
        _drawCrownSmall(canvas, at + Offset(x, -r * 1.05), r * 0.45);
      }
    }
    if (b.human && world.humansCount > 1 && !falling) {
      _text(
        canvas,
        'P${b.index + 1}',
        ground + Offset(0, r * 0.75),
        max(11, r * 0.6),
        Colors.white,
        outline: true,
      );
    } else if (b.human && !falling) {
      _text(
        canvas,
        'YOU',
        ground + Offset(0, r * 0.75),
        max(11, r * 0.6),
        Colors.white,
        outline: true,
      );
    }
  }

  void _drawCrownSmall(Canvas canvas, Offset at, double w) {
    _drawCrown(canvas, at, w);
  }

  void _pop(Canvas canvas, Pop p) {
    final t = p.age / 1.1;
    final at = _p(p.pos) - Offset(0, _s * 0.15 * t + _s * 0.08);
    final grow = t < 0.15 ? t / 0.15 : 1.0;
    _text(
      canvas,
      p.text,
      at,
      _s * 0.1 * grow,
      p.color.withValues(alpha: 1 - t * t),
      outline: true,
    );
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at,
    double size,
    Color color, {
    bool outline = false,
  }) {
    if (size <= 1) return;
    TextPainter tp(Paint? stroke) => TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: stroke == null ? color : null,
          foreground: stroke,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    if (outline) {
      final o = tp(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(2, size * 0.16)
          ..strokeJoin = StrokeJoin.round
          ..color = kBonkInk.withValues(alpha: color.a),
      );
      o.paint(canvas, at - Offset(o.width / 2, o.height / 2));
    }
    final f = tp(null);
    f.paint(canvas, at - Offset(f.width / 2, f.height / 2));
  }

  @override
  bool shouldRepaint(BonkPainter old) => true;
}

class _Touch {
  final Offset start;
  final Duration at;
  Offset now;
  bool moved = false;
  _Touch(this.start, this.at) : now = start;
}
