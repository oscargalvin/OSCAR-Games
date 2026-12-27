import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/save_service.dart';
import '../../widgets/game_scaffold.dart';
import 'detective_3d.dart';
import 'detective_case.dart';
import 'detective_game.dart';
import 'detective_style.dart';
import 'detective_ui.dart';

/// The detective's office: pick a case and how hard it is.
class DetectiveScreen extends StatefulWidget {
  const DetectiveScreen({super.key});

  @override
  State<DetectiveScreen> createState() => _DetectiveScreenState();
}

class _DetectiveScreenState extends State<DetectiveScreen>
    with SingleTickerProviderStateMixin {
  // Remembered while the app is open.
  static int _place = 0;
  static int _difficulty = 0;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _style() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DetectiveStyleScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _play() async {
    // Make your detective before your first case.
    if (SaveService.instance.detectiveStyle == null) {
      await _style();
      if (!mounted || SaveService.instance.detectiveStyle == null) return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetectiveGameScreen(
          place: kPlaces[_place],
          difficulty: _difficulty,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final solved = SaveService.instance.getHighScore(kDetectiveId);
    return GameScaffold(
      title: 'The Secret Detective',
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 52, 16, 24),
        child: Column(
          children: [
            SizedBox(
              height: 150,
              width: 200,
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, _) => CustomPaint(
                  painter: FacePainter(
                    myDetective,
                    whole: true,
                    time: _anim.value * 60,
                    turn: sin(_anim.value * pi * 2 * 12) * 0.4,
                  ),
                ),
              ),
            ),
            CaseButton(
              'Change my detective',
              key: const Key('style'),
              icon: Icons.checkroom_rounded,
              size: 14,
              onTap: _style,
            ),
            const SizedBox(height: 12),
            Text(
              detectiveRank(solved),
              style: const TextStyle(
                color: kLamp,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              'Cases solved: $solved',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 8),
            const Text(
              'A treasure is missing! Search the rooms, find the clues, spot '
              'the fibbers and catch the thief before midnight. The thief is '
              'different every time!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xDDFFFFFF), fontSize: 15),
            ),
            const SizedBox(height: 12),
            for (final (i, p) in kPlaces.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  key: Key('place_${p.id}'),
                  onTap: () => setState(() => _place = i),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _place == i ? kLamp : kPaperDark,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _place == i ? Colors.white : kInkBlue,
                        width: 3,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 62,
                          height: 54,
                          decoration: BoxDecoration(
                            color: const Color(0xFF3A3560),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: CustomPaint(painter: TreasurePainter(p.id, 0.6)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: const TextStyle(
                                  color: kInkBlue,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                'Missing: ${p.treasure}',
                                style: const TextStyle(
                                  color: kInkBlue,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_place == i)
                          const Icon(Icons.check_circle, color: kInkBlue),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final (i, name) in ['Easy', 'Medium', 'Hard'].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: CaseButton(
                      name,
                      key: Key('level_$i'),
                      size: 14,
                      color: _difficulty == i ? kLamp : kPaperDark,
                      onTap: () => setState(() => _difficulty = i),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              const [
                '4 people in 4 rooms, and good hiding places twinkle.',
                '6 people in 6 rooms. No twinkles!',
                '10 people in 10 rooms, 2 trick clues, and fibbers do not sweat!',
              ][_difficulty],
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 14),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: CaseButton(
                'Solve the case!',
                key: const Key('detective_play'),
                icon: Icons.search_rounded,
                size: 20,
                color: kStop,
                textColor: Colors.white,
                onTap: _play,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
