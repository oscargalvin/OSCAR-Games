import 'package:flutter/material.dart';

import 'detective_3d.dart';
import 'detective_case.dart';
import 'detective_ui.dart';

/// What you can do with the notebook when it's opened.
enum NotebookUse { read, show, accuse }

/// The detective's notebook: suspects, clues, what people said, and your
/// own notes. Also used to pick a secret to show and who to accuse.
class DetectiveNotebook extends StatefulWidget {
  final DetectiveCase game;
  final NotebookUse use;
  final TextEditingController notes;
  final VoidCallback onClose;
  final void Function(Clue) onLab;
  final void Function(SecretItem) onShow;
  final void Function(Person) onAccuse, onVisit;
  const DetectiveNotebook({
    super.key,
    required this.game,
    required this.use,
    required this.notes,
    required this.onClose,
    required this.onLab,
    required this.onShow,
    required this.onAccuse,
    required this.onVisit,
  });

  @override
  State<DetectiveNotebook> createState() => _DetectiveNotebookState();
}

class _DetectiveNotebookState extends State<DetectiveNotebook> {
  late int _tab = widget.use == NotebookUse.show ? 1 : 0;

  DetectiveCase get g => widget.game;

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.use) {
      NotebookUse.read => 'Notebook',
      NotebookUse.show => 'Show them what?',
      NotebookUse.accuse => 'Who did it?',
    };
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book_rounded, color: kInkBlue),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: kTitleInk)),
              IconButton(
                key: const Key('notebook_close'),
                onPressed: widget.onClose,
                icon: const Icon(Icons.close_rounded, color: kInkBlue),
              ),
            ],
          ),
          if (widget.use == NotebookUse.read)
            Row(
              children: [
                for (final (i, t) in [
                  'Suspects',
                  'Clues',
                  'Said',
                  'Notes',
                ].indexed)
                  Expanded(
                    child: GestureDetector(
                      key: Key('tab_$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _tab = i),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _tab == i ? kLamp : kPaperDark,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(10),
                          ),
                          border: Border.all(color: kInkBlue, width: 1.5),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            t,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          if (widget.use == NotebookUse.accuse)
            const Text(
              'Think hard! You only get ONE go.',
              style: TextStyle(color: kStop, fontWeight: FontWeight.w800),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10),
              children: switch (_tab) {
                0 => _suspects(),
                1 => _clues(),
                2 => _said(),
                _ => _notes(),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Widget child, {Color color = Colors.white, Key? key}) =>
      Container(
        key: key,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kInkBlue, width: 1.5),
        ),
        child: child,
      );

  Widget _chip(String t, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
    child: Text(
      t,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
    ),
  );

  /// On Easy and Medium the notebook colours in facts that match a clue.
  Color _factColour(Person p, Trait t) {
    if (g.difficulty == 2) return kPaperDark;
    for (final c in g.clues) {
      if (c.trait != t || (c.tested && c.trick)) continue;
      return p.traits[t] == c.value
          ? const Color(0xFFA5E3B5)
          : const Color(0xFFF6B5B0);
    }
    return kPaperDark;
  }

  List<Widget> _suspects() => [
    if (widget.use == NotebookUse.read)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          g.difficulty == 2
              ? 'Facts here are always true. Cross off people who did not do it.'
              : 'Facts here are always true. Green ones match a clue, red ones do not.',
          style: const TextStyle(fontSize: 13),
        ),
      ),
    for (final p in g.people)
      _row(
        color: p.crossedOff ? const Color(0xFFD9D2C3) : Colors.white,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 58,
              height: 72,
              child: ClipRect(
                child: CustomPaint(
                  painter: FacePainter(
                    lookOf(p.who),
                    scarf: kTraitColours[p.traits[Trait.scarf]],
                    crossed: p.crossedOff,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.who.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      decoration: p.crossedOff
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  Text(
                    'In the ${g.roomName(p.room)}'
                    '${p.asked.isEmpty ? ' · not questioned yet' : ''}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final t in Trait.values)
                        if (t.visible || p.asked.contains(Question.about))
                          _chip('${t.label}: ${p.traits[t]}', _factColour(p, t))
                        else
                          _chip('${t.label}: ?', kPaperDark),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (widget.use == NotebookUse.accuse)
                    CaseButton(
                      'It was you!',
                      key: Key('accuse_${p.who.id}'),
                      color: kStop,
                      textColor: Colors.white,
                      onTap: () => widget.onAccuse(p),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        CaseButton(
                          'Go and talk',
                          key: Key('visit_${p.who.id}'),
                          icon: Icons.chat_rounded,
                          size: 13,
                          onTap: () => widget.onVisit(p),
                        ),
                        CaseButton(
                          p.crossedOff ? 'Un-cross' : 'Cross off',
                          key: Key('cross_${p.who.id}'),
                          icon: p.crossedOff
                              ? Icons.undo_rounded
                              : Icons.close_rounded,
                          color: kPaperDark,
                          size: 13,
                          onTap: () =>
                              setState(() => p.crossedOff = !p.crossedOff),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
  ];

  List<Widget> _clues() {
    final showing = widget.use == NotebookUse.show;
    final finds = showing
        ? g.notebook.whereType<SecretItem>().where((s) => !s.shown).toList()
        : g.notebook;
    if (finds.isEmpty) {
      return [
        const SizedBox(height: 20),
        Text(
          showing
              ? 'You have not found anybody\'s secret yet. Search the furniture!'
              : 'No clues yet. Tap the furniture to search it!',
          textAlign: TextAlign.center,
        ),
      ];
    }
    return [for (final f in finds) _find(f, showing)];
  }

  Widget _find(Find f, bool showing) {
    final (icon, title, text, colour) = switch (f) {
      Clue c => (
        switch (c.trait) {
          Trait.hair => Icons.face_rounded,
          Trait.scarf => Icons.gesture_rounded,
          Trait.shoes => Icons.directions_walk_rounded,
          Trait.snack => Icons.cookie_rounded,
          Trait.hand => Icons.back_hand_rounded,
        },
        c.trait.clueName,
        c.tested && c.trick
            ? 'TRICK! ${c.trait.trickText}'
            : c.trait.clueText(c.value),
        !c.tested
            ? Colors.white
            : c.trick
            ? const Color(0xFFF6B5B0)
            : const Color(0xFFC4EDCF),
      ),
      SecretItem s => (
        Icons.visibility_rounded,
        s.owner.item,
        s.shown
            ? '${s.owner.name}\'s secret.'
            : 'Whose secret is this? ${s.owner.itemHint}',
        const Color(0xFFE3D4F7),
      ),
      Proof p => (
        Icons.photo_camera_rounded,
        'Camera photo',
        'It shows ${p.innocent.name} somewhere else at 9 o\'clock. Not the thief!',
        const Color(0xFFC4EDCF),
      ),
    };
    return _row(
      color: colour,
      Row(
        children: [
          Icon(icon, size: 32, color: kInkBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                Text(text, style: const TextStyle(fontSize: 14)),
                if (f is Clue && !f.tested) ...[
                  const SizedBox(height: 6),
                  CaseButton(
                    'Lab test: is it real? (${g.labCost} min)',
                    key: Key('lab_${f.trait.name}'),
                    icon: Icons.science_rounded,
                    size: 13,
                    onTap: () {
                      widget.onLab(f);
                      setState(() {});
                    },
                  ),
                ],
                if (f is Clue && f.tested && !f.trick)
                  const Text(
                    'The lab says this is REAL.',
                    style: TextStyle(color: kGo, fontWeight: FontWeight.w800),
                  ),
                if (showing && f is SecretItem) ...[
                  const SizedBox(height: 6),
                  CaseButton(
                    'Is this yours?',
                    key: Key('show_${f.owner.id}'),
                    onTap: () => widget.onShow(f),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _said() {
    final out = <Widget>[];
    for (final p in g.people) {
      final qs = [
        for (final q in Question.values)
          if (p.asked.contains(q)) q,
      ];
      if (qs.isEmpty) continue;
      out.add(
        _row(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.who.name,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              for (final q in qs)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '"${g.answer(p, q)}"',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              if (p.caught.isNotEmpty)
                const Text(
                  'You caught them FIBBING!',
                  style: TextStyle(color: kStop, fontWeight: FontWeight.w800),
                ),
              if (p.confessed)
                Text(
                  p.thief
                      ? 'They told you their secret, but not where they were...'
                      : 'They told you their secret. They were busy, so it was not them!',
                  style: const TextStyle(
                    color: kGo,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (out.isEmpty) {
      return const [
        SizedBox(height: 20),
        Text(
          'You have not asked anybody anything yet. Tap people to talk to them!',
          textAlign: TextAlign.center,
        ),
      ];
    }
    return [
      const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Text(
          'Alone in the same room at 9? One of them is fibbing! With a friend at 8? Check that the friend agrees!',
          style: TextStyle(fontSize: 13),
        ),
      ),
      ...out,
    ];
  }

  List<Widget> _notes() => [
    TextField(
      key: const Key('my_notes'),
      controller: widget.notes,
      maxLines: 9,
      style: const TextStyle(color: kInkBlue, fontSize: 16, height: 1.5),
      cursorColor: kInkBlue,
      decoration: InputDecoration(
        hintText: 'Write your own detective notes here...',
        hintStyle: const TextStyle(color: Color(0xFF8A7F67)),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  ];
}
