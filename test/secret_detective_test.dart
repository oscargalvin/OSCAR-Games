import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oscar_games/games/secret_detective/detective_3d.dart';
import 'package:oscar_games/games/secret_detective/detective_case.dart';
import 'package:oscar_games/games/secret_detective/detective_chat.dart';
import 'package:oscar_games/games/secret_detective/detective_game.dart';
import 'package:oscar_games/games/secret_detective/detective_puzzles.dart';
import 'package:oscar_games/games/secret_detective/detective_style.dart';
import 'package:oscar_games/services/save_service.dart';
import 'package:oscar_games/services/sound_service.dart';

Iterable<DetectiveCase> _cases(int n) sync* {
  for (var d = 0; d < 3; d++) {
    for (var i = 0; i < n; i++) {
      yield DetectiveCase.make(
        place: kPlaces[i % 3],
        difficulty: d,
        seed: i * 7 + d,
      );
    }
  }
}

void main() {
  setUpAll(() {
    if (!SoundService.instance.isMuted) SoundService.instance.toggleMute();
  });

  test('every mystery can be solved from its real clues', () {
    for (final g in _cases(400)) {
      final clues = [for (final s in g.spots) s.find].whereType<Clue>();
      final real = clues.where((c) => !c.trick);
      expect(DetectiveCase.fitting(g.people, real), [g.thief]);
      expect(clues.where((c) => c.trick).length, g.difficulty == 2 ? 2 : 1);
      for (final c in clues) {
        expect(g.thief.traits[c.trait] == c.value, !c.trick);
      }
      // Locked boxes only hold good things.
      for (final s in g.spots.where((s) => s.puzzle != null)) {
        expect(s.find is Proof || (s.find is Clue && !(s.find! as Clue).trick), true);
      }
      final proof = g.spots.map((s) => s.find).whereType<Proof>();
      expect(proof.any((p) => p.innocent == g.thief.who), false);
    }
  });

  test('everybody has one secret, and nobody is squashed in a room', () {
    for (final g in _cases(200)) {
      final items = g.spots.map((s) => s.find).whereType<SecretItem>();
      expect({for (final i in items) i.owner}, {for (final p in g.people) p.who});
      expect(items.length, g.people.length);
      // 4, 6 or 10 people, with a room each.
      final size = [4, 6, 10][g.difficulty];
      expect(g.people.length, size);
      expect(g.roomIds.toSet().length, size);
      for (var r = 0; r < size; r++) {
        expect(g.inRoom(r).length, 1);
        expect(g.spotsIn(r).length, greaterThan(4));
      }
    }
  });

  test('fibbers clash with somebody honest, and tips are fair', () {
    for (final g in _cases(300)) {
      final honest = g.people.where((p) => !p.liar);
      for (final p in g.people) {
        final v = g.thief.traits[p.tip.$1];
        if (p.liar) {
          expect(honest.where((h) => h.claimRoom == p.claimRoom).length, 1);
          expect(p.trueRoom == p.claimRoom, false);
          // The friend they say they were with was somewhere else.
          final friend = g.people.firstWhere((o) => o.who == p.with8.single);
          expect(friend.liar, false);
          expect(friend.claim8 == p.claim8, false);
          expect(p.true8 == p.claim8, false);
          expect(v, p.tip.$2);
        } else {
          expect(p.trueRoom, p.claimRoom);
          expect(p.true8, p.claim8);
          expect(p.with8, isNotEmpty);
          for (final f in p.with8) {
            final friend = g.people.firstWhere((o) => o.who == f);
            expect(friend.claim8, p.claim8);
            expect(friend.with8, contains(p.who));
          }
          expect(v == p.tip.$2, false);
        }
        expect(g.thief.traits[p.trueTip.$1] == p.trueTip.$2, false);
      }
      expect(g.thief.liar, true);
    }
  });

  test('there is time to search and ask everything on the way round', () {
    for (final g in _cases(200)) {
      for (var r = 0; r < g.roomCount; r++) {
        g.goTo(r);
        for (final s in g.spotsIn(r)) {
          // On Easy you can see which places are worth a look.
          if (g.difficulty > 0 || s.find != null) g.search(s);
        }
        for (final p in g.inRoom(r)) {
          for (final q in Question.values) {
            g.ask(p, q);
          }
        }
      }
      for (final c in g.clues) {
        g.test(c);
      }
      expect(g.result, CaseResult.playing, reason: 'level ${g.difficulty}');
      expect(g.minutesLeft, greaterThan(10));
      final fit = DetectiveCase.fitting(g.people, g.clues.where((c) => !c.trick));
      expect(g.accuse(fit.single), true);
      expect(g.stars, greaterThan(0));
    }
  });

  test('lies, secrets and wrong guesses', () {
    final g = DetectiveCase.make(place: kPlaces[0], difficulty: 1, seed: 3);
    final honest = g.people.firstWhere((p) => !p.liar);
    final fibber = g.people.firstWhere((p) => p.liar && !p.thief);
    g.ask(fibber, Question.at9);
    final before = g.time;
    expect(g.callLie(fibber, Question.at9), true);
    expect(g.time, before);
    expect(g.callLie(honest, Question.at9), false);
    expect(g.time, before + kWrongLieCost);
    expect(g.show(honest, SecretItem(fibber.who)), false);
    expect(g.show(fibber, SecretItem(fibber.who)), true);
    expect(fibber.crossedOff, true);
    expect(fibber.lyingAbout(Question.at9), false);
    expect(g.show(g.thief, SecretItem(g.thief.who)), true);
    expect(g.thief.crossedOff, false);
    final other = DetectiveCase.make(place: kPlaces[0], seed: 3);
    expect(other.accuse(other.people.firstWhere((p) => !p.thief)), false);
    expect(other.result, CaseResult.wrong);
    expect(other.stars, 0);
    g.spend(1000);
    expect(g.result, CaseResult.escaped);
    expect(DetectiveCase.clock(g.time), '12:00 midnight');
  });

  test('every room has its furniture and every suspect a look', () {
    for (final p in kPlaces) {
      expect(kRoomLooks[p.id]!.length, p.rooms.length);
      for (final r in kRoomLooks[p.id]!) {
        expect(r.props.length, kPropSpots.length);
      }
    }
    for (final s in kSuspects) {
      expect(lookOf(s).hair, kTraitColours[s.hair]);
    }
  });

  group('puzzles', () {
    Future<List<int>> open(WidgetTester t, PuzzleKind k, int seed) async {
      final log = [0, 0];
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetectivePuzzle(
                kind: k,
                seed: seed,
                onSolved: () => log[0]++,
                onWrong: () => log[1]++,
                onClose: () {},
              ),
            ),
          ),
        ),
      );
      return log;
    }

    testWidgets('the safe opens with the right numbers', (t) async {
      final log = await open(t, PuzzleKind.safe, 5);
      Future<void> press(int n) async {
        await t.tap(find.byKey(Key('safe_$n')));
        await t.pump();
      }

      final code = [for (final r in safeRiddles(5)) r.$2];
      for (final n in code) {
        await press((n + 1) % 10);
      }
      expect(log, [0, 1]);
      for (final n in code) {
        await press(n);
      }
      expect(log, [1, 1]);
    });

    testWidgets('the code can be read for every word', (t) async {
      for (var seed = 0; seed < 25; seed++) {
        await t.pumpWidget(const SizedBox());
        final log = await open(t, PuzzleKind.code, seed);
        for (final l in codeWord(seed).split('')) {
          await t.tap(find.byKey(Key('code_$l')));
          await t.pump();
        }
        expect(log, [1, 0]);
      }
    });

    testWidgets('the picture can be mended', (t) async {
      final log = await open(t, PuzzleKind.picture, 2);
      final st = t.state<PicturePuzzleState>(find.byType(PicturePuzzle));
      for (var i = 0; i < 9; i++) {
        if (st.order[i] == i) continue;
        await t.tap(find.byKey(Key('piece_$i')));
        await t.pump();
        await t.tap(find.byKey(Key('piece_${st.order.indexOf(i)}')));
        await t.pump();
      }
      expect(log, [1, 0]);
    });

    testWidgets('only one finger fits', (t) async {
      final log = await open(t, PuzzleKind.fingerprint, 4);
      final a = printAnswer(4);
      await t.tap(find.byKey(Key('print_${(a + 1) % 4}')));
      await t.pump();
      await t.tap(find.byKey(Key('print_$a')));
      expect(log, [1, 1]);
    });
  });

  testWidgets('a whole case: talk, accuse and arrest', (t) async {
    SharedPreferences.setMockInitialValues({});
    await SaveService.instance.init();
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(home: DetectiveGameScreen(place: kPlaces[0], seed: 11)),
    );
    Future<void> wait([int n = 20]) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> tap(String key) async {
      final f = find.byKey(Key(key));
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await wait(4);
    }

    await wait(4);
    await tap('start');
    final st = t.state<DetectiveGameState>(find.byType(DetectiveGameScreen));

    // Go to a room with somebody in it and tap on them.
    final p = st.game.people.first;
    if (p.room != 0) {
      await tap('map');
      await tap('goto_${p.room}');
    }
    await wait();
    final at = st.scene().project(st.personPoint(p))!;
    await t.tapAt(at);
    await wait(40);
    expect(st.talk, p);
    // They tell you about themselves straight away.
    expect(find.textContaining('-handed'), findsOneWidget);
    await tap('ask_at8');
    expect(find.textContaining('At 8 o\'clock'), findsOneWidget);
    await tap('ask_at9');
    expect(find.textContaining('At 9 o\'clock'), findsOneWidget);
    await tap('ask_about');
    await tap('show');
    await tap('notebook_close');
    await tap('bye');

    await tap('notebook');
    for (var i = 1; i < 4; i++) {
      await tap('tab_$i');
    }
    await tap('notebook_close');
    await tap('accuse');
    await t.dragUntilVisible(
      find.byKey(Key('accuse_${st.game.thief.who.id}')),
      find.byType(ListView),
      const Offset(0, -120),
    );
    await tap('accuse_${st.game.thief.who.id}');
    // The police officer does the rest.
    await wait(150);
    expect(find.text('CASE SOLVED!'), findsOneWidget);
    expect(SaveService.instance.getHighScore(kDetectiveId), 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('you can talk to everybody, and blame just one', (t) async {
    SharedPreferences.setMockInitialValues({});
    await SaveService.instance.init();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> tap(String key) async {
      final f = find.byKey(Key(key));
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await wait(3);
    }

    for (var seed = 0; seed < 9; seed++) {
      await t.pumpWidget(
        MaterialApp(
          home: DetectiveGameScreen(
            key: ValueKey(seed),
            place: kPlaces[seed % 3],
            difficulty: seed ~/ 3,
            seed: seed,
          ),
        ),
      );
      await wait(3);
      await tap('start');
      final st = t.state<DetectiveGameState>(find.byType(DetectiveGameScreen));
      for (final (i, p) in st.game.people.indexed) {
        if (i.isEven) {
          await tap('notebook');
          await t.dragUntilVisible(
            find.byKey(Key('visit_${p.who.id}')),
            find.byType(ListView),
            const Offset(0, -120),
          );
          await tap('visit_${p.who.id}');
        } else {
          // The long way: use the map, then tap on them in the room.
          if (st.game.room != p.room) {
            await tap('map');
            await tap('goto_${p.room}');
          }
          await wait(30);
          await t.tapAt(st.scene().project(st.personPoint(p))!);
        }
        await wait(40);
        expect(st.talk, p, reason: 'seed $seed ${p.who.name}');
        for (final q in Question.values) {
          await tap('ask_${q.name}');
        }
        for (var n = 0; n < 2; n++) {
          await tap('chat');
          await tap(n == 0 ? 'reply_a' : 'reply_b');
        }
        await tap('gossip');
        await tap('about_${st.game.people.firstWhere((o) => o != p).who.id}');
        await tap('gossip_done');
        await tap('bye');
      }
      if (seed == 0) {
        final innocent = st.game.people.firstWhere((p) => !p.thief);
        await tap('accuse');
        await t.dragUntilVisible(
          find.byKey(Key('accuse_${innocent.who.id}')),
          find.byType(ListView),
          const Offset(0, -120),
        );
        await tap('accuse_${innocent.who.id}');
        await wait(150);
        expect(find.text('WRONG PERSON!'), findsOneWidget);
        expect(SaveService.instance.getHighScore(kDetectiveId), 0);
      }
    }
    await t.pumpWidget(const SizedBox());
  });

  test('different people every game', () async {
    SharedPreferences.setMockInitialValues({});
    await SaveService.instance.init();
    final save = SaveService.instance;
    for (var level = 0; level < 3; level++) {
      final thieves = <String>[];
      var last = <String>{};
      for (var n = 0; n < 200; n++) {
        final g = DetectiveCase.make(
          place: kPlaces[0],
          difficulty: level,
          pastThieves: save.detectivePastThieves,
          pastSuspects: save.detectivePastSuspects,
          lastGame: save.detectiveLastCast,
        );
        final who = [for (final p in g.people) p.who.id];
        expect(who.toSet().length, kCaseSizes[level]);
        await save.saveDetectiveCast(g.thief.who.id, who);
        // Nobody from the last game, and no thief from the last few.
        if (n > 0) expect(last.intersection(who.toSet()), isEmpty);
        expect(thieves.reversed.take(8).contains(g.thief.who.id), false);
        thieves.add(g.thief.who.id);
        last = who.toSet();
      }
      // Everybody gets a go at being the thief.
      expect(thieves.toSet().length, kSuspects.length);
    }
  });

  testWidgets('playing the same place twice brings new people', (t) async {
    SharedPreferences.setMockInitialValues({});
    await SaveService.instance.init();
    final casts = <Set<String>>[];
    for (var n = 0; n < 4; n++) {
      await t.pumpWidget(
        MaterialApp(
          home: DetectiveGameScreen(key: ValueKey(n), place: kPlaces[0]),
        ),
      );
      await t.pump();
      final st = t.state<DetectiveGameState>(find.byType(DetectiveGameScreen));
      casts.add({for (final p in st.game.people) p.who.id});
    }
    expect(casts[0].union(casts[1]).union(casts[2]).length, 12);
    expect(casts[3].intersection(casts[2]), isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  test('everybody has chats and gossip, and any detective look works', () {
    for (final s in kSuspects) {
      expect(kChats[s.id]!.length, 2);
      expect(kGossip[s.id], isNotNull);
    }
    detectiveLook(null);
    detectiveLook([99, -1]);
    for (final (i, p) in kStyleParts.indexed) {
      for (var n = 0; n < p.choices.length; n++) {
        detectiveLook([for (var j = 0; j < kStyleParts.length; j++) j == i ? n : 0]);
      }
    }
  });

  testWidgets('your detective is saved', (t) async {
    SharedPreferences.setMockInitialValues({});
    await SaveService.instance.init();
    await t.pumpWidget(const MaterialApp(home: DetectiveStyleScreen()));
    await t.pump();
    await t.tap(find.byKey(const Key('style_0_back')));
    await t.pump();
    expect(find.text('Hair: Bald'), findsOneWidget);
    await t.tap(find.byKey(const Key('style_done')));
    await t.pump(const Duration(milliseconds: 100));
    expect(SaveService.instance.detectiveStyle!.first, 7);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('searching every place in the first room works', (t) async {
    SharedPreferences.setMockInitialValues({});
    await SaveService.instance.init();
    t.view.physicalSize = const Size(1024, 768);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(home: DetectiveGameScreen(place: kPlaces[2], seed: 5)),
    );
    await t.pump(const Duration(milliseconds: 100));
    await t.ensureVisible(find.byKey(const Key('start')));
    await t.tap(find.byKey(const Key('start')));
    final st = t.state<DetectiveGameState>(find.byType(DetectiveGameScreen));
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    for (final s in st.game.spotsIn(0).where((s) => s.puzzle == null)) {
      // Walk up to it (somebody may stand in the way), look, then tap it.
      final to = st.spotPoint(s);
      st.walkTo(Offset(to.x * 0.9, to.y - 1.6));
      await wait(60);
      st.yaw = atan2(to.y - st.me.dy, to.x - st.me.dx);
      await wait(2);
      await t.tapAt(st.scene().project(to)!);
      await wait(60);
      expect(s.searched, true, reason: 'slot ${s.slot}');
      await t.tap(find.byKey(const Key('note_ok')));
      await t.pump();
    }

    // Walk about with the stick: you stay in the room and out of people.
    final rnd = Random(4);
    for (var i = 0; i < 60; i++) {
      final a = rnd.nextDouble() * 2 * pi;
      st.stick = Offset(cos(a), sin(a));
      await wait(12);
      expect(st.me.dx.abs(), lessThan(3.9));
      expect(st.me.dy, inInclusiveRange(-1.7, 3.6));
      for (final p in st.game.inRoom(0)) {
        final at = st.personPoint(p);
        expect((st.me - Offset(at.x, at.y)).distance, greaterThan(0.6));
      }
    }

    // Go through the right-hand door.
    st.stick = Offset.zero;
    st.walkTo(const Offset(3.6, 3.2));
    await wait(50);
    await t.tap(find.byKey(const Key('prompt')));
    await wait(5);
    expect(st.game.room, 1);

    // And push the real stick forwards.
    await wait(40);
    final before = st.me;
    final stick = find.byKey(const Key('stick'));
    final g = await t.startGesture(t.getCenter(stick));
    await g.moveBy(const Offset(0, -45));
    await wait(8);
    await g.up();
    expect(st.me.dy, greaterThan(before.dy + 0.5));
    await wait(5);
    expect(st.stick, Offset.zero);
    await t.pumpWidget(const SizedBox());
  });
}
