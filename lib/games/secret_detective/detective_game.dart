import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../services/save_service.dart';
import '../../services/sound_service.dart';
import '../../widgets/full_screen_game.dart';
import '../boost_ball/boost_ball_3d.dart' show V3;
import '../outplay/outplay_3d.dart' show Scene3D;
import 'detective_3d.dart';
import 'detective_case.dart';
import 'detective_arrest.dart';
import 'detective_chat.dart';
import 'detective_notebook.dart';
import 'detective_puzzles.dart';
import 'detective_style.dart';
import 'detective_ui.dart';
import 'detective_voice.dart';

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

enum _Panel { intro, none, talk, puzzle, notebook, map, leave, arrest, end }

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
  late final DetectiveCase game;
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
  final Look _look = myDetective;

  /// What you're chatting about: a joke, or who you're gossiping about.
  Chat? _chat;
  bool _gossip = false;
  final Map<Person, int> _chats = {};

  // Where the detective is and where they're walking.
  Offset me = const Offset(0, 0.8);
  Offset _going = const Offset(0, 0.8);
  VoidCallback? _arrive;
  double _angle = pi / 2;
  double _walk = 0;

  // The camera follows behind you. [yaw] is the way it looks.
  double yaw = pi / 2;
  double _pitch = -0.2;

  /// The walking stick: right and forwards, up to 1.
  Offset stick = Offset.zero;

  /// What the big button does here.
  (String, IconData, VoidCallback)? _prompt;
  double _zoom = 0; // 0 sees the room, 1 is close up on somebody.
  double _talkTime = 0;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    // A set seed always makes the same mystery. Otherwise, leave out the
    // people from your last few cases.
    final save = SaveService.instance;
    final fresh = widget.seed == null;
    game = DetectiveCase.make(
      place: widget.place,
      difficulty: widget.difficulty,
      seed: seed,
      pastThieves: fresh ? save.detectivePastThieves : const [],
      pastSuspects: fresh ? save.detectivePastSuspects : const [],
      lastGame: fresh ? save.detectiveLastCast : const [],
    );
    if (fresh) {
      save.saveDetectiveCast(game.thief.who.id, [
        for (final p in game.people) p.who.id,
      ]);
    }
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    hush();
    _ticker.dispose();
    _clock.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    final free = _panel == _Panel.none && _note == null;
    final push = free ? _push() : Offset.zero;
    if (push.distance > 0.1) {
      _steer(push, dt);
    } else {
      _follow(dt);
    }
    final close = _panel == _Panel.talk ||
        (_panel == _Panel.notebook && _use == NotebookUse.show);
    _zoom += ((close ? 1 : 0) - _zoom) * min(1, dt * 7);
    _talkTime = max(0, _talkTime - dt);
    final prompt = free ? _nearby() : null;
    if (prompt?.$1 != _prompt?.$1) {
      setState(() => _prompt = prompt);
    } else {
      _prompt = prompt;
    }
    _clock.value += dt;
  }

  /// The stick, or the arrow keys and WASD.
  Offset _push() {
    final keys = HardwareKeyboard.instance;
    bool on(LogicalKeyboardKey a, LogicalKeyboardKey b) =>
        keys.isLogicalKeyPressed(a) || keys.isLogicalKeyPressed(b);
    var x = stick.dx, y = stick.dy;
    if (on(LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA)) x -= 1;
    if (on(LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.keyD)) x += 1;
    if (on(LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW)) y += 1;
    if (on(LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.keyS)) y -= 1;
    final v = Offset(x, y);
    return v.distance > 1 ? v / v.distance : v;
  }

  /// Walks the way you push. Going sideways turns the camera a bit too, so
  /// you can get about with one thumb.
  void _steer(Offset push, double dt) {
    _arrive = null;
    yaw -= push.dx * dt * 1.5;
    final ahead = Offset(cos(yaw), sin(yaw));
    final right = Offset(sin(yaw), -cos(yaw));
    final v = ahead * push.dy + right * push.dx;
    me = _keepOut(me + v * (3.4 * dt));
    _going = me;
    _angle = atan2(v.dy, v.dx);
    _walk += dt * 11 * push.distance;
  }

  /// Walks to whatever you tapped.
  void _follow(double dt) {
    final gap = _going - me;
    final step = 5.0 * dt;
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
  }

  /// Stops you walking through walls, furniture and people.
  Offset _keepOut(Offset at) {
    void out(Offset mid, double r) {
      final gap = at - mid;
      if (gap.distance < r && gap.distance > 0.001) {
        at = mid + gap / gap.distance * r;
      }
    }

    for (final sp in game.spotsIn(game.room)) {
      final (o, half, _) = _place(sp);
      if (o.dy < 3) out(o, half + 0.3);
    }
    for (final p in game.inRoom(game.room)) {
      out(_spotOf(p), 0.65);
    }
    return Offset(at.dx.clamp(-3.8, 3.8), at.dy.clamp(-1.6, 3.55));
  }

  /// Where you stand to search [s].
  Offset _standAt(Spot s) {
    final (o, half, _) = _place(s);
    return o.dy > 3
        ? Offset(o.dx.clamp(-3.4, 3.4), 3.45)
        : Offset(o.dx - o.dx.sign * (half + 0.4), o.dy);
  }

  (String, IconData, VoidCallback)? _nearby() {
    (String, IconData, VoidCallback)? best;
    var far = 1e9;
    void could(double d, double reach, String text, IconData icon, VoidCallback go) {
      if (d > reach || d >= far) return;
      far = d;
      best = (text, icon, go);
    }

    for (final p in game.inRoom(game.room)) {
      could(
        (_spotOf(p) - me).distance - 0.65,
        0.9,
        'Talk to ${p.who.name}',
        Icons.chat_rounded,
        () => _goTalk(p),
      );
    }
    for (final s in game.spotsIn(game.room)) {
      if (s.searched) continue;
      could(
        (_standAt(s) - me).distance,
        1.0,
        s.slot < 0
            ? 'Open the locked box'
            : 'Search the ${_room.props[s.slot].title}',
        s.slot < 0 ? Icons.lock_rounded : Icons.search_rounded,
        () => _goSearch(s),
      );
    }
    for (final side in [-1, 1]) {
      could(
        (Offset(3.8 * side, 3.2) - me).distance,
        0.9,
        'Go to the ${game.roomName((game.room + side) % game.roomCount)}',
        Icons.meeting_room_rounded,
        () => _nextRoom(side),
      );
    }
    return best;
  }

  // --- The camera ----------------------------------------------------------

  bool get _wide => _size.width > _size.height;

  Offset _spotOf(Person p) {
    final i = game.inRoom(p.room).indexOf(p);
    return kPeopleSpots[i.clamp(0, 1)];
  }

  Scene3D scene() {
    double mix(double a, double b) => a + (b - a) * _zoom;
    final w = _size.width, h = _size.height;
    final t = talk == null ? const Offset(0, 2.6) : _spotOf(talk!);
    final tall = talk == null ? 1.0 : lookOf(talk!.who).size;
    // Behind your shoulder, or face to face with somebody.
    final eye = V3(
      mix(me.dx - cos(yaw) * 3.3, t.dx),
      mix(me.dy - sin(yaw) * 3.3, t.dy - 3.4),
      mix(2.3, 1.5 * tall),
    );
    final fwd = V3(mix(cos(yaw), 0), mix(sin(yaw), 1), mix(_pitch, -0.07));
    // Close up, they go in the part of the screen the panel leaves free.
    final face = _wide
        ? Offset(w * 0.24, h * 0.5)
        : Offset(w * 0.5, h * 0.3);
    final near = 3.4 * (_wide ? min(w * 0.26, h * 0.42) : min(w * 0.45, h * 0.24));
    final focal = _wide ? h * 0.95 : max(h * 0.56, w * 0.85);
    return Scene3D(
      eye,
      fwd,
      mix(focal, near),
      Offset(mix(w / 2, face.dx), mix(h * (_wide ? 0.5 : 0.46), face.dy)),
      fogFar: 1e9,
      fogMax: 0,
    )..decalsInOrder = true;
  }

  /// Whether something at [at] would be right in front of the camera.
  bool blocks(Scene3D s, Offset at) => s.depthOf(V3(at.dx, at.dy, 1)) < 1.5;

  Rect? _bounds(Scene3D s, Offset at, double half, double high) {
    Rect? r;
    for (final dx in [-half, half]) {
      for (final dy in [-0.3, 0.3]) {
        for (final z in [0.0, high]) {
          final p = s.project(V3(at.dx + dx, at.dy + dy, z));
          if (p == null) return null;
          final q = Rect.fromCircle(center: p, radius: 1);
          r = r == null ? q : r.expandToInclude(q);
        }
      }
    }
    return r;
  }

  RoomLook _lookOf(int r) => kRoomLooks[game.place.id]![game.roomIds[r]];
  RoomLook get _room => _lookOf(game.room);

  /// Where [s] is on the floor, and how big it is.
  (Offset, double, double) _place(Spot s) {
    if (s.slot < 0) return (kBoxSpot, 0.45, 0.95);
    final p = _room.props[s.slot];
    return (kPropSpots[s.slot], p.half, p.high);
  }

  /// The middle of somebody, and of a place to search (for tests).
  V3 personPoint(Person p) => V3(_spotOf(p).dx, _spotOf(p).dy, 1);
  void walkTo(Offset to) => _going = to;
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
        hits.add((s.depthOf(V3(spot.dx, spot.dy, 1)), () => _goTalk(p)));
      }
    }
    for (final sp in game.spotsIn(game.room)) {
      final (o, half, high) = _place(sp);
      final r = _bounds(s, o, half, high);
      if (r != null && !blocks(s, o) && r.inflate(6).contains(at)) {
        hits.add((s.depthOf(V3(o.dx, o.dy, 1)), () => _goSearch(sp)));
      }
    }
    for (final side in [-1, 1]) {
      final p = s.project(V3(4.2 * side, 3.2, 1));
      if (p != null && (p - at).distance < 50) {
        hits.add((90, () => _nextRoom(side)));
      }
    }
    if (hits.isEmpty) return;
    hits.sort((a, b) => a.$1.compareTo(b.$1));
    hits.first.$2();
  }

  void _go(Offset to, VoidCallback then) {
    stick = Offset.zero;
    _going = to;
    _arrive = then;
  }

  void _goSearch(Spot s) {
    final (o, _, _) = _place(s);
    SoundService.instance.play(GameSound.tap);
    _go(_standAt(s), () {
      if (!mounted) return;
      _angle = atan2(o.dy - me.dy, o.dx - me.dx);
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
        'It shows ${p.innocent.name} somewhere else at 9 o\'clock. You cross them off!',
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
      yaw = pi / 2;
      setState(() {
        talk = p;
        _asked = null;
        _chat = null;
        _gossip = false;
        _say(game.meet(p));
        _panel = _Panel.talk;
      });
    });
  }

  void _say(String line) {
    _line = line;
    _talkTime = 0.6 + line.length * 0.05;
    if (!SoundService.instance.isMuted) sayAloud(talk!.who.id, line);
  }

  /// Goes straight to somebody and starts talking.
  void _visit(Person p) {
    if (p.room == game.room) {
      setState(() {
        _panel = _Panel.none;
        talk = null;
      });
    } else {
      _enter(p.room);
    }
    if (game.result == CaseResult.playing) _goTalk(p);
  }

  void _startChat() {
    final p = talk!;
    final all = kChats[p.who.id]!;
    final n = _chats[p] ?? 0;
    _chats[p] = n + 1;
    setState(() {
      _asked = null;
      _chat = all[n % all.length];
      _say(_chat!.line);
    });
  }

  void _reply(String then) => setState(() {
    _chat = null;
    _say(then);
  });

  void _nextRoom(int by) => _enter((game.room + by) % game.roomCount, from: by);

  void _enter(int r, {int from = 0}) {
    SoundService.instance.play(GameSound.cardFlip);
    setState(() {
      game.goTo(r);
      _panel = _Panel.none;
      talk = null;
      _arrive = null;
      me = Offset(from == 0 ? 0 : -from * 3.4, from == 0 ? 0.2 : 3.0);
      _going = const Offset(0, 0.6);
      yaw = pi / 2;
      _pitch = -0.2;
      stick = Offset.zero;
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
    hush();
    setState(() {
      if (game.accuse(p)) {
        final save = SaveService.instance;
        save.saveHighScore(kDetectiveId, save.getHighScore(kDetectiveId) + 1);
      }
      talk = null;
      _panel = _Panel.arrest;
    });
  }

  void _open(_Panel p, [NotebookUse use = NotebookUse.read]) {
    SoundService.instance.play(GameSound.tap);
    setState(() {
      stick = Offset.zero;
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
          _size = box.biggest;
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _tap(d.localPosition),
                  onPanUpdate: (d) {
                    if (_panel == _Panel.none) {
                      if (!_dragged) setState(() => _dragged = true);
                      yaw += d.delta.dx * 0.007;
                      _pitch = (_pitch + d.delta.dy * 0.003).clamp(-0.5, 0.05);
                    }
                  },
                  child: CustomPaint(painter: _RoomPainter(this)),
                ),
              ),
              Positioned.fill(
                child: _panel == _Panel.arrest
                    ? _controls()
                    : SafeArea(child: _controls()),
              ),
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
      case _Panel.arrest:
        final blamed = game.blamed!, thief = game.thief;
        return DetectiveArrest(
          me: _look,
          blamed: lookOf(blamed.who),
          blamedScarf: kTraitColours[blamed.traits[Trait.scarf]],
          blamedName: blamed.who.name,
          thief: lookOf(thief.who),
          thiefScarf: kTraitColours[thief.traits[Trait.scarf]],
          place: game.place.id,
          room: _lookOf(blamed.room),
          right: blamed.thief,
          onDone: () => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _panel = _Panel.end);
          }),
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
                onVisit: _visit,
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
              if (!_dragged)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC14182E),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Stick to walk · drag to look round · tap things',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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
            onPressed: () {
              hush();
              setState(SoundService.instance.toggleMute);
            },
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
      game.roomName(game.room),
      key: const Key('room_name'),
      style: const TextStyle(
        color: kInkBlue,
        fontSize: 16,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  /// The walking stick, and a button for whatever you're next to.
  Widget _doors() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _WalkStick(onMove: (v) => stick = v),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: Alignment.bottomRight,
            child: _prompt == null
                ? const SizedBox.shrink()
                : CaseButton(
                    _prompt!.$1,
                    key: const Key('prompt'),
                    icon: _prompt!.$2,
                    size: 16,
                    color: Colors.white,
                    onTap: () => _prompt?.$3(),
                  ),
          ),
        ),
      ],
    ),
  );

  Widget _bottomBar() => Center(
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
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: 8),
          Expanded(child: b),
        ],
      ),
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
            ...(_chat != null
                ? [
                    CaseButton(
                      _chat!.replyA,
                      key: const Key('reply_a'),
                      color: Colors.white,
                      onTap: () => _reply(_chat!.thenA),
                    ),
                    const SizedBox(height: 8),
                    CaseButton(
                      _chat!.replyB,
                      key: const Key('reply_b'),
                      color: Colors.white,
                      onTap: () => _reply(_chat!.thenB),
                    ),
                  ]
                : _gossip
                ? [
                    for (final o in game.people)
                      if (o != p)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: CaseButton(
                            o.who.name,
                            key: Key('about_${o.who.id}'),
                            color: Colors.white,
                            onTap: () => setState(() {
                              _asked = null;
                              _say(kGossip[o.who.id]!);
                            }),
                          ),
                        ),
                    CaseButton(
                      'Ask something else',
                      key: const Key('gossip_done'),
                      color: kPaperDark,
                      onTap: () => setState(() => _gossip = false),
                    ),
                  ]
                : [
                    pair(
                      q(Question.at8, 'Where were you at 8?'),
                      q(Question.at9, 'Where were you at 9?'),
                    ),
                    const SizedBox(height: 8),
                    pair(
                      q(Question.about, 'Tell me about you'),
                      q(Question.saw, 'See anything?'),
                    ),
                    const SizedBox(height: 8),
                    pair(
                      CaseButton(
                        'Know the others?',
                        key: const Key('gossip'),
                        size: 14,
                        color: Colors.white,
                        onTap: () => setState(() {
                          _asked = null;
                          _gossip = true;
                          _say('Who do you want to know about?');
                        }),
                      ),
                      CaseButton(
                        'Have a chat',
                        key: const Key('chat'),
                        size: 14,
                        icon: Icons.chat_rounded,
                        onTap: _startChat,
                      ),
                    ),
                    const SizedBox(height: 8),
                    pair(
                      CaseButton(
                        'Show a secret',
                        key: const Key('show'),
                        size: 14,
                        icon: Icons.visibility_rounded,
                        onTap: () => _open(_Panel.notebook, NotebookUse.show),
                      ),
                      CaseButton(
                        'Goodbye',
                        key: const Key('bye'),
                        size: 14,
                        color: kPaperDark,
                        onTap: () => setState(() {
                          hush();
                          _panel = _Panel.none;
                        }),
                      ),
                    ),
                  ]),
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
          'The ${game.place.treasure} was safe in ${game.place.name} at 8 o\'clock. By 9 o\'clock it was GONE! '
          'One of ${game.people.length} people took it, and they will escape at MIDNIGHT.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        const _Tip(Icons.search_rounded, 'Walk about in 3D. Tap furniture to search it. Everything uses up time.'),
        const _Tip(Icons.chat_rounded, 'Tap people to ask questions. Fibbers look shifty!'),
        const _Tip(Icons.science_rounded, 'Some clues are tricks. Test them in the lab.'),
        const _Tip(Icons.visibility_rounded, 'Everybody has a secret. Find it to see if they are innocent.'),
        const _Tip(Icons.gavel_rounded, 'You can only accuse ONE person, so be sure!'),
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
        Text('Going to another room takes ${game.moveCost} minutes.'),
        const SizedBox(height: 10),
        for (var r = 0; r < game.roomCount; r++)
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
                  _lookOf(r).wall,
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
                          game.roomName(r) +
                              (r == game.room ? ' (you are here)' : ''),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          [
                            for (final p in game.inRoom(r)) p.who.name,
                            if (game.inRoom(r).isEmpty) 'Nobody here',
                          ].join(' and '),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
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
            won
                ? 'CASE SOLVED!'
                : game.result == CaseResult.wrong
                ? 'WRONG PERSON!'
                : 'THE THIEF GOT AWAY!',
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
                      'Now they are locked up, thanks to you!'
                : '${game.blamed == null ? '' : '${game.blamed!.who.name} did not do it! '}'
                      'It was ${t.who.name} all along, and now the ${game.place.treasure} is gone. '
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

/// Push it the way you want to walk.
class _WalkStick extends StatefulWidget {
  final void Function(Offset) onMove;
  const _WalkStick({required this.onMove});

  @override
  State<_WalkStick> createState() => _WalkStickState();
}

class _WalkStickState extends State<_WalkStick> {
  static const double _r = 56;
  Offset _at = Offset.zero;

  void _move(Offset local) {
    var v = (local - const Offset(_r, _r)) / (_r * 0.75);
    if (v.distance > 1) v = v / v.distance;
    setState(() => _at = v);
    widget.onMove(Offset(v.dx, -v.dy));
  }

  void _stop() {
    setState(() => _at = Offset.zero);
    widget.onMove(Offset.zero);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const Key('stick'),
    onPanDown: (d) => _move(d.localPosition),
    onPanUpdate: (d) => _move(d.localPosition),
    onPanEnd: (_) => _stop(),
    onPanCancel: _stop,
    child: Container(
      width: _r * 2,
      height: _r * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x8814182E),
        border: Border.all(color: kLamp, width: 3),
      ),
      alignment: Alignment(_at.dx * 0.8, _at.dy * 0.8),
      child: Container(
        width: 48,
        height: 48,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: kLamp),
        child: const Icon(Icons.open_with_rounded, color: kInkBlue),
      ),
    ),
  );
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
    if (st._panel == _Panel.arrest) return;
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
      if (st.blocks(s, kPropSpots[i])) continue;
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
      if (!close && st.blocks(s, o)) continue;
      final lying = talking == p &&
          st._asked != null &&
          p.lyingAbout(st._asked!);
      if (lying) shifty = true;
      addDetectivePerson(
        s,
        lookOf(p.who),
        o.dx,
        o.dy,
        me || (st.me - o).distance > 3
            ? -pi / 2 + sin(t * 0.7 + i * 2) * (me ? 0.06 : 0.3)
            // They turn to look at you when you're near.
            : atan2(st.me.dy - o.dy, st.me.dx - o.dx),
        time: t + i * 1.7,
        eyes: lying ? sin(t * 7).sign : sin(t * 0.9 + i) * 0.35,
        talking: talking == p && st._talkTime > 0,
        scarf: kTraitColours[p.traits[Trait.scarf]],
      );
    }
    if (!close) {
      addDetectivePerson(
        s,
        st._look,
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
      if (st.blocks(s, o)) continue;
      var at = s.project(V3(o.dx, o.dy, min(2.75, high + 0.25) + bob));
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
      if (st.blocks(s, o)) continue;
      final at = s.project(V3(o.dx, o.dy, 2.12 * lookOf(p.who).size + 0.12));
      if (at == null) continue;
      final hat = const {
        Hat.chef,
        Hat.top,
        Hat.helmet,
        Hat.starry,
      }.contains(lookOf(p.who).hat);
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
