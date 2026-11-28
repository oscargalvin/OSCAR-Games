import 'dart:math';
import 'dart:ui';

/// The rules and physics of Bonk Blobs, with no Flutter widgets, so tests can
/// play whole matches quickly.
///
/// Every blob has an arrow that keeps spinning round it. One tap makes the
/// blob dash the way its arrow points. Bonk the other blobs off the island;
/// the last blob standing wins the round, and 3 rounds wins the match.
///
/// Distances are in "island units": the island starts with radius 1.

const String kBonkBlobsId = 'bonk_blobs';

enum BonkArena { pizza, ice, donut }

extension BonkArenaInfo on BonkArena {
  String get title => switch (this) {
    BonkArena.pizza => 'Pizza Island',
    BonkArena.ice => 'Slippy Ice',
    BonkArena.donut => 'Donut Hole',
  };

  String get blurb => switch (this) {
    BonkArena.pizza => 'A giant pizza floating in tomato soup.',
    BonkArena.ice => 'Super slippy! You slide much further.',
    BonkArena.donut => "Don't fall down the hole in the middle!",
  };

  String get emoji => switch (this) {
    BonkArena.pizza => '🍕',
    BonkArena.ice => '🧊',
    BonkArena.donut => '🍩',
  };

  /// How quickly blobs slow down (bigger = stops sooner).
  double get friction => this == BonkArena.ice ? 1.3 : 2.4;
}

enum PowerKind { burger, zoom, chilli }

extension PowerKindInfo on PowerKind {
  String get emoji => switch (this) {
    PowerKind.burger => '🍔',
    PowerKind.zoom => '⚡',
    PowerKind.chilli => '🌶️',
  };

  String get shout => switch (this) {
    PowerKind.burger => 'BIG BLOB!',
    PowerKind.zoom => 'ZOOM ZOOM!',
    PowerKind.chilli => 'SPICY BONK!',
  };
}

class BlobLook {
  final String name;
  final Color color;
  final Color dark;
  const BlobLook(this.name, this.color, this.dark);
}

const List<BlobLook> kBlobLooks = [
  BlobLook('Red', Color(0xFFFF5252), Color(0xFFB71C1C)),
  BlobLook('Blue', Color(0xFF448AFF), Color(0xFF0D47A1)),
  BlobLook('Green', Color(0xFF69F0AE), Color(0xFF1B8E4B)),
  BlobLook('Yellow', Color(0xFFFFD740), Color(0xFFC79100)),
  BlobLook('Purple', Color(0xFFB388FF), Color(0xFF5E35B1)),
  BlobLook('Orange', Color(0xFFFFAB40), Color(0xFFE65100)),
];

const List<String> kBotNames = [
  'Wobbles',
  'Mr Bloop',
  'Jellybean',
  'Squish',
  'Gloopy',
  'Pudding',
];

class Blob {
  final int index;
  final bool human;
  final String name;
  final BlobLook look;

  Offset pos = Offset.zero;
  Offset vel = Offset.zero;
  double arrow = 0;

  /// +1 spins anticlockwise, -1 clockwise.
  double spinDir = 1;
  double cooldown = 0;

  /// Time left of the current dash (a dashing blob bonks harder).
  double dashing = 0;
  bool alive = true;

  /// Counts up after the blob slides off the edge, until it splashes.
  double falling = -1;
  int wins = 0;

  PowerKind? power;
  double powerTime = 0;
  bool spicyReady = false;

  /// Little squash wobble after a bonk.
  double squish = 0;

  // Bot brain.
  double think = 0;
  double idle = 0;

  Blob({
    required this.index,
    required this.human,
    required this.name,
    required this.look,
  });

  double get radius => power == PowerKind.burger ? 0.14 : 0.095;
  double get mass => power == PowerKind.burger ? 2.6 : 1.0;
  bool get onIsland => alive && falling < 0;
  Offset get aim => Offset(cos(arrow), sin(arrow));
}

class PowerUp {
  final PowerKind kind;
  final Offset pos;
  double age = 0;
  PowerUp(this.kind, this.pos);
}

/// A word that pops up on the island, like BONK! or SPLOOSH!
class Pop {
  final String text;
  final Offset pos;
  final Color color;
  double age = 0;
  Pop(this.text, this.pos, this.color);
}

class Splash {
  final Offset pos;
  double age = 0;
  Splash(this.pos);
}

enum BonkPhase { countdown, playing, roundOver, matchOver }

class BonkWorld {
  final BonkArena arena;

  /// 0 easy, 1 medium, 2 hard: how clever the bots are.
  final int difficulty;
  final int winsNeeded;
  final List<Blob> blobs = [];
  final Random rng;

  BonkPhase phase = BonkPhase.countdown;
  double phaseTime = 0;
  double roundTime = 0;
  int round = 0;
  double islandRadius = 1;
  Blob? roundWinner;
  Blob? matchWinner;

  final List<PowerUp> powerUps = [];
  final List<Pop> pops = [];
  final List<Splash> splashes = [];
  double _nextPower = 5;

  /// Things the screen might want to play a sound for this frame.
  int bonksThisStep = 0;
  int splashesThisStep = 0;

  static const double spinSpeed = 3.0; // radians per second
  static const double dashSpeed = 1.75;
  static const double dashCooldown = 0.5;
  static const double shrinkStart = 14;
  static const double shrinkTime = 26;
  static const double minRadius = 0.42;
  static const double holeRadius = 0.24;
  static const double countdownTime = 2.4;
  static const double suddenDeath = 50;

  BonkWorld({
    required int humans,
    required int bots,
    this.arena = BonkArena.pizza,
    this.difficulty = 1,
    this.winsNeeded = 3,
    int? seed,
  }) : rng = Random(seed) {
    final total = (humans + bots).clamp(2, kBlobLooks.length);
    for (var i = 0; i < total; i++) {
      final human = i < humans;
      blobs.add(
        Blob(
          index: i,
          human: human,
          name: human
              ? (humans == 1 ? 'You' : 'Player ${i + 1}')
              : kBotNames[(i - humans) % kBotNames.length],
          look: kBlobLooks[i],
        ),
      );
    }
    startRound();
  }

  /// Distance from the middle where blobs start.
  double get _startRing => arena == BonkArena.donut ? 0.62 : 0.6;

  void startRound() {
    round++;
    phase = BonkPhase.countdown;
    phaseTime = 0;
    roundTime = 0;
    islandRadius = 1;
    roundWinner = null;
    powerUps.clear();
    pops.clear();
    splashes.clear();
    _nextPower = 5 + rng.nextDouble() * 3;
    final n = blobs.length;
    final turn = rng.nextDouble() * pi * 2;
    for (final b in blobs) {
      final a = turn + b.index * pi * 2 / n;
      b
        ..pos = Offset(cos(a), sin(a)) * _startRing
        ..vel = Offset.zero
        ..arrow = rng.nextDouble() * pi * 2
        ..spinDir = rng.nextBool() ? 1 : -1
        ..cooldown = 0
        ..dashing = 0
        ..alive = true
        ..falling = -1
        ..power = null
        ..powerTime = 0
        ..spicyReady = false
        ..squish = 0
        ..think = rng.nextDouble() * 0.3
        ..idle = 0;
    }
  }

  int get humansCount => blobs.where((b) => b.human).length;

  bool get humansAllOut =>
      blobs.any((b) => b.human) && !blobs.any((b) => b.human && b.alive);

  /// A player tapped their button.
  void tap(int index) {
    if (index < 0 || index >= blobs.length) return;
    _dash(blobs[index]);
  }

  void _dash(Blob b) {
    if (phase != BonkPhase.playing || !b.onIsland || b.cooldown > 0) return;
    var speed = dashSpeed;
    if (b.power == PowerKind.zoom) speed *= 1.25;
    if (b.spicyReady) {
      speed *= 1.6;
      b.spicyReady = false;
      b.power = null;
      pops.add(Pop('🔥', b.pos, const Color(0xFFFF6D00)));
    }
    b.vel = b.aim * speed;
    b.idle = 0;
    b.dashing = 0.35;
    b.cooldown = b.power == PowerKind.zoom ? 0.22 : dashCooldown;
  }

  /// Is this point on the island (not in the sea, not in the donut hole)?
  bool onLand(Offset p, [double margin = 0]) {
    final d = p.distance;
    if (d > islandRadius - margin) return false;
    if (arena == BonkArena.donut && d < holeNow + margin) return false;
    return true;
  }

  double get holeNow => holeRadius * (islandRadius / 1.0).clamp(0.6, 1.0);

  void step(double dt) {
    bonksThisStep = 0;
    splashesThisStep = 0;
    phaseTime += dt;
    for (final p in pops) {
      p.age += dt;
    }
    pops.removeWhere((p) => p.age > 1.1);
    for (final s in splashes) {
      s.age += dt;
    }
    splashes.removeWhere((s) => s.age > 0.9);

    switch (phase) {
      case BonkPhase.countdown:
        _spinArrows(dt);
        if (phaseTime >= countdownTime) {
          phase = BonkPhase.playing;
          phaseTime = 0;
        }
        return;
      case BonkPhase.roundOver:
        _physics(dt);
        if (phaseTime >= 2.6) {
          if (matchWinner != null) {
            phase = BonkPhase.matchOver;
            phaseTime = 0;
          } else {
            startRound();
          }
        }
        return;
      case BonkPhase.matchOver:
        return;
      case BonkPhase.playing:
        break;
    }

    roundTime += dt;
    // Once every person is out, hurry the bots along.
    final speedUp = humansAllOut ? 2.5 : 1.0;
    if (roundTime > shrinkStart) {
      islandRadius = max(
        minRadius,
        islandRadius - (1 - minRadius) / shrinkTime * dt * speedUp,
      );
    }
    // Sudden death: a round that lasts too long keeps on shrinking.
    if (roundTime > suddenDeath) {
      islandRadius = max(0.05, islandRadius - 0.02 * dt * speedUp);
    }
    _spinArrows(dt);
    _bots(dt * speedUp);
    _powerUps(dt);
    _physics(dt);

    final left = blobs.where((b) => b.alive).toList();
    if (left.length <= 1) {
      phase = BonkPhase.roundOver;
      phaseTime = 0;
      roundWinner = left.isEmpty ? null : left.first;
      if (roundWinner != null) {
        roundWinner!.wins++;
        if (roundWinner!.wins >= winsNeeded) matchWinner = roundWinner;
      }
    }
  }

  void _spinArrows(double dt) {
    for (final b in blobs) {
      b.arrow += spinSpeed * b.spinDir * dt;
    }
  }

  void _physics(double dt) {
    final k = arena.friction;
    for (final b in blobs) {
      if (!b.alive) continue;
      b.cooldown = max(0, b.cooldown - dt);
      b.dashing = max(0, b.dashing - dt);
      b.squish = max(0, b.squish - dt * 3);
      if (b.power != null && !b.spicyReady) {
        b.powerTime -= dt;
        if (b.powerTime <= 0) b.power = null;
      }
      if (b.falling >= 0) {
        b.falling += dt;
        b.vel = b.vel * exp(-1.5 * dt);
        b.pos += b.vel * dt;
        if (b.falling > 0.7) {
          b.alive = false;
          splashes.add(Splash(b.pos));
          splashesThisStep++;
          pops.add(Pop('SPLOOSH!', b.pos, const Color(0xFF40C4FF)));
        }
        continue;
      }
      b.vel = b.vel * exp(-k * dt);
      b.pos += b.vel * dt;
    }

    // Bonks between blobs.
    final live = blobs.where((b) => b.onIsland).toList();
    for (var i = 0; i < live.length; i++) {
      for (var j = i + 1; j < live.length; j++) {
        _collide(live[i], live[j]);
      }
    }

    // Off the edge?
    if (phase == BonkPhase.playing || phase == BonkPhase.roundOver) {
      for (final b in blobs) {
        if (b.onIsland && !onLand(b.pos)) {
          b.falling = 0;
          b.power = null;
          b.spicyReady = false;
          if (phase == BonkPhase.playing) {
            pops.add(
              Pop(
                _byeWords[rng.nextInt(_byeWords.length)],
                b.pos,
                const Color(0xFFFFFFFF),
              ),
            );
          }
        }
      }
    }
  }

  static const _byeWords = ['Byeee!', 'Noooo!', 'Wheee!', 'Uh oh!', 'Help!'];

  void _collide(Blob a, Blob b) {
    final delta = b.pos - a.pos;
    final dist = delta.distance;
    final minD = a.radius + b.radius;
    if (dist >= minD || dist == 0) return;
    final n = delta / dist;
    // Push them apart.
    final overlap = minD - dist;
    final total = a.mass + b.mass;
    a.pos -= n * (overlap * b.mass / total);
    b.pos += n * (overlap * a.mass / total);
    // Bounce: a bit extra bouncy, because it's funny.
    final rel = (b.vel - a.vel).dx * n.dx + (b.vel - a.vel).dy * n.dy;
    if (rel >= 0) return;
    final hard = a.dashing > 0 || b.dashing > 0;
    final bounce = hard ? 1.35 : 1.0;
    final j = -(1 + bounce) * rel / (1 / a.mass + 1 / b.mass);
    a.vel -= n * (j / a.mass);
    b.vel += n * (j / b.mass);
    final fresh = a.squish < 0.5 && b.squish < 0.5;
    a.squish = 1;
    b.squish = 1;
    if (hard && fresh && -rel > 0.6) {
      bonksThisStep++;
      pops.add(
        Pop(
          _bonkWords[rng.nextInt(_bonkWords.length)],
          (a.pos + b.pos) / 2,
          const Color(0xFFFFEB3B),
        ),
      );
    }
  }

  static const _bonkWords = ['BONK!', 'BOING!', 'SPLAT!', 'WHAM!', 'BOP!'];

  void _powerUps(double dt) {
    for (final p in powerUps) {
      p.age += dt;
    }
    powerUps.removeWhere((p) => p.age > 9 || !onLand(p.pos, 0.05));
    _nextPower -= dt;
    if (_nextPower <= 0 && powerUps.isEmpty) {
      _nextPower = 6 + rng.nextDouble() * 4;
      for (var tries = 0; tries < 20; tries++) {
        final a = rng.nextDouble() * pi * 2;
        final r = rng.nextDouble() * islandRadius * 0.65;
        final p = Offset(cos(a), sin(a)) * r;
        if (onLand(p, 0.12)) {
          powerUps.add(
            PowerUp(PowerKind.values[rng.nextInt(PowerKind.values.length)], p),
          );
          break;
        }
      }
    }
    for (final p in List.of(powerUps)) {
      for (final b in blobs) {
        if (!b.onIsland) continue;
        if ((b.pos - p.pos).distance < b.radius + 0.06) {
          powerUps.remove(p);
          b.power = p.kind;
          b.powerTime = 6;
          b.spicyReady = p.kind == PowerKind.chilli;
          pops.add(Pop(p.kind.shout, b.pos, b.look.color));
          break;
        }
      }
    }
  }

  // ---------------------------------------------------------------- bots

  void _bots(double dt) {
    for (final b in blobs) {
      if (b.human || !b.onIsland || b.cooldown > 0) continue;
      b.idle += dt;
      b.think -= dt;
      if (b.think > 0) continue;
      b.think = switch (difficulty) {
        0 => 0.12 + rng.nextDouble() * 0.25,
        1 => 0.06 + rng.nextDouble() * 0.1,
        _ => 0.03,
      };
      final choice = _botChoice(b);
      if (choice) _dash(b);
    }
  }

  /// Where a dash in [dir] would roughly stop.
  Offset _dashStop(Blob b, Offset dir) {
    final speed = dashSpeed * (b.power == PowerKind.zoom ? 1.25 : 1);
    final v = b.vel + dir * speed;
    return b.pos + v / arena.friction;
  }

  bool _botChoice(Blob b) {
    final dir = b.aim;
    final tolerance = switch (difficulty) {
      0 => 0.55,
      1 => 0.35,
      _ => 0.22,
    };

    // Easy bots sometimes just dash for fun (and sometimes fall off).
    if (difficulty == 0 && rng.nextDouble() < 0.03) return true;

    final stop = _dashStop(b, dir);
    final safeMargin = switch (difficulty) {
      0 => 0.0,
      1 => 0.1,
      _ => 0.16,
    };
    final safe = onLand(stop, safeMargin);

    // In danger near the edge (or the hole)? Dash back to safety.
    final ahead = b.pos + b.vel / arena.friction;
    if (!onLand(ahead, 0.05) || !onLand(b.pos, 0.18)) {
      if (safe) return true;
      // Head back towards the middle of the land.
      final d = b.pos.distance;
      if (d < 1e-6) return false;
      final inward = arena == BonkArena.donut && d < holeNow + 0.2
          ? b.pos / d
          : -b.pos / d;
      return dir.dx * inward.dx + dir.dy * inward.dy > 0.85;
    }

    // Bored? Have a wander somewhere safe.
    if (b.idle > 2.5 && safe) return true;

    // Look for someone to bonk.
    Blob? best;
    var bestScore = -1e9;
    for (final o in blobs) {
      if (o == b || !o.onIsland) continue;
      final to = o.pos - b.pos;
      final d = to.distance;
      if (d > 1.4) continue;
      // Prefer close blobs that are near the edge.
      final edgeness = o.pos.distance / islandRadius;
      final score = edgeness * 1.2 - d + (o.human ? 0.05 : 0);
      if (score > bestScore) {
        bestScore = score;
        best = o;
      }
    }
    if (best == null) return false;
    final to = best.pos - b.pos;
    final want = atan2(to.dy, to.dx);
    var diff = (want - b.arrow) % (pi * 2);
    if (diff > pi) diff -= pi * 2;
    if (diff.abs() > tolerance) return false;
    // After bonking we'd carry on a bit: only go if that's safe, or if the
    // target is right there (we'll stop when we hit them).
    final reach = arena == BonkArena.ice ? 0.7 : 0.5;
    return safe || to.distance < reach;
  }
}
