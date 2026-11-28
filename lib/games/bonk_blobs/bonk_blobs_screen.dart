import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/save_service.dart';
import '../../widgets/game_scaffold.dart';
import 'bonk_blobs_game.dart';
import 'bonk_world.dart';

/// Bonk Blobs menu: pick players, bots and an island, then PLAY.
class BonkBlobsScreen extends StatefulWidget {
  const BonkBlobsScreen({super.key});

  @override
  State<BonkBlobsScreen> createState() => _BonkBlobsScreenState();
}

class _BonkBlobsScreenState extends State<BonkBlobsScreen>
    with SingleTickerProviderStateMixin {
  // Remembered while the app is open.
  static int _humans = 1;
  static int _bots = 3;
  static int _difficulty = 0;
  static int _arena = 0;
  static const int _surprise = 99;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  int get _maxBots => kBlobLooks.length - _humans;
  int get _minBots => _humans == 1 ? 1 : 0;

  void _setHumans(int h) {
    setState(() {
      _humans = h;
      _bots = _bots.clamp(_minBots, _maxBots);
    });
  }

  void _play() {
    final arena = _arena == _surprise
        ? BonkArena.values[Random().nextInt(BonkArena.values.length)]
        : BonkArena.values[_arena];
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => BonkBlobsGameScreen(
              humans: _humans,
              bots: _bots,
              difficulty: _difficulty,
              arena: arena,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  @override
  Widget build(BuildContext context) {
    final wins = SaveService.instance.getHighScore(kBonkBlobsId);
    return GameScaffold(
      title: 'Bonk Blobs',
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 64, 16, 24),
        child: Column(
          children: [
            SizedBox(
              height: 110,
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 4; i++)
                        Transform.translate(
                          offset: Offset(
                            0,
                            -18 * sin(_anim.value * pi * 2 * 3 + i * 1.3).abs(),
                          ),
                          child: SizedBox(
                            width: 76,
                            height: 90,
                            child: CustomPaint(
                              painter: BlobPainter(
                                kBlobLooks[i],
                                _anim.value * 12 + i,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const Text(
              'Bonk them into the sea!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Walk about, then TAP to dash and bonk the other blobs off '
              'the island. Be the last blob standing!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xDDFFFFFF), fontSize: 15),
            ),
            if (wins > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Matches won: $wins 🏆',
                  style: const TextStyle(
                    color: Color(0xFFFFE082),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            _section('Players on this phone', [
              for (var h = 1; h <= 4; h++)
                _chip(
                  '$h',
                  _humans == h,
                  () => _setHumans(h),
                  color: kBlobLooks[h - 1].color,
                  key: Key('bonk_humans_$h'),
                ),
            ]),
            _section('Bots', [
              for (var b = 0; b <= 5; b++)
                _chip(
                  '$b',
                  _bots == b,
                  b < _minBots || b > _maxBots
                      ? null
                      : () => setState(() => _bots = b),
                  key: Key('bonk_bots_$b'),
                ),
            ]),
            if (_bots > 0)
              _section('Bots are', [
                for (final (i, name) in ['Easy', 'Medium', 'Hard'].indexed)
                  _chip(
                    name,
                    _difficulty == i,
                    () => setState(() => _difficulty = i),
                    key: Key('bonk_diff_$i'),
                  ),
              ]),
            _section(
              'Island',
              [
                for (final a in BonkArena.values)
                  _chip(
                    '${a.emoji} ${a.title}',
                    _arena == a.index,
                    () => setState(() => _arena = a.index),
                    key: Key('bonk_arena_${a.name}'),
                  ),
                _chip(
                  '🎲 Surprise',
                  _arena == _surprise,
                  () => setState(() => _arena = _surprise),
                  key: const Key('bonk_arena_random'),
                ),
              ],
              note: _arena == _surprise
                  ? 'A random island every game!'
                  : BonkArena.values[_arena].blurb,
            ),
            const SizedBox(height: 6),
            GestureDetector(
              key: const Key('bonk_play'),
              onTap: _play,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4081),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kBonkInk, width: 3),
                  boxShadow: const [
                    BoxShadow(color: kBonkInk, offset: Offset(0, 5)),
                  ],
                ),
                child: const Text(
                  'PLAY!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _card([
              _rule(
                '🕹️',
                'Drag anywhere to walk about. Walking never knocks anyone over.',
              ),
              _rule(
                '👆',
                'Quick TAP to DASH the way your arrow points. Only dashing BONKS people!',
              ),
              _rule(
                '➡️',
                'Walking points your arrow where you go. Stand still and it spins round.',
              ),
              _rule(
                '🎮',
                'Friends on one phone: everyone gets a button in their corner. Drag it to walk, tap it to dash. On a computer: WASD or arrows to walk, Space to dash (friends: L, Z, M).',
              ),
              _rule(
                '🏝️',
                'After a while the island starts shrinking, so watch the edge.',
              ),
              _rule(
                '🌋',
                'Volcano Run: the volcano erupts! Run away from the red circles before the fireballs land. Later the whole volcano COLLAPSES into a lava pit!',
              ),
              _rule(
                '🍔',
                'Burger: you grow BIG and heavy. ⚡ Zoom: dash super fast. 🌶️ Chilli: your next bonk is SPICY.',
              ),
              _rule(
                '👑',
                'Last blob standing wins the round. Win 3 rounds to win!',
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> chips, {String? note}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                note,
                style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(
    String label,
    bool selected,
    VoidCallback? onTap, {
    Color? color,
    Key? key,
  }) {
    final off = onTap == null;
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Opacity(
        opacity: off ? 0.35 : 1,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? (color ?? const Color(0xFFFFD740)) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kBonkInk, width: selected ? 3 : 2),
            boxShadow: selected
                ? const [BoxShadow(color: kBonkInk, offset: Offset(0, 3))]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: kBonkInk,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How to play',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _rule(String emoji, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            child: Text(emoji, style: const TextStyle(fontSize: 18)),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 14.5),
            ),
          ),
        ],
      ),
    );
  }
}
