import 'dart:math';
import 'dart:ui';

/// The rules and physics of Bonk Blobs, with no Flutter widgets, so tests can
/// play whole matches quickly.
///
/// Blobs walk about (walking never knocks anyone) and one tap makes a blob
/// DASH the way its arrow points: only dashing bonks people. When you stand
/// still your arrow spins round, when you walk it points where you go. Bonk
/// the other blobs off the island; the last blob standing wins the round, and
/// 3 rounds wins the match.
///
/// Distances are in "island units": the island starts with radius 1.

const String kBonkBlobsId = 'bonk_blobs';

enum BonkArena { pizza, ice, donut, volcano }

extension BonkArenaInfo on BonkArena {
  String get title => switch (this) {
    BonkArena.pizza => 'Pizza Island',
    BonkArena.ice => 'Slippy Ice',
    BonkArena.donut => 'Donut Hole',
    BonkArena.volcano => 'Volcano Run',
  };

  String get blurb => switch (this) {
    BonkArena.pizza => 'A giant pizza floating in tomato soup.',
    BonkArena.ice => 'Super slippy! You slide much further.',
    BonkArena.donut => "Don't fall down the hole in the middle!",
    BonkArena.volcano =>
      'The volcano erupts! Dodge the fireballs, and watch out when it '
          'COLLAPSES!',
  };

  String get emoji => switch (this) {
    BonkArena.pizza => '🍕',
    BonkArena.ice => '🧊',
    BonkArena.donut => '🍩',
    BonkArena.volcano => '🌋',
  };

  /// How quickly blobs slow down (bigger = stops sooner).
  double get friction => this == BonkArena.ice ? 1.7 : 2.4;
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

  /// Where the player is walking (length 0 to 1).
  Offset walk = Offset.zero;

  // Bot brain.
  double think = 0;
  double face = 0;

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
  final bool lava;
  double age = 0;
  Splash(this.pos, {this.lava = false});
}

/// A fireball from the volcano. It flies from the crater to [target].
class Fireball {
  final Offset target;
  final double launch;
  final double flight;
  final bool mega;
  Fireball(this.target, this.launch, {this.flight = 1.4, this.mega = false});

  double get lands => launch + flight;
}

/// Where a fireball landed: KABOOM.
class Boom {
  final Offset pos;
  final double size;
  double age = 0;
  Boom(this.pos, this.size);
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
  final List<Fireball> fireballs = [];
  final List<Boom> booms = [];
  double _nextPower = 5;

  // Volcano Run.
  double nextEruption = firstEruption;
  bool collapsed = false;

  /// Things the screen might want to play a sound for this frame.
  int bonksThisStep = 0;
  int splashesThisStep = 0;
  int boomsThisStep = 0;

  static const double spinSpeed = 3.0; // radians per second
  static const double dashSpeed = 1.75;
  static const double dashCooldown = 0.5;
  static const double shrinkStart = 14;
  static const double shrinkTime = 26;
  static const double minRadius = 0.42;
  static const double holeRadius = 0.24;
  static const double countdownTime = 2.4;
  static const double suddenDeath = 50;
  static const double walkSpeed = 0.7;
  static const double volcanoRadius = 0.2;
  static const double firstEruption = 7;
  static const double eruptionGap = 10;
  static const double collapseTime = 31;
  static const double rumbleTime = 1.8;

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
    fireballs.clear();
    booms.clear();
    nextEruption = firstEruption;
    collapsed = false;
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
        ..walk = Offset.zero
        ..think = rng.nextDouble() * 0.3;
      b.face = b.arrow;
    }
  }

  int get humansCount => blobs.where((b) => b.human).length;

  bool get humansAllOut =>
      blobs.any((b) => b.human) && !blobs.any((b) => b.human && b.alive);

  /// A player is walking ([dir] has length 0 to 1).
  void setWalk(int index, Offset dir) {
    if (index < 0 || index >= blobs.length) return;
    final d = dir.distance;
    blobs[index].walk = d > 1 ? dir / d : dir;
  }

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
    b.dashing = 0.35;
    b.cooldown = b.power == PowerKind.zoom ? 0.22 : dashCooldown;
  }

  /// Is this point on the island (not in the sea, not down a hole)?
  bool onLand(Offset p, [double margin = 0]) {
    final d = p.distance;
    if (d > islandRadius - margin) return false;
    final hole = holeNow;
    if (hole > 0 && d < hole + margin) return false;
    return true;
  }

  /// The hole in the middle: the donut's, or the lava pit left when the
  /// volcano collapses.
  double get holeNow => switch (arena) {
    BonkArena.donut => holeRadius * islandRadius.clamp(0.6, 1.0),
    BonkArena.volcano when collapsed => volcanoRadius + 0.02,
    _ => 0,
  };

  /// The volcano you can't walk through (until it collapses).
  double get volcanoNow =>
      arena == BonkArena.volcano && !collapsed ? volcanoRadius : 0;

  /// Somewhere nice to stand: on land, away from the edge and the middle.
  bool goodSpot(Offset p, double margin) =>
      onLand(p, margin) &&
      (volcanoNow == 0 || p.distance > volcanoNow + margin);

  /// The volcano is about to erupt (or collapse!).
  bool get rumbling =>
      arena == BonkArena.volcano &&
      phase == BonkPhase.playing &&
      ((!collapsed &&
              roundTime > collapseTime - rumbleTime - 0.4 &&
              roundTime < collapseTime) ||
          (nextEruption < collapseTime &&
              roundTime > nextEruption - rumbleTime &&
              roundTime < nextEruption));

  bool get collapseComing =>
      arena == BonkArena.volcano &&
      !collapsed &&
      roundTime > collapseTime - rumbleTime - 0.4;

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
    for (final b in booms) {
      b.age += dt;
    }
    booms.removeWhere((b) => b.age > 0.7);
    boomsThisStep = 0;

    switch (phase) {
      case BonkPhase.countdown:
        _spinArrows(dt);
        if (phaseTime >= countdownTime) {
          phase = BonkPhase.playing;
          phaseTime = 0;
        }
        return;
      case BonkPhase.roundOver:
        for (final b in blobs) {
          b.walk = Offset.zero;
        }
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
    final speedUp = (humansAllOut ? 2.5 : 1.0) * (collapsed ? 1.5 : 1.0);
    if (roundTime > shrinkStart && islandRadius > minRadius) {
      islandRadius = max(
        minRadius,
        islandRadius - (1 - minRadius) / shrinkTime * dt * speedUp,
      );
    }
    // Sudden death: a round that lasts too long keeps on shrinking.
    if (roundTime > suddenDeath) {
      islandRadius = max(0.05, islandRadius - 0.04 * dt * speedUp);
    }
    _bots(dt * speedUp);
    _spinArrows(dt);
    _volcano();
    _powerUps(dt);
    _walk(dt);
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
      if (phase == BonkPhase.playing && !b.human && b.onIsland) {
        // Bots turn towards where they want to face.
        final turn = switch (difficulty) {
          0 => 4.0,
          1 => 6.0,
          _ => 9.0,
        };
        var diff = (b.face - b.arrow) % (pi * 2);
        if (diff > pi) diff -= pi * 2;
        b.arrow += diff.clamp(-turn * dt, turn * dt);
      } else if (b.walk.distance > 0.2 && phase == BonkPhase.playing) {
        // Walking: the arrow points where you're going.
        b.arrow = atan2(b.walk.dy, b.walk.dx);
      } else {
        b.arrow += spinSpeed * b.spinDir * dt;
      }
    }
  }

  void _walk(double dt) {
    for (final b in blobs) {
      if (!b.onIsland || b.walk == Offset.zero) continue;
      final speed = walkSpeed * (b.power == PowerKind.burger ? 0.8 : 1);
      final next = b.pos + b.walk * speed * dt;
      // Walking can't take you off the edge (or down a hole): you stop at
      // the edge. Only bonks and fireballs knock you in.
      if (onLand(next, b.radius * 0.6) || !onLand(b.pos, b.radius * 0.6)) {
        b.pos = next;
      } else {
        // Slide along the edge instead of stopping dead.
        final d = b.pos.distance;
        if (d > 1e-6) {
          final n = b.pos / d;
          final along = b.walk - n * (b.walk.dx * n.dx + b.walk.dy * n.dy);
          final slide = b.pos + along * speed * dt;
          if (onLand(slide, b.radius * 0.6)) b.pos = slide;
        }
      }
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
          final lava = arena == BonkArena.volcano;
          splashes.add(Splash(b.pos, lava: lava));
          splashesThisStep++;
          pops.add(
            lava
                ? Pop('SIZZLE!', b.pos, const Color(0xFFFFAB00))
                : Pop('SPLOOSH!', b.pos, const Color(0xFF40C4FF)),
          );
        }
        continue;
      }
      b.vel = b.vel * exp(-k * dt);
      b.pos += b.vel * dt;
      // Bump off the side of the volcano.
      final v = volcanoNow;
      if (v > 0) {
        final d = b.pos.distance;
        final minD = v + b.radius;
        if (d < minD && d > 1e-6) {
          final n = b.pos / d;
          b.pos = n * minD;
          final into = b.vel.dx * n.dx + b.vel.dy * n.dy;
          if (into < 0) b.vel -= n * (into * 1.6);
        }
      }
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
    final overlap = minD - dist;
    // Fast blobs (dashing or flying from a bonk) hit. Walking never does.
    bool hits(Blob x) => x.dashing > 0 || x.vel.distance > 0.55;
    final hard = hits(a) || hits(b);
    if (!hard) {
      // Just walking into each other: whoever walks into the other one
      // stops, nobody gets pushed.
      final aInto = a.walk.dx * n.dx + a.walk.dy * n.dy > 0.1;
      final bInto = -(b.walk.dx * n.dx + b.walk.dy * n.dy) > 0.1;
      final aShare = aInto == bInto ? 0.5 : (aInto ? 1.0 : 0.0);
      a.pos -= n * (overlap * aShare);
      b.pos += n * (overlap * (1 - aShare));
      return;
    }
    // Push them apart.
    final total = a.mass + b.mass;
    a.pos -= n * (overlap * b.mass / total);
    b.pos += n * (overlap * a.mass / total);
    // Bounce: a bit extra bouncy, because it's funny.
    final rel = (b.vel - a.vel).dx * n.dx + (b.vel - a.vel).dy * n.dy;
    if (rel >= 0) return;
    // Two dashers crashing head-on bounce less (or both fly off).
    final bounce = a.dashing > 0 && b.dashing > 0 ? 1.0 : 1.35;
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
    powerUps.removeWhere((p) => p.age > 9 || !goodSpot(p.pos, 0.05));
    _nextPower -= dt;
    if (_nextPower <= 0 && powerUps.isEmpty) {
      _nextPower = 6 + rng.nextDouble() * 4;
      for (var tries = 0; tries < 20; tries++) {
        final a = rng.nextDouble() * pi * 2;
        final r = rng.nextDouble() * islandRadius * 0.65;
        final p = Offset(cos(a), sin(a)) * r;
        if (goodSpot(p, 0.12)) {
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

  // ------------------------------------------------------------- volcano

  void _volcano() {
    if (arena != BonkArena.volcano) return;
    final alive = blobs.where((b) => b.onIsland).toList();

    // A normal eruption.
    if (nextEruption < collapseTime && roundTime >= nextEruption) {
      final count = 5 + alive.length;
      for (var i = 0; i < count; i++) {
        _launch(roundTime + rng.nextDouble() * 2.2, alive, false);
      }
      pops.add(Pop('ERUPTION!', Offset.zero, const Color(0xFFFF6D00)));
      nextEruption += eruptionGap;
    }

    // THE BIG ONE: the whole volcano collapses into a lava pit.
    if (!collapsed && roundTime >= collapseTime) {
      collapsed = true;
      for (var i = 0; i < 22; i++) {
        _launch(roundTime + rng.nextDouble() * 3.5, alive, true);
      }
      booms.add(Boom(Offset.zero, 0.45));
      boomsThisStep++;
      // A shockwave shoves everyone outwards a little.
      for (final b in alive) {
        final d = b.pos.distance;
        if (d < 1e-6) continue;
        final push = (0.9 - d).clamp(0.0, 0.6) * 1.6;
        b.vel += b.pos / d * push / b.mass;
        b.squish = 1;
      }
    }

    // Fireballs landing.
    for (final f in List.of(fireballs)) {
      if (roundTime < f.lands) continue;
      fireballs.remove(f);
      final size = f.mega ? 0.2 : 0.16;
      booms.add(Boom(f.target, size));
      boomsThisStep++;
      for (final b in alive) {
        final to = b.pos - f.target;
        final d = to.distance;
        if (d > size + b.radius) continue;
        final away = d < 1e-6
            ? Offset(cos(rng.nextDouble() * 6.3), sin(rng.nextDouble() * 6.3))
            : to / d;
        b.vel += away * (f.mega ? 1.7 : 1.35) / b.mass;
        b.dashing = 0.2;
        b.squish = 1;
        pops.add(
          Pop(
            _ouchWords[rng.nextInt(_ouchWords.length)],
            b.pos,
            const Color(0xFFFF9100),
          ),
        );
      }
    }
  }

  static const _ouchWords = ['TOASTY!', 'OUCH!', 'HOT HOT!', 'YEOWCH!'];

  void _launch(double at, List<Blob> alive, bool mega) {
    Offset? target;
    for (var tries = 0; tries < 15 && target == null; tries++) {
      Offset p;
      if (alive.isNotEmpty && rng.nextDouble() < 0.5) {
        // Aimed near somebody...
        final who = alive[rng.nextInt(alive.length)];
        final a = rng.nextDouble() * pi * 2;
        p = who.pos + Offset(cos(a), sin(a)) * (0.05 + rng.nextDouble() * 0.2);
      } else {
        // ...or anywhere on the island.
        final a = rng.nextDouble() * pi * 2;
        p =
            Offset(cos(a), sin(a)) *
            (volcanoRadius + 0.08 + rng.nextDouble() * (islandRadius - 0.2));
      }
      if (onLand(p) && p.distance > volcanoRadius + 0.05) target = p;
    }
    if (target != null) {
      fireballs.add(Fireball(target, at, flight: mega ? 1.6 : 1.4, mega: mega));
    }
  }

  // ---------------------------------------------------------------- bots

  void _bots(double dt) {
    final speed = switch (difficulty) {
      0 => 0.55,
      1 => 0.75,
      _ => 0.9,
    };
    for (final b in blobs) {
      if (b.human || !b.onIsland) {
        if (!b.human) b.walk = Offset.zero;
        continue;
      }
      b.think -= dt;
      if (b.think > 0) continue;
      b.think = switch (difficulty) {
        0 => 0.15 + rng.nextDouble() * 0.25,
        1 => 0.08 + rng.nextDouble() * 0.1,
        _ => 0.04,
      };
      final target = _botTarget(b);
      b.walk = _botWalk(b, target) * speed;
      // Face the target when close, otherwise face where we walk.
      if (target != null && (target.pos - b.pos).distance < 0.8) {
        final to = target.pos - b.pos;
        b.face = atan2(to.dy, to.dx);
      } else if (b.walk.distance > 0.05) {
        b.face = atan2(b.walk.dy, b.walk.dx);
      }
      if (b.cooldown <= 0 && _botDash(b, target)) _dash(b);
    }
  }

  Blob? _botTarget(Blob b) {
    Blob? best;
    var bestScore = -1e9;
    for (final o in blobs) {
      if (o == b || !o.onIsland) continue;
      final d = (o.pos - b.pos).distance;
      // Prefer close blobs that are near the edge.
      final edgeness = o.pos.distance / islandRadius;
      final score = edgeness * 0.8 - d + (o.human ? 0.05 : 0);
      if (score > bestScore) {
        bestScore = score;
        best = o;
      }
    }
    return best;
  }

  /// The middle of the land near [p]: where it's safest to stand.
  Offset _safePoint(Offset p) {
    final inner = max(holeNow, volcanoNow);
    final d = p.distance;
    if (inner == 0) return Offset.zero;
    final dir = d < 1e-6 ? const Offset(1, 0) : p / d;
    return dir * ((inner + islandRadius) / 2);
  }

  Offset _unit(Offset v) {
    final d = v.distance;
    return d < 1e-6 ? Offset.zero : v / d;
  }

  Offset _botWalk(Blob b, Blob? target) {
    // Dodge fireballs that are about to land near us.
    final notice = switch (difficulty) {
      0 => 0.6,
      1 => 1.0,
      _ => 1.4,
    };
    Offset dodge = Offset.zero;
    for (final f in fireballs) {
      final left = f.lands - roundTime;
      if (left < 0 || left > notice || roundTime < f.launch) continue;
      final away = b.pos - f.target;
      final d = away.distance;
      final danger = (f.mega ? 0.2 : 0.16) + b.radius + 0.06;
      if (d < danger) dodge += _unit(away) * (danger - d + 0.05);
    }
    if (dodge != Offset.zero) {
      // Don't dodge into the sea.
      final step = _unit(dodge);
      if (goodSpot(b.pos + step * 0.2, 0.08)) return step;
      return _unit(_unit(dodge) + _unit(_safePoint(b.pos) - b.pos));
    }

    // Near the edge (or the hole)? Walk back to safety.
    if (!goodSpot(b.pos, 0.2)) {
      return _unit(_safePoint(b.pos) - b.pos);
    }

    if (target == null) return Offset.zero;
    final to = target.pos - b.pos;
    final d = to.distance;
    // Get close enough to dash, but don't walk off chasing them.
    if (d < 0.3) return Offset.zero;
    var dir = _unit(to);
    // Wobble around the volcano rather than into it.
    if (volcanoNow > 0 && !goodSpot(b.pos + dir * 0.2, 0.05)) {
      dir = _unit(
        Offset(-b.pos.dy, b.pos.dx) *
                (dir.dx * -b.pos.dy + dir.dy * b.pos.dx >= 0 ? 1 : -1) +
            dir * 0.2,
      );
    }
    if (!goodSpot(b.pos + dir * 0.2, 0.1)) {
      return _unit(dir + _unit(_safePoint(b.pos) - b.pos) * 1.5) * 0.5;
    }
    // Easy bots wander about a bit.
    if (difficulty == 0) {
      final a = rng.nextDouble() * pi * 2;
      dir = _unit(dir + Offset(cos(a), sin(a)) * 0.6);
    }
    return dir;
  }

  /// Where a dash in [dir] would roughly stop.
  Offset _dashStop(Blob b, Offset dir) {
    final speed = dashSpeed * (b.power == PowerKind.zoom ? 1.25 : 1);
    final v = b.vel + dir * speed;
    return b.pos + v / arena.friction;
  }

  bool _botDash(Blob b, Blob? target) {
    if (target == null || target.dashing > 0) return false;
    // Don't all go at exactly the same moment.
    if (rng.nextDouble() < 0.35) return false;
    // Easy bots sometimes just dash for fun (and sometimes fall off).
    if (difficulty == 0 && rng.nextDouble() < 0.01) return true;
    final to = target.pos - b.pos;
    if (to.distance > 0.5) return false;
    final tolerance = switch (difficulty) {
      0 => 0.5,
      1 => 0.32,
      _ => 0.2,
    };
    final want = atan2(to.dy, to.dx);
    var diff = (want - b.arrow) % (pi * 2);
    if (diff > pi) diff -= pi * 2;
    if (diff.abs() > tolerance) return false;
    final safeMargin = switch (difficulty) {
      0 => 0.0,
      1 => 0.08,
      _ => 0.14,
    };
    // After bonking we'd carry on a bit: only go if that's safe, or if the
    // target is right there (we'll stop when we hit them).
    return onLand(_dashStop(b, b.aim), safeMargin) || to.distance < 0.32;
  }
}
