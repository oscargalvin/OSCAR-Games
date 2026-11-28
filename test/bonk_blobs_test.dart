import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:oscar_games/games/bonk_blobs/bonk_world.dart';

/// Plays a whole match with bots only (humans that never tap fall in
/// sooner or later) and checks somebody wins.
BonkWorld _playMatch(
  BonkArena arena,
  int difficulty,
  int seed, {
  int humans = 0,
  int bots = 4,
}) {
  final w = BonkWorld(
    humans: humans,
    bots: bots,
    arena: arena,
    difficulty: difficulty,
    seed: seed,
  );
  var t = 0.0;
  while (w.phase != BonkPhase.matchOver && t < 900) {
    w.step(1 / 60);
    t += 1 / 60;
  }
  return w;
}

void main() {
  for (final arena in BonkArena.values) {
    for (var d = 0; d < 3; d++) {
      test('bots finish a match on ${arena.name}, difficulty $d', () {
        final w = _playMatch(arena, d, 7 + d);
        expect(w.phase, BonkPhase.matchOver);
        expect(w.matchWinner, isNotNull);
        expect(w.matchWinner!.wins, 3);
        // Rounds shouldn't drag on forever.
        expect(w.round, lessThan(12));
      });
    }
  }

  test('a tap dashes the way the arrow points', () {
    final w = BonkWorld(humans: 1, bots: 1, seed: 1);
    while (w.phase == BonkPhase.countdown) {
      w.step(1 / 60);
    }
    final b = w.blobs[0];
    final aim = b.aim;
    w.tap(0);
    expect(b.vel.dx * aim.dx + b.vel.dy * aim.dy, greaterThan(1));
    // Cooldown: a second tap straight away does nothing.
    final v = b.vel;
    w.tap(0);
    expect(b.vel, v);
  });

  test('walking into someone never knocks them', () {
    final w = BonkWorld(humans: 2, bots: 0, seed: 1);
    while (w.phase == BonkPhase.countdown) {
      w.step(1 / 60);
    }
    final a = w.blobs[0], b = w.blobs[1];
    a.pos = const Offset(-0.3, 0);
    b.pos = const Offset(0, 0);
    w.setWalk(0, const Offset(1, 0));
    for (var i = 0; i < 120; i++) {
      w.step(1 / 60);
    }
    expect(b.pos.dx, closeTo(0, 0.01));
    expect(b.vel.distance, lessThan(0.01));
    expect(a.pos.dx, lessThan(-0.15));
  });

  test('the volcano erupts and collapses', () {
    var booms = 0;
    var collapsed = false;
    for (var seed = 0; seed < 5 && !collapsed; seed++) {
      final w = BonkWorld(
        humans: 0,
        bots: 4,
        difficulty: 2,
        arena: BonkArena.volcano,
        seed: seed,
      );
      while (w.phase != BonkPhase.matchOver) {
        w.step(1 / 60);
        booms += w.boomsThisStep;
        collapsed |= w.collapsed;
      }
    }
    expect(booms, greaterThan(10));
    expect(collapsed, isTrue);
  });

  test('a still human gets bonked off eventually', () {
    final w = _playMatch(BonkArena.pizza, 2, 3, humans: 1, bots: 2);
    expect(w.phase, BonkPhase.matchOver);
    expect(w.matchWinner!.human, isFalse);
  });

  test('round timing: how long rounds last', () {
    final w = BonkWorld(humans: 0, bots: 4, difficulty: 1, seed: 5);
    final lengths = <double>[];
    var last = w.round;
    while (w.phase != BonkPhase.matchOver) {
      w.step(1 / 60);
      if (w.phase == BonkPhase.roundOver && w.phaseTime < 1 / 59) {
        lengths.add(w.roundTime);
      }
      if (w.round != last) last = w.round;
    }
    // ignore: avoid_print
    print(
      'round lengths: ${lengths.map((l) => l.toStringAsFixed(1)).join(', ')}',
    );
    for (final l in lengths) {
      expect(l, lessThan(60));
    }
  });
}
