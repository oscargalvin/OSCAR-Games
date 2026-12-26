import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/save_service.dart';
import '../../widgets/game_scaffold.dart';
import 'detective_3d.dart';
import 'detective_ui.dart';

// Your own detective. Whatever you pick, they end up looking like one.

/// One thing you can change, and what you can change it to.
class StylePart {
  final String name;
  final List<String> choices;
  const StylePart(this.name, this.choices);
}

const List<StylePart> kStyleParts = [
  StylePart('Hair', [
    'Short', 'Long', 'Ponytail', 'Bun', 'Curly', 'Spiky', 'Wild', 'Bald', //
  ]),
  StylePart('Hair colour', ['Brown', 'Black', 'Blonde', 'Red', 'White', 'Blue']),
  StylePart('Skin', ['Light', 'Tan', 'Medium', 'Brown', 'Dark']),
  StylePart('Face', ['Plain', 'Moustache', 'Beard', 'Glasses', 'Monocle']),
  StylePart('Hat', [
    'Fedora', 'Deerstalker', 'Bowler', 'Flat cap', 'Top hat', 'No hat', //
  ]),
  StylePart('Outfit', ['Trench coat', 'Caped coat', 'Smart jacket', 'Waistcoat']),
  StylePart('Outfit colour', [
    'Tan', 'Grey', 'Navy', 'Dark green', 'Brown', 'Black', 'Plum', //
  ]),
  StylePart('Shirt', ['White', 'Sky blue', 'Cream', 'Pink', 'Mint', 'Black']),
  StylePart('Trousers', ['Charcoal', 'Brown', 'Navy', 'Beige', 'Black', 'Green']),
  StylePart('Tie', ['Red', 'Gold', 'Blue', 'Green', 'Purple']),
];

const _hair = [
  HairStyle.short, HairStyle.long, HairStyle.ponytail, HairStyle.bun, //
  HairStyle.curly, HairStyle.spiky, HairStyle.wild, HairStyle.bald,
];
const _hats = [
  Hat.detective, Hat.deerstalker, Hat.bowler, Hat.flatCap, Hat.top, Hat.none, //
];
const _hairColours = [
  Color(0xFF5D4037), Color(0xFF2B2B3A), Color(0xFFFFD54F), //
  Color(0xFFD84315), Color(0xFFECEFF1), Color(0xFF1E88E5),
];
const _skins = [
  Color(0xFFFFD9BE), Color(0xFFF1C27D), Color(0xFFD9A066), //
  Color(0xFFA9713F), Color(0xFF6F4524),
];
const _coats = [
  Color(0xFFC49A5A), Color(0xFF78818C), Color(0xFF2C3E70), //
  Color(0xFF2F5D45), Color(0xFF7A4B2E), Color(0xFF30303C), Color(0xFF6A3560),
];
const _shirts = [
  Color(0xFFFFFFFF), Color(0xFF9AD0F5), Color(0xFFFFF1CC), //
  Color(0xFFF8BBD0), Color(0xFFB2E5CB), Color(0xFF30303C),
];
const _trousers = [
  Color(0xFF455A64), Color(0xFF6D4C35), Color(0xFF2B3A67), //
  Color(0xFFCDB58A), Color(0xFF26262F), Color(0xFF3C6B4A),
];
const _ties = [
  Color(0xFFC62828), Color(0xFFE0A526), Color(0xFF1E63B5), //
  Color(0xFF2E8B57), Color(0xFF7B3FA0),
];

/// Turns the saved picks into a [Look]. Anything odd becomes the first pick.
Look detectiveLook(List<int>? picks) {
  int at(int i) {
    final n = picks != null && i < picks.length ? picks[i] : 0;
    return n >= 0 && n < kStyleParts[i].choices.length ? n : 0;
  }

  final face = at(3), outfit = at(5);
  final shirt = _shirts[at(7)];
  return Look(
    style: _hair[at(0)],
    hair: _hairColours[at(1)],
    skin: _skins[at(2)],
    tash: face == 1,
    beard: face == 2,
    glasses: face == 3,
    monocle: face == 4,
    hat: _hats[at(4)],
    dress: outfit < 2,
    cape: outfit == 1,
    coat: _coats[at(6)],
    sleeves: outfit == 3 ? shirt : null,
    shirt: shirt,
    legs: _trousers[at(8)],
    trim: _ties[at(9)],
    magnifier: true,
    size: 0.95,
  );
}

Look get myDetective => detectiveLook(SaveService.instance.detectiveStyle);

/// Where you make your detective.
class DetectiveStyleScreen extends StatefulWidget {
  const DetectiveStyleScreen({super.key});

  @override
  State<DetectiveStyleScreen> createState() => _DetectiveStyleScreenState();
}

class _DetectiveStyleScreenState extends State<DetectiveStyleScreen>
    with SingleTickerProviderStateMixin {
  late final List<int> _picks = [
    for (var i = 0; i < kStyleParts.length; i++)
      ((SaveService.instance.detectiveStyle ?? const []).elementAtOrNull(i) ?? 0)
          .clamp(0, kStyleParts[i].choices.length - 1),
  ];
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();
  double _turn = 0.3;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _change(int part, int by) => setState(() {
    final n = kStyleParts[part].choices.length;
    _picks[part] = (_picks[part] + by) % n;
  });

  @override
  Widget build(BuildContext context) => GameScaffold(
    title: 'My Detective',
    body: Column(
      children: [
        const SizedBox(height: 44),
        Expanded(
          flex: 2,
          child: GestureDetector(
            onHorizontalDragUpdate: (d) =>
                setState(() => _turn += d.delta.dx * 0.02),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                color: const Color(0xFF3A4A6B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: kLamp, width: 3),
              ),
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, _) => CustomPaint(
                  size: Size.infinite,
                  painter: FacePainter(
                    detectiveLook(_picks),
                    whole: true,
                    time: _anim.value * 60,
                    turn: _turn + sin(_anim.value * pi * 20) * 0.15,
                  ),
                ),
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(4),
          child: Text(
            'Drag to spin them round',
            style: TextStyle(color: Color(0xBBFFFFFF), fontSize: 13),
          ),
        ),
        Expanded(
          flex: 3,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final (i, part) in kStyleParts.indexed)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: kPaper,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        key: Key('style_${i}_back'),
                        onPressed: () => _change(i, -1),
                        icon: const Icon(Icons.chevron_left_rounded, color: kInkBlue, size: 30),
                      ),
                      Expanded(
                        child: Text(
                          '${part.name}: ${part.choices[_picks[i]]}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: kInkBlue,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        key: Key('style_${i}_next'),
                        onPressed: () => _change(i, 1),
                        icon: const Icon(Icons.chevron_right_rounded, color: kInkBlue, size: 30),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: CaseButton(
                  'Surprise me',
                  icon: Icons.casino_rounded,
                  color: kPaperDark,
                  onTap: () => setState(() {
                    final rnd = Random();
                    for (var i = 0; i < _picks.length; i++) {
                      _picks[i] = rnd.nextInt(kStyleParts[i].choices.length);
                    }
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CaseButton(
                  "That's me!",
                  key: const Key('style_done'),
                  icon: Icons.check_rounded,
                  onTap: () {
                    SaveService.instance.saveDetectiveStyle(_picks);
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
