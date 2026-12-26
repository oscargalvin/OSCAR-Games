import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/sound_service.dart';
import 'detective_case.dart';
import 'detective_ui.dart';

/// The puzzle on a locked box. Calls [onSolved] when it's cracked and
/// [onWrong] for each wrong go.
class DetectivePuzzle extends StatelessWidget {
  final PuzzleKind kind;
  final int seed;
  final VoidCallback onSolved, onWrong, onClose;
  const DetectivePuzzle({
    super.key,
    required this.kind,
    required this.seed,
    required this.onSolved,
    required this.onWrong,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final (title, help) = switch (kind) {
      PuzzleKind.safe => (
        'Crack the safe!',
        'Work out the three numbers and type them in.',
      ),
      PuzzleKind.code => (
        'Secret code!',
        'Each picture is a letter. What is the password?',
      ),
      PuzzleKind.picture => (
        'Torn-up picture!',
        'Tap two pieces to swap them. Fix the picture to open the box.',
      ),
      PuzzleKind.fingerprint => (
        'Fingerprint lock!',
        'Which finger matches the print on the lock?',
      ),
    };
    return PaperCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_rounded, color: kInkBlue),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: kTitleInk)),
              IconButton(
                key: const Key('puzzle_close'),
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: kInkBlue),
              ),
            ],
          ),
          Text(help),
          const SizedBox(height: 10),
          switch (kind) {
            PuzzleKind.safe => SafePuzzle(seed, onSolved, onWrong),
            PuzzleKind.code => CodePuzzle(seed, onSolved, onWrong),
            PuzzleKind.picture => PicturePuzzle(seed, onSolved),
            PuzzleKind.fingerprint => PrintPuzzle(seed, onSolved, onWrong),
          },
        ],
      ),
    );
  }
}

// --- The safe --------------------------------------------------------------

const List<(String, int)> kSafeRiddles = [
  ('Legs on a spider', 8),
  ('Sides on a triangle', 3),
  ('Days in a week', 7),
  ('Wheels on a car', 4),
  ('Legs on an ant', 6),
  ('Toes on one foot', 5),
  ('Noses on your face', 1),
  ('Elephants that fit in a teacup', 0),
  ('3 + 3 + 3', 9),
  ('Wheels on a bicycle', 2),
  ('Half of 10', 5),
  ('Arms on an octopus', 8),
  ('Colours in a rainbow', 7),
  ('Sides on a square', 4),
  ('10 take away 4', 6),
];

List<(String, int)> safeRiddles(int seed) =>
    ([...kSafeRiddles]..shuffle(Random(seed))).take(3).toList();

class SafePuzzle extends StatefulWidget {
  final int seed;
  final VoidCallback onSolved, onWrong;
  const SafePuzzle(this.seed, this.onSolved, this.onWrong, {super.key});

  @override
  State<SafePuzzle> createState() => _SafePuzzleState();
}

class _SafePuzzleState extends State<SafePuzzle> {
  late final riddles = safeRiddles(widget.seed);
  String typed = '';
  bool wrong = false;

  void _press(int n) {
    if (typed.length >= 3) return;
    SoundService.instance.play(GameSound.tap);
    setState(() {
      wrong = false;
      typed += '$n';
    });
    if (typed.length < 3) return;
    if (typed == riddles.map((r) => r.$2).join()) {
      widget.onSolved();
    } else {
      widget.onWrong();
      setState(() {
        typed = '';
        wrong = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, r) in riddles.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${i + 1}. ${r.$1}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: kInkBlue,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  typed.length > i ? typed[i] : '?',
                  style: const TextStyle(
                    color: kLamp,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      if (wrong) const _Oops('Bzzt! Wrong numbers. Try again.'),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (final n in [1, 2, 3, 4, 5, 6, 7, 8, 9, 0])
            SizedBox(
              width: 46,
              child: CaseButton(
                '$n',
                key: Key('safe_$n'),
                size: 19,
                onTap: () => _press(n),
              ),
            ),
        ],
      ),
    ],
  );
}

class _Oops extends StatelessWidget {
  final String text;
  const _Oops(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      '$text (-$kWrongPuzzleCost min)',
      style: const TextStyle(color: kStop, fontWeight: FontWeight.w800),
    ),
  );
}

// --- The code --------------------------------------------------------------

const List<String> kCodeWords = [
  'GHOST', 'CLOCK', 'SNEAK', 'MONEY', 'NIGHT', 'TIGER', 'PIZZA', //
  'ROBOT', 'SPOON', 'MUMMY',
];

const List<IconData> _codeIcons = [
  Icons.star_rounded, Icons.favorite_rounded, Icons.bolt_rounded, //
  Icons.pets_rounded, Icons.anchor_rounded, Icons.key_rounded,
  Icons.umbrella_rounded, Icons.nightlight_round, Icons.icecream_rounded,
];

String codeWord(int seed) =>
    kCodeWords[Random(seed).nextInt(kCodeWords.length)];

class CodePuzzle extends StatefulWidget {
  final int seed;
  final VoidCallback onSolved, onWrong;
  const CodePuzzle(this.seed, this.onSolved, this.onWrong, {super.key});

  @override
  State<CodePuzzle> createState() => _CodePuzzleState();
}

class _CodePuzzleState extends State<CodePuzzle> {
  late final String word = codeWord(widget.seed);
  late final Map<String, IconData> key;
  late final List<String> letters;
  String typed = '';
  bool wrong = false;

  @override
  void initState() {
    super.initState();
    final rnd = Random(widget.seed + 1);
    final set = {...word.split('')};
    final spare = 'ABDEFLRUW'.split('')..shuffle(rnd);
    for (final l in spare) {
      if (set.length >= 8) break;
      set.add(l);
    }
    letters = set.toList()..sort();
    final icons = [..._codeIcons]..shuffle(rnd);
    key = {for (final (i, l) in letters.indexed) l: icons[i]};
  }

  void _press(String l) {
    SoundService.instance.play(GameSound.tap);
    setState(() {
      wrong = false;
      typed += l;
    });
    if (typed.length < word.length) return;
    if (typed == word) {
      widget.onSolved();
    } else {
      widget.onWrong();
      setState(() {
        typed = '';
        wrong = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            for (var i = 0; i < word.length; i++)
              Container(
                width: 48,
                margin: const EdgeInsets.all(3),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: kInkBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Icon(key[word[i]], color: kLamp, size: 28),
                    Text(
                      typed.length > i ? typed[i] : '_',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (wrong) const _Oops('That is not it. Try again.'),
      const SizedBox(height: 8),
      const Text(
        'Code book: tap the letters',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (final l in letters)
            CaseButton(
              l,
              key: Key('code_$l'),
              icon: key[l],
              size: 18,
              onTap: () => _press(l),
            ),
        ],
      ),
    ],
  );
}

// --- The torn picture ------------------------------------------------------

class PicturePuzzle extends StatefulWidget {
  final int seed;
  final VoidCallback onSolved;
  const PicturePuzzle(this.seed, this.onSolved, {super.key});

  @override
  State<PicturePuzzle> createState() => PicturePuzzleState();
}

class PicturePuzzleState extends State<PicturePuzzle> {
  /// Which piece is in each place.
  late final List<int> order;
  int? picked;

  @override
  void initState() {
    super.initState();
    final rnd = Random(widget.seed);
    order = List.generate(9, (i) => i);
    do {
      order.shuffle(rnd);
    } while ([for (var i = 0; i < 9; i++) order[i] == i].where((b) => b).length > 2);
  }

  void _tap(int i) {
    SoundService.instance.play(GameSound.cardFlip);
    setState(() {
      if (picked == null) {
        picked = i;
        return;
      }
      final other = picked!;
      final t = order[other];
      order[other] = order[i];
      order[i] = t;
      picked = null;
    });
    for (var k = 0; k < 9; k++) {
      if (order[k] != k) return;
    }
    widget.onSolved();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 252,
    height: 252,
    child: GridView.count(
      padding: EdgeInsets.zero,
      crossAxisCount: 3,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < 9; i++)
          GestureDetector(
            key: Key('piece_$i'),
            onTap: () => _tap(i),
            child: Container(
              margin: const EdgeInsets.all(1.5),
              foregroundDecoration: BoxDecoration(
                border: Border.all(
                  color: picked == i ? kStop : kInkBlue,
                  width: picked == i ? 5 : 1.5,
                ),
              ),
              child: ClipRect(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _PiecePainter(order[i], widget.seed % 3),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// One ninth of a silly picture.
class _PiecePainter extends CustomPainter {
  final int piece, picture;
  _PiecePainter(this.piece, this.picture);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    canvas.translate(-(piece % 3) * 100.0, -(piece ~/ 3) * 100.0);
    Paint p(int c) => Paint()..color = Color(c);
    void dot(double x, double y, double r, int c) =>
        canvas.drawCircle(Offset(x, y), r, p(c));
    void oval(double x, double y, double w, double h, int c) => canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
      p(c),
    );
    void shape(List<Offset> pts, int c) =>
        canvas.drawPath(Path()..addPolygon(pts, true), p(c));
    const all = Rect.fromLTWH(0, 0, 300, 300);
    final line = Paint()
      ..color = const Color(0xFF2A2440)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    switch (picture) {
      case 0: // A cat with a monocle.
        canvas.drawRect(all, p(0xFF4DB6AC));
        dot(255, 45, 28, 0xFFFFF176);
        shape(const [Offset(60, 130), Offset(75, 30), Offset(140, 90)], 0xFFFF8A50);
        shape(const [Offset(240, 130), Offset(225, 30), Offset(160, 90)], 0xFFFF8A50);
        oval(150, 165, 200, 175, 0xFFFF8A50);
        oval(150, 290, 230, 90, 0xFF5E35B1);
        for (final x in [110.0, 190.0]) {
          oval(x, 145, 44, 52, 0xFFFFFFFF);
          dot(x + 4, 150, 13, 0xFF2A2440);
        }
        canvas.drawCircle(const Offset(190, 147), 35, line);
        canvas.drawLine(const Offset(215, 172), const Offset(240, 245), line);
        shape(const [Offset(138, 182), Offset(162, 182), Offset(150, 197)], 0xFFE91E63);
        for (final d in [-1, 1]) {
          for (final y in [190.0, 205.0]) {
            canvas.drawLine(Offset(150 + d * 40, y), Offset(150 + d * 110, y + 6 * (y - 195) / 5), line);
          }
        }
      case 1: // A treasure island.
        canvas.drawRect(all, p(0xFF4FC3F7));
        dot(50, 50, 32, 0xFFFFEB3B);
        oval(150, 250, 290, 140, 0xFFFFD98A);
        canvas.drawLine(
          const Offset(205, 230), const Offset(190, 100), //
          Paint()
            ..color = const Color(0xFF8D5A34)
            ..strokeWidth = 22,
        );
        for (final (x, y) in [(140.0, 85.0), (240.0, 80.0), (190.0, 55.0), (160.0, 120.0), (235.0, 120.0)]) {
          oval(x, y, 95, 32, 0xFF43A047);
        }
        dot(185, 110, 11, 0xFF5D3A22);
        final red = Paint()
          ..color = const Color(0xFFE53935)
          ..strokeWidth = 15
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(65, 215), const Offset(110, 255), red);
        canvas.drawLine(const Offset(110, 215), const Offset(65, 255), red);
        oval(255, 260, 52, 34, 0xFFFF7043);
        dot(240, 240, 7, 0xFF2A2440);
        dot(268, 240, 7, 0xFF2A2440);
      default: // A castle at night.
        canvas.drawRect(all, p(0xFF283593));
        dot(235, 60, 36, 0xFFFFF59D);
        dot(222, 52, 32, 0xFF283593);
        for (final (x, y) in [(40.0, 40.0), (100.0, 22.0), (165.0, 45.0), (280.0, 125.0), (20.0, 120.0)]) {
          dot(x, y, 5, 0xFFFFFFFF);
        }
        oval(150, 300, 380, 110, 0xFF43A047);
        canvas.drawRect(const Rect.fromLTWH(80, 140, 140, 130), p(0xFFB0BEC5));
        canvas.drawRect(const Rect.fromLTWH(50, 100, 50, 170), p(0xFF90A4AE));
        canvas.drawRect(const Rect.fromLTWH(200, 100, 50, 170), p(0xFF90A4AE));
        shape(const [Offset(42, 102), Offset(108, 102), Offset(75, 48)], 0xFFE53935);
        shape(const [Offset(192, 102), Offset(258, 102), Offset(225, 48)], 0xFFAB47BC);
        canvas.drawRRect(
          RRect.fromLTRBR(125, 200, 175, 272, const Radius.circular(24)),
          p(0xFF5D3A22),
        );
        for (final x in [75.0, 225.0]) {
          dot(x, 145, 12, 0xFFFFEB3B);
        }
        dot(115, 170, 11, 0xFFFFEB3B);
        dot(185, 170, 11, 0xFFFFEB3B);
    }
  }

  @override
  bool shouldRepaint(_PiecePainter old) =>
      old.piece != piece || old.picture != picture;
}

// --- Fingerprints ----------------------------------------------------------

/// Which of the four prints is the right one.
int printAnswer(int seed) => Random(seed).nextInt(4);

class PrintPuzzle extends StatefulWidget {
  final int seed;
  final VoidCallback onSolved, onWrong;
  const PrintPuzzle(this.seed, this.onSolved, this.onWrong, {super.key});

  @override
  State<PrintPuzzle> createState() => _PrintPuzzleState();
}

class _PrintPuzzleState extends State<PrintPuzzle> {
  late final int answer = printAnswer(widget.seed);
  late final List<int> looks;
  final Set<int> tried = {};

  @override
  void initState() {
    super.initState();
    looks = (List.generate(9, (i) => i)..shuffle(Random(widget.seed + 7)))
        .take(4)
        .toList();
  }

  Widget _print(int look, double w, Color c) => CustomPaint(
    size: Size(w, w * 1.25),
    painter: _PrintPainter(look, c),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: kInkBlue,
          borderRadius: BorderRadius.circular(14),
        ),
        child: _print(looks[answer], 84, kLamp),
      ),
      if (tried.isNotEmpty) const _Oops('Beep! No match.'),
      const SizedBox(height: 10),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < 4; i++)
            GestureDetector(
              key: Key('print_$i'),
              onTap: tried.contains(i)
                  ? null
                  : () {
                      if (i == answer) {
                        widget.onSolved();
                      } else {
                        widget.onWrong();
                        setState(() => tried.add(i));
                      }
                    },
              child: Opacity(
                opacity: tried.contains(i) ? 0.25 : 1,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kInkBlue, width: 2),
                  ),
                  child: _print(looks[i], 58, kInkBlue),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Three patterns (rings, loops, waves) each with a scar in one of three
/// places.
class _PrintPainter extends CustomPainter {
  final int look;
  final Color color;
  _PrintPainter(this.look, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.width / 100);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipPath(Path()..addOval(const Rect.fromLTWH(3, 3, 94, 119)));
    switch (look ~/ 3) {
      case 0:
        for (var i = 0; i < 9; i++) {
          canvas.drawOval(
            Rect.fromCenter(
              center: const Offset(50, 60),
              width: 6 + i * 18,
              height: 8 + i * 20,
            ),
            p,
          );
        }
      case 1:
        for (var i = 0; i < 8; i++) {
          final r = 4.0 + i * 9;
          canvas.drawPath(
            Path()
              ..moveTo(52 - r, 130)
              ..lineTo(52 - r, 55)
              ..arcToPoint(Offset(52 + r, 55), radius: Radius.circular(r))
              ..lineTo(52 + r + 8, 130),
            p,
          );
        }
      default:
        for (var i = 0; i < 15; i++) {
          final y = -20.0 + i * 10;
          canvas.drawPath(
            Path()
              ..moveTo(0, y + 20)
              ..quadraticBezierTo(25, y + 22, 50, y)
              ..quadraticBezierTo(75, y - 20, 100, y + 16),
            p,
          );
        }
    }
    // The scar.
    final (a, b) = const [
      (Offset(10, 35), Offset(60, 18)),
      (Offset(40, 105), Offset(92, 80)),
      (Offset(8, 85), Offset(45, 112)),
    ][look % 3];
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = const Color(0xFFE5484D)
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PrintPainter old) =>
      old.look != look || old.color != color;
}
