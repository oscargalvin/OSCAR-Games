import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/save_service.dart';
import '../../services/sound_service.dart';
import '../../widgets/full_screen_game.dart';
import '../boost_ball/boost_ball_3d.dart' show V3;
import '../outplay/outplay_3d.dart' show Scene3D;
import 'detective_3d.dart';
import 'detective_case.dart';
import 'detective_chase.dart';
import 'detective_notebook.dart';
import 'detective_puzzles.dart';
import 'detective_ui.dart';

/// Solving a case: walk round the rooms, search, ask questions, accuse.
class DetectiveGameScreen extends StatefulWidget {
  final CasePlace place;
  final int difficulty;
  final int? seed;
  const DetectiveGameScreen({
    super.key,
    required this.place,
    this.difficulty = 0,
    this.seed,
  });

  @override
  State<DetectiveGameScreen> createState() => DetectiveGameState();
}

enum _Panel { intro, none, talk, puzzle, notebook, map, leave, chase, end }

class _Note {
  final String title, text;
  final IconData icon;
  final Color color;
  const _Note(this.title, this.text, this.icon, [this.color = kPaper]);
}

/// Said when there's nothing there.
const List<String> _nothing = [
  'Nothing but dust. Achoo!',
  'Just an old sock. Pong!',
  'A very surprised spider. Sorry, spider!',
  'Half a biscuit. Not evidence. Tasty though.',
  'Nothing here. You nod wisely anyway.',
  'A note that says "You are getting colder".',
  'Fluff. So much fluff.',
  'A button, a bus ticket and a sad pea.',
  'Empty! You look very clever checking, though.',
  'Something moved! Oh. It was your own foot.',
];

class DetectiveGameState extends State<DetectiveGameScreen>
    with SingleTickerProviderStateMixin, FullScreenGame {
  late final int seed = widget.seed ?? Random().nextInt(1 << 30);
  late DetectiveCase game = DetectiveCase.make(
    place: widget.place,
    difficulty: widget.difficulty,
    seed: seed,
  );
  late final Random _rnd = Random(seed);
  final ValueNotifier<double> _clock = ValueNotifier(0);
  final TextEditingController _notes = TextEditingController();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  _Panel _panel = _Panel.intro;
  _Panel _back = _Panel.none;
  bool _dragged = false;
  NotebookUse _use = NotebookUse.read;
  _Note? _note;
  Person? talk;
  Question? _asked;
  String _line = '';
  Spot? _box;
  bool _caughtByYou = false;
  bool _saved = false;

  // Where the detective is and where they're walking.
  Offset me = const Offset(0, 0.8);
  Offset _going = const Offset(0, 0.8);
  VoidCallback? _arrive;
  double _angle = -pi / 2;
  double _walk = 0;

  // The camera.
  double _camX = 0, _camGoal = 0;
  double _zoom = 0; // 0 sees the room, 1 is close up on somebody.
  double _talkTime = 0;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    final gap = _going - me;
    final step = 5.5 * dt;
    if (gap.distance > step) {
      me += gap / gap.distance * step;
      _angle = atan2(gap.dy, gap.dx);
      _walk += dt * 13;
    } else {
      me = _going;
      _walk = 0;
      final then = _arrive;
      _arrive = null;
      then?.call();
    }
    _camX += (_camGoal - _camX) * min(1, dt * 6);
    final close = _panel == _Panel.talk ||
        (_panel == _Panel.notebook && _use == NotebookUse.show);
    _zoom += ((close ? 1 : 0) - _zoom) * min(1, dt * 7);
    _talkTime = max(0, _talkTime - dt);
    _clock.value += dt;
  }

  // --- The camera ----------------------------------------------------------

  bool get _wide => _size.width > _size.height;

  double get _scale =>
      _wide
      // Sideways there's room for everything; upright you drag to see it all.
      ? min(_size.width / 9, _size.height / 5.5)
      : min(_size.width / 4, _size.height / 6.2);

  double get _camLimit => max(0, 4.3 - _size.width / 2 / _scale);

  void _look(double x) => _camGoal = x.clamp(-_camLimit, _camLimit);

  Offset _spotOf(Person p) {
    final i = game.inRoom(p.room).indexOf(p);
    return kPeopleSpots[i.clamp(0, 1)];
  }

  Scene3D scene() {
    double mix(double a, double b) => a + (b - a) * _zoom;
    final w = _size.width, h = _size.height;
    final t = talk == null ? const Offset(0, 2.6) : _spotOf(talk!);
    final tall = talk == null ? 1.0 : lookOf(talk!.who).size;
    final eye = V3(
      mix(_camX, t.dx),
      mix(-6.2, t.dy - 3.4),
      mix(4.0, 1.5 * tall),
    );
    final fwd = V3(0, 1, mix(-0.36, -0.07));
    final roomY = _wide ? h * 0.56 : h * 0.47;
    // Close up, they go in the part of the screen the panel leaves free.
    final face = _wide
        ? Offset(w * 0.24, h * 0.5)
        : Offset(w * 0.5, h * 0.3);
    final near = 3.4 * (_wide ? min(w * 0.26, h * 0.42) : min(w * 0.45, h * 0.24));
    return Scene3D(
      eye,
      fwd,
      mix(_scale * 9.1, near),
      Offset(mix(w / 2, face.dx), mix(roomY, face.dy)),
      fogFar: 1e9,
      fogMax: 0,
    )..decalsInOrder = true;
  }

  Rect? _bounds(Scene3D s, Offset at, double half, double high) {
    Rect? r;
    for (final dx in [-half, half]) {
      for (final z in [0.0, high]) {
        final p = s.project(V3(at.dx + dx, at.dy - 0.2, z));
        if (p == null) return null;
        final q = Rect.fromCircle(center: p, radius: 1);
        r = r == null ? q : r.expandToInclude(q);
      }
    }
    return r;
  }

  RoomLook get _room => kRoomLooks[game.place.id]![game.room];

  /// Where [s] is on the floor, and how big it is.
  (Offset, double, double) _place(Spot s) {
    if (s.slot < 0) return (kBoxSpot, 0.45, 0.95);
    final p = _room.props[s.slot];
    return (kPropSpots[s.slot], p.half, p.high);
  }

  /// The middle of somebody, and of a place to search (for tests).
  V3 personPoint(Person p) => V3(_spotOf(p).dx, _spotOf(p).dy, 1);
  V3 spotPoint(Spot s) {
    final (o, _, high) = _place(s);
    return V3(o.dx, o.dy - 0.2, high * 0.6);
  }

  // --- Tapping -------------------------------------------------------------

  void _tap(Offset at) {
    if (_panel != _Panel.none || _note != null) return;
    final s = scene();
    final hits = <(double, VoidCallback)>[];
    for (final p in game.inRoom(game.room)) {
      final spot = _spotOf(p);
      final r = _bounds(s, spot, 0.42, 2.0);
      if (r != null && r.inflate(4).contains(at)) {
        hits.add((spot.dy, () => _goTalk(p)));
      }
    }
    for (final sp in game.spotsIn(game.room)) {
      final (o, half, high) = _place(sp);
      final r = _bounds(s, o, half, high);
      if (r != null && r.inflate(6).contains(at)) {
        hits.add((o.dy, () => _goSearch(sp)));
      }
    }
    for (final side in [-1, 1]) {
      final p = s.project(V3(4.2 * side, 3.2, 1));
      if (p != null && (p - at).distance < 34) {
        hits.add((9, () => _nextRoom(side)));
      }
    }
    if (hits.isEmpty) return;
    hits.sort((a, b) => a.$1.compareTo(b.$1));
    hits.first.$2();
  }

  void _go(Offset to, VoidCallback then) {
    _going = to;
    _look(to.dx);
    _arrive = then;
  }

  void _goSearch(Spot s) {
    final (o, half, _) = _place(s);
    SoundService.instance.play(GameSound.tap);
    final to = o.dy > 3
        ? Offset(o.dx, 3.45)
        : Offset(o.dx - o.dx.sign * (half + 0.4), o.dy);
    _go(to, () {
      if (!mounted) return;
      setState(() => _search(s));
    });
  }

  void _search(Spot s) {
    if (s.searched) {
      _note = const _Note(
        'Already searched',
        'You have looked here. Try somewhere else!',
        Icons.done_all_rounded,
      );
      return;
    }
    if (s.puzzle != null) {
      _box = s;
      _panel = _Panel.puzzle;
      return;
    }
    _found(game.search(s), 'You search the ${_room.props[s.slot].title}...');
  }

  void _found(Find? f, String where) {
    SoundService.instance.play(f == null ? GameSound.cardFlip : GameSound.match);
    _note = switch (f) {
      null => _Note(
        where,
        _nothing[_rnd.nextInt(_nothing.length)],
        Icons.search_off_rounded,
      ),
      Clue c => _Note(
        'CLUE! ${c.trait.clueName}',
        '${c.trait.clueText(c.value)} But is it real, or a trick? The lab can check.',
        Icons.fingerprint_rounded,
        const Color(0xFFC4EDCF),
      ),
      SecretItem i => _Note(
        'A SECRET! ${i.owner.item}',
        '${i.owner.itemHint} Whose is it? Show it to the right person!',
        Icons.visibility_rounded,
        const Color(0xFFE3D4F7),
      ),
      Proof p => _Note(
        'PROOF! A camera photo',
        'It shows ${p.innocent.name} somewhere else at 8 o\'clock. You cross them off!',
        Icons.photo_camera_rounded,
        const Color(0xFFC4EDCF),
      ),
    };
  }

  void _goTalk(Person p) {
    SoundService.instance.play(GameSound.tap);
    final o = _spotOf(p);
    _go(Offset(o.dx, o.dy - 0.95), () {
      if (!mounted) return;
      setState(() {
        talk = p;
        _asked = null;
        _say(p.who.hello);
        _panel = _Panel.talk;
      });
    });
  }

  void _say(String line) {
    _line = line;
    _talkTime = 0.6 + line.length * 0.03;
  }

  void _nextRoom(int by) => _enter((game.room + by) % 5, from: by);

  void _enter(int r, {int from = 0}) {
    SoundService.instance.play(GameSound.cardFlip);
    setState(() {
      game.goTo(r);
      _panel = _Panel.none;
      talk = null;
      _arrive = null;
      me = Offset(from == 0 ? 0 : -from * 3.4, from == 0 ? 0.2 : 3.0);
      _going = const Offset(0, 0.8);
      _look(0);
      _camX = _camGoal;
    });
  }

  // --- Talking -------------------------------------------------------------

  void _ask(Question q) {
    SoundService.instance.play(GameSound.tap);
    setState(() {
      _asked = q;
      _say(game.ask(talk!, q));
    });
  }

  void _callLie() {
    final p = talk!;
    setState(() {
      if (game.callLie(p, _asked!)) {
        SoundService.instance.play(GameSound.match);
        _say(game.answer(p, _asked!));
      } else {
        SoundService.instance.play(GameSound.noMatch);
        _say('How RUDE! That was the truth! (-$kWrongLieCost min)');
        _asked = null;
      }
    });
  }

  void _show(SecretItem i) {
    final p = talk!;
    setState(() {
      _panel = _Panel.talk;
      _asked = null;
      if (game.show(p, i)) {
        SoundService.instance.play(GameSound.levelComplete);
        _say(game.confession(p));
      } else {
        SoundService.instance.play(GameSound.noMatch);
        _say('That is not mine! I have never seen it before. (-$kWrongEvidenceCost min)');
      }
    });
  }

  void _accuse(Person p) {
    setState(() {
      if (game.accuse(p)) {
        SoundService.instance.play(GameSound.levelComplete);
        talk = null;
        _panel = _Panel.chase;
        if (!_saved) {
          _saved = true;
          final save = SaveService.instance;
          save.saveHighScore(kDetectiveId, save.getHighScore(kDetectiveId) + 1);
        }
      } else {
        SoundService.instance.play(GameSound.levelFail);
        _panel = _Panel.none;
        talk = null;
        _note = _Note(
          'WRONG!',
          '${p.who.name} did not do it! While you say sorry, the real thief gets $kWrongAccuseCost minutes closer to escaping.',
          Icons.sentiment_very_dissatisfied_rounded,
          const Color(0xFFF6B5B0),
        );
      }
    });
  }

  void _open(_Panel p, [NotebookUse use = NotebookUse.read]) {
    SoundService.instance.play(GameSound.tap);
    setState(() {
      _back = _panel;
      _use = use;
      _panel = p;
    });
  }

  // --- Building ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Out of time? The thief has gone, once you've read the last message.
    if (game.result == CaseResult.escaped &&
        _note == null &&
        _panel != _Panel.end) {
      _panel = _Panel.end;
      talk = null;
      SoundService.instance.play(GameSound.gameOver);
    }
    return Scaffold(
      backgroundColor: kNight,
      body: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          if (size != _size) {
            _size = size;
            _look(_camGoal);
          }
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _tap(d.localPosition),
                  onPanUpdate: (d) {
                    if (_panel == _Panel.none) {
                      if (!_dragged) setState(() => _dragged = true);
                      _look(_camGoal - d.delta.dx / _scale);
                    }
                  },
                  child: CustomPaint(painter: _RoomPainter(this)),
                ),
              ),
              Positioned.fill(child: SafeArea(child: _controls())),
            ],
          );
        },
      ),
    );
  }

  Widget _controls() {
    switch (_panel) {
      case _Panel.intro:
        return _middle(_intro());
      case _Panel.chase:
        return DetectiveChase(
          thief: lookOf(game.thief.who),
          name: game.thief.who.name,
          seed: seed,
          onDone: (byYou) {
            SoundService.instance.play(GameSound.win);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() {
                _caughtByYou = byYou;
                _panel = _Panel.end;
              });
            });
          },
        );
      case _Panel.end:
        return _middle(_end());
      case _Panel.leave:
        return _middle(_leave());
      case _Panel.puzzle:
        return _middle(_puzzle());
      case _Panel.map:
        return _middle(_map());
      case _Panel.notebook:
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: DetectiveNotebook(
                game: game,
                use: _use,
                notes: _notes,
                onClose: () => setState(() => _panel = _back),
                onLab: (c) => setState(() {
                  SoundService.instance.play(
                    game.test(c) ? GameSound.match : GameSound.noMatch,
                  );
                }),
                onShow: _show,
                onAccuse: _accuse,
              ),
            ),
          ),
        );
      case _Panel.talk:
      case _Panel.none:
        return Column(
          children: [
            _topBar(),
            if (_panel == _Panel.none) ...[
              Align(
                alignment: _wide ? const Alignment(-0.97, 0) : Alignment.center,
                heightFactor: 1,
                child: _roomName(),
              ),
              if (!_dragged && _camLimit > 0.5)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    '< drag to look around >',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
            Expanded(
              child: _panel == _Panel.talk
                  ? _talkPanel()
                  : _note != null
                  ? Align(alignment: Alignment.bottomCenter, child: _noteCard())
                  : _doors(),
            ),
            if (_panel == _Panel.none && _note == null) _bottomBar(),
          ],
        );
    }
  }

  Widget _middle(Widget child) => Container(
    color: const Color(0x99000000),
    alignment: Alignment.center,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: child,
      ),
    ),
  );

  Widget _topBar() {
    final left = game.minutesLeft;
    final late = left <= 45;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          IconButton(
            key: const Key('leave'),
            style: IconButton.styleFrom(backgroundColor: kNight),
            onPressed: () => _open(_Panel.leave),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: kLamp),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: kNight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: late ? kStop : kLamp, width: 2),
              ),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${DetectiveCase.clock(game.time)}  ·  thief escapes in ${_howLong(left)}',
                      style: TextStyle(
                        color: late ? const Color(0xFFFF9B9E) : Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: left / (kMidnight - game.startTime),
                      minHeight: 6,
                      color: late ? kStop : kLamp,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            style: IconButton.styleFrom(backgroundColor: kNight),
            onPressed: () => setState(SoundService.instance.toggleMute),
            icon: Icon(
              SoundService.instance.isMuted
                  ? Icons.volume_off_rounded
                  : Icons.volume_up_rounded,
              color: kLamp,
            ),
          ),
        ],
      ),
    );
  }

  String _howLong(int m) =>
      m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '$m minutes';

  Widget _roomName() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(
      color: kPaper,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: kInkBlue, width: 2),
    ),
    child: Text(
      game.place.rooms[game.room],
      key: const Key('room_name'),
      style: const TextStyle(
        color: kInkBlue,
        fontSize: 16,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _arrow(int by) => IconButton(
      key: Key(by < 0 ? 'room_left' : 'room_right'),
      tooltip: game.place.rooms[(game.room + by) % 5],
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xDD14182E),
        minimumSize: Size(46, _wide ? 46 : 60),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: () => _nextRoom(by),
      icon: Icon(
        by < 0 ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
        color: kLamp,
        size: 30,
      ),
    );

  Widget _doors() {
    // Sideways, the arrows go in the bottom bar so they don't hide anything.
    if (_wide) return const SizedBox.expand();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _arrow(-1),
            _arrow(1),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar() => _wide
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [_arrow(-1), Expanded(child: _buttons()), _arrow(1)],
          ),
        )
      : _buttons();

  Widget _buttons() => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: CaseButton(
                'Map',
                key: const Key('map'),
                icon: Icons.map_rounded,
                size: 14,
                onTap: () => _open(_Panel.map),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 3,
              child: CaseButton(
                'Notebook (${game.notebook.length})',
                key: const Key('notebook'),
                icon: Icons.menu_book_rounded,
                size: 14,
                onTap: () => _open(_Panel.notebook),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: CaseButton(
                'Accuse!',
                key: const Key('accuse'),
                color: kStop,
                textColor: Colors.white,
                size: 14,
                onTap: () => _open(_Panel.notebook, NotebookUse.accuse),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _noteCard() {
    final n = _note!;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: PaperCard(
            color: n.color,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(n.icon, size: 38, color: kInkBlue),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            n.title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(n.text),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CaseButton(
                  'OK',
                  key: const Key('note_ok'),
                  onTap: () => setState(() => _note = null),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _talkPanel() {
    final p = talk!;
    final canCall = _asked != null &&
        _asked != Question.about &&
        !p.caught.contains(_asked) &&
        !p.confessed;
    Widget q(Question q, String text) => CaseButton(
      text,
      key: Key('ask_${q.name}'),
      size: 14,
      done: p.asked.contains(q),
      color: Colors.white,
      onTap: () => _ask(q),
    );
    final panel = PaperCard(
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(p.who.name, style: kTitleInk),
            Text(
              p.who.job,
              style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              constraints: const BoxConstraints(minHeight: 64),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '"$_line"',
                key: const Key('line'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (canCall) ...[
              const SizedBox(height: 8),
              CaseButton(
                "THAT'S A LIE!",
                key: const Key('lie'),
                icon: Icons.pan_tool_alt_rounded,
                color: kStop,
                textColor: Colors.white,
                onTap: _callLie,
              ),
            ],
            const SizedBox(height: 10),
            q(Question.where, 'Where were you at 8 o\'clock?'),
            const SizedBox(height: 8),
            q(Question.about, 'Tell me about yourself'),
            const SizedBox(height: 8),
            q(Question.saw, 'Did you see anything?'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: CaseButton(
                    'Show a secret',
                    key: const Key('show'),
                    size: 14,
                    icon: Icons.visibility_rounded,
                    onTap: () => _open(_Panel.notebook, NotebookUse.show),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CaseButton(
                    'Goodbye',
                    key: const Key('bye'),
                    size: 14,
                    color: kPaperDark,
                    onTap: () => setState(() {
                      _panel = _Panel.none;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => Align(
        alignment: _wide ? Alignment.centerRight : Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _wide ? box.maxWidth * 0.52 : 520,
            maxHeight: _wide ? box.maxHeight : _size.height * 0.54,
          ),
          child: Padding(padding: const EdgeInsets.all(8), child: panel),
        ),
      ),
    );
  }

  Widget _intro() => PaperCard(
    child: Column(
      children: [
        const Text(
          'THE NOSY NEWS',
          style: TextStyle(
            fontSize: 15,
            letterSpacing: 4,
            fontWeight: FontWeight.w900,
          ),
        ),
        const Divider(color: kInkBlue, thickness: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            game.place.headline,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 130,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF3A3560),
            borderRadius: BorderRadius.circular(10),
          ),
          child: RepaintBoundary(
            child: ValueListenableBuilder<double>(
              valueListenable: _clock,
              builder: (context, t, _) =>
                  CustomPaint(painter: TreasurePainter(game.place.id, t)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'The ${game.place.treasure} was stolen from ${game.place.name} at 8 o\'clock tonight! '
          'One of ${game.people.length} people took it, and they will escape at MIDNIGHT.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        const _Tip(Icons.search_rounded, 'Tap furniture to search. Everything you do uses up time.'),
        const _Tip(Icons.chat_rounded, 'Tap people to ask questions. Fibbers look shifty!'),
        const _Tip(Icons.science_rounded, 'Some clues are tricks. Test them in the lab.'),
        const _Tip(Icons.visibility_rounded, 'Everybody has a secret. Find it to see if they are innocent.'),
        const SizedBox(height: 10),
        CaseButton(
          'Start detecting!',
          key: const Key('start'),
          size: 18,
          onTap: () => _open(_Panel.none),
        ),
        const SizedBox(height: 4),
      ],
    ),
  );

  Widget _map() => PaperCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(game.place.name, style: kTitleInk)),
            IconButton(
              onPressed: () => _open(_Panel.none),
              icon: const Icon(Icons.close_rounded, color: kInkBlue),
            ),
          ],
        ),
        const Text('Going to another room takes $kMoveCost minutes.'),
        const SizedBox(height: 10),
        for (var r = 0; r < 5; r++)
          GestureDetector(
            key: Key('goto_$r'),
            onTap: r == game.room
                ? () => _open(_Panel.none)
                : () => _enter(r),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color.lerp(
                  kRoomLooks[game.place.id]![r].wall,
                  Colors.white,
                  0.55,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: kInkBlue,
                  width: r == game.room ? 4 : 1.5,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.place.rooms[r] +
                              (r == game.room ? ' (you are here)' : ''),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          '${game.spotsIn(r).where((s) => s.searched).length} of ${game.spotsIn(r).length} places searched',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  for (final p in game.inRoom(r))
                    SizedBox(
                      width: 38,
                      height: 44,
                      child: CustomPaint(
                        painter: FacePainter(
                          lookOf(p.who),
                          scarf: kTraitColours[p.traits[Trait.scarf]],
                          crossed: p.crossedOff,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _puzzle() => DetectivePuzzle(
    kind: _box!.puzzle!,
    seed: seed + game.spots.indexOf(_box!),
    onClose: () => setState(() => _panel = _Panel.none),
    onWrong: () {
      SoundService.instance.play(GameSound.noMatch);
      setState(() => game.spend(kWrongPuzzleCost));
    },
    onSolved: () => setState(() {
      _panel = _Panel.none;
      _found(game.search(_box!), 'You open the box...');
    }),
  );

  Widget _leave() => PaperCard(
    child: Column(
      children: [
        const Text('Leave this case?', style: kTitleInk),
        const SizedBox(height: 6),
        const Text(
          'The thief will get away and you will have to start a new case.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        CaseButton(
          'Keep detecting',
          onTap: () => setState(() => _panel = _back),
        ),
        const SizedBox(height: 10),
        CaseButton(
          'Leave',
          key: const Key('really_leave'),
          color: kPaperDark,
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 4),
      ],
    ),
  );

  Widget _end() {
    final won = game.result == CaseResult.solved;
    final t = game.thief;
    final solved = SaveService.instance.getHighScore(kDetectiveId);
    final next = casesToNextRank(solved);
    return PaperCard(
      child: Column(
        children: [
          Text(
            won ? 'CASE SOLVED!' : 'THE THIEF GOT AWAY!',
            textAlign: TextAlign.center,
            key: const Key('end_title'),
            style: kTitleInk.copyWith(fontSize: 26, color: won ? kGo : kStop),
          ),
          const SizedBox(height: 8),
          if (won)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < game.stars ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 46,
                    color: i < game.stars ? const Color(0xFFF5A800) : kInkBlue,
                  ),
              ],
            ),
          Container(
            height: 170,
            width: 150,
            margin: const EdgeInsets.symmetric(vertical: 8),
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: const Color(0xFFBFD7EA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kInkBlue, width: 3),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: FacePainter(
                      lookOf(t.who),
                      whole: true,
                      scarf: kTraitColours[t.traits[Trait.scarf]],
                    ),
                  ),
                ),
                if (won)
                  // Behind bars!
                  Positioned.fill(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var i = 0; i < 5; i++)
                          Container(width: 6, color: const Color(0xFF546E7A)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Text(
            won
                ? '${t.who.name} stole the ${game.place.treasure}! '
                      '${_caughtByYou ? 'You caught them all by yourself!' : 'The police caught them at the gate.'}'
                : 'It was ${t.who.name} all along, and now the ${game.place.treasure} is gone. '
                      'You will get them next time, detective!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            [
              'You are a ${detectiveRank(solved)}.',
              if (next != null)
                'Solve $next more ${next == 1 ? 'case' : 'cases'} to rank up!',
            ].join(' '),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          CaseButton(
            'New case',
            key: const Key('new_case'),
            size: 17,
            onTap: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => DetectiveGameScreen(
                  place: kPlaces[(kPlaces.indexOf(game.place) + 1) % kPlaces.length],
                  difficulty: widget.difficulty,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          CaseButton(
            'Back to the office',
            color: kPaperDark,
            onTap: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Tip(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Row(
      children: [
        Icon(icon, size: 22, color: kInkBlue),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}

// ===========================================================================
// Painting the room.
// ===========================================================================

class _RoomPainter extends CustomPainter {
  final DetectiveGameState st;
  _RoomPainter(this.st) : super(repaint: st._clock);

  @override
  void paint(Canvas canvas, Size size) {
    if (st._panel == _Panel.chase) return;
    final g = st.game;
    final t = st._clock.value;
    final room = st._room;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = room.outside
            ? room.wall
            : Color.lerp(room.wall, kNight, 0.75)!,
    );
    final s = st.scene();
    addRoom(s, room, g.room);
    for (final (i, p) in room.props.indexed) {
      addProp(s, p, kPropSpots[i].dx, kPropSpots[i].dy, t);
    }
    final spots = g.spotsIn(g.room);
    for (final sp in spots) {
      if (sp.slot < 0) {
        addLockedBox(s, kBoxSpot.dx, kBoxSpot.dy, sp.searched, t);
      }
    }
    final talking = st._panel == _Panel.talk ? st.talk : null;
    final close = st._zoom > 0.5;
    var shifty = false;
    for (final (i, p) in g.inRoom(g.room).indexed) {
      final o = kPeopleSpots[i.clamp(0, 1)];
      final me = st.talk == p && close;
      if (close && !me) continue;
      final lying = talking == p &&
          st._asked != null &&
          p.lyingAbout(st._asked!);
      if (lying) shifty = true;
      addDetectivePerson(
        s,
        lookOf(p.who),
        o.dx,
        o.dy,
        -pi / 2 + sin(t * 0.7 + i * 2) * (me ? 0.06 : 0.3),
        time: t + i * 1.7,
        eyes: lying ? sin(t * 7).sign : sin(t * 0.9 + i) * 0.35,
        talking: talking == p && st._talkTime > 0,
        scarf: kTraitColours[p.traits[Trait.scarf]],
      );
    }
    if (!close) {
      addDetectivePerson(
        s,
        kDetectiveLook,
        st.me.dx,
        st.me.dy,
        st._angle,
        walk: st._walk,
        time: t,
      );
    }
    s.draw(canvas);
    if (shifty && close && g.difficulty < 2) _sweat(canvas, s, t);
    if (st._panel != _Panel.none || st._note != null || st._zoom > 0.1) return;

    // What you can tap.
    for (final sp in spots) {
      final (o, _, high) = st._place(sp);
      final bob = sin(t * 3 + sp.slot) * 0.05;
      var at = s.project(V3(o.dx, o.dy - 0.2, min(2.75, high + 0.25) + bob));
      if (at == null) continue;
      at = Offset(at.dx, max(at.dy, st._wide ? 78 : 120));
      if (sp.searched) {
        _badge(canvas, at, Icons.check_rounded, kGo, Colors.white, 9);
      } else if (sp.puzzle != null) {
        _badge(canvas, at, Icons.lock_rounded, kStop, Colors.white, 15);
      } else {
        _badge(canvas, at, Icons.search_rounded, kLamp, kInkBlue, 13);
        // On Easy, good hiding places twinkle.
        if (g.difficulty == 0 && sp.find != null) _twinkle(canvas, at, t);
      }
    }
    for (final (i, p) in g.inRoom(g.room).indexed) {
      final o = kPeopleSpots[i.clamp(0, 1)];
      final at = s.project(V3(o.dx, o.dy, 2.12 * lookOf(p.who).size + 0.12));
      if (at == null) continue;
      final hat = lookOf(p.who).hat == Hat.chef || lookOf(p.who).hat == Hat.top;
      _name(canvas, at - Offset(0, hat ? 16 : 0), p.who.name, p.crossedOff);
    }
  }

  void _badge(Canvas c, Offset at, IconData icon, Color bg, Color fg, double r) {
    c.drawCircle(at + const Offset(0, 2), r + 2, Paint()..color = kInkBlue);
    c.drawCircle(at, r + 1.5, Paint()..color = kInkBlue);
    c.drawCircle(at, r, Paint()..color = bg);
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: r * 1.45,
          color: fg,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  void _twinkle(Canvas c, Offset at, double t) {
    for (var i = 0; i < 3; i++) {
      final k = (t * 0.8 + i / 3) % 1;
      final a = i * 2.1 + 0.6;
      final p = at + Offset(cos(a) * 25, sin(a) * 18 + 4);
      final r = sin(k * pi) * 7;
      final path = Path();
      for (var j = 0; j < 8; j++) {
        final q = p + Offset.fromDirection(j * pi / 4, j.isEven ? r : r * 0.3);
        j == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      c.drawPath(path..close(), Paint()..color = Colors.white);
    }
  }

  void _name(Canvas c, Offset at, String name, bool out) {
    final tp = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12.5,
          color: out ? const Color(0xFF8A7F67) : kInkBlue,
          fontWeight: FontWeight.w800,
          decoration: out ? TextDecoration.lineThrough : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: at, width: tp.width + 14, height: tp.height + 8),
      const Radius.circular(10),
    );
    c.drawRRect(r.inflate(2), Paint()..color = kInkBlue);
    c.drawRRect(r, Paint()..color = Colors.white);
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  void _sweat(Canvas c, Scene3D s, double t) {
    final p = st.talk!;
    final o = st._spotOf(p);
    final m = lookOf(p.who).size;
    for (var i = 0; i < 3; i++) {
      final k = (t * 0.9 + i / 3) % 1;
      final side = i == 1 ? -1 : 1;
      final at = s.project(
        V3(o.dx + side * 0.2 * m, o.dy - 0.24, (1.56 - k * 0.3 - i * 0.03) * m),
      );
      if (at == null) continue;
      final r = 5.0 + st._size.shortestSide / 130;
      final drop = Path()
        ..moveTo(at.dx, at.dy - r * 1.8)
        ..quadraticBezierTo(at.dx + r * 1.3, at.dy, at.dx, at.dy + r)
        ..quadraticBezierTo(at.dx - r * 1.3, at.dy, at.dx, at.dy - r * 1.8);
      c.drawPath(drop, Paint()..color = const Color(0xFF4FC3F7).withValues(alpha: 1 - k * 0.6));
    }
  }

  @override
  bool shouldRepaint(_RoomPainter old) => true;
}
