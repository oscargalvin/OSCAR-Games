import 'dart:math';

// The rules of The Secret Detective: who did it, which clues are real, who
// is fibbing and how much time is left. No drawing in here, so it can be
// tested on its own.

/// The save id. The "high score" is how many cases have been solved.
const String kDetectiveId = 'secret_detective';

/// The thief gets away at midnight. Times are minutes past 8 pm. The
/// treasure was still safe at 8, and it was taken at 9.
const int kMidnight = 240;

/// How many people there are, and how many rooms, for each level.
const List<int> kCaseSizes = [4, 6, 10];

const int kWrongLieCost = 10;
const int kWrongPuzzleCost = 5;
const int kWrongEvidenceCost = 5;

/// The five things a clue can tell you about the thief.
enum Trait { hair, scarf, shoes, snack, hand }

extension TraitInfo on Trait {
  String get label => switch (this) {
    Trait.hair => 'Hair',
    Trait.scarf => 'Scarf',
    Trait.shoes => 'Shoes',
    Trait.snack => 'Snack',
    Trait.hand => 'Hand',
  };

  List<String> get values => switch (this) {
    Trait.hair => const ['black', 'red', 'white', 'blonde'],
    Trait.scarf => const ['red', 'blue', 'green'],
    Trait.shoes => const ['stars', 'stripes', 'zigzags'],
    Trait.snack => const ['cheese', 'chocolate', 'jam'],
    Trait.hand => const ['left', 'right'],
  };

  /// You can see hair and scarves. The rest you have to ask about.
  bool get visible => this == Trait.hair || this == Trait.scarf;

  String get clueName => switch (this) {
    Trait.hair => 'A stray hair',
    Trait.scarf => 'A torn thread',
    Trait.shoes => 'A footprint',
    Trait.snack => 'Sticky crumbs',
    Trait.hand => 'A scratched lock',
  };

  String clueText(String v) => switch (this) {
    Trait.hair => 'The thief left a $v hair behind!',
    Trait.scarf => 'A $v thread from the thief\'s scarf!',
    Trait.shoes => 'The thief\'s shoes have $v on the bottom!',
    Trait.snack => 'The thief was munching $v!',
    Trait.hand => 'These scratches were made by a $v-handed thief!',
  };

  /// How the lab knows that a clue is a trick.
  String get trickText => switch (this) {
    Trait.hair => 'It is from a WIG! The price tag is still on it.',
    Trait.scarf => 'It was snipped off with scissors and put there on purpose!',
    Trait.shoes => 'Only ONE footprint in the whole room? Somebody stamped it there!',
    Trait.snack => 'These crumbs are PLASTIC. It is toy food!',
    Trait.hand => 'These scratches are drawn on with a felt-tip pen!',
  };

  String notThis(String v) => switch (this) {
    Trait.hair => 'the thief did NOT have $v hair',
    Trait.scarf => 'the thief was NOT wearing a $v scarf',
    Trait.shoes => 'the thief\'s shoes did NOT have $v on the bottom',
    Trait.snack => 'the thief was NOT eating $v',
    Trait.hand => 'the thief was NOT $v-handed',
  };
}

/// Somebody who might have done it.
class Suspect {
  final String id, name, job, hair;
  final String hello;

  /// Their embarrassing secret, and the thing that gives it away.
  final String item, itemHint, secret;
  const Suspect({
    required this.id,
    required this.name,
    required this.job,
    required this.hair,
    required this.hello,
    required this.item,
    required this.itemHint,
    required this.secret,
  });
}

const List<Suspect> kSuspects = [
  Suspect(
    id: 'crumpet',
    name: 'Lady Crumpet',
    job: 'Very posh lady',
    hair: 'white',
    hello: 'Do wipe your feet, detective.',
    item: 'Sparkly wrestling mask',
    itemHint: 'It smells of posh perfume and tea.',
    secret: 'I am a WRESTLER! They call me The Mighty Crumpet!',
  ),
  Suspect(
    id: 'pickle',
    name: 'Professor Pickle',
    job: 'Brainy scientist',
    hair: 'white',
    hello: 'Hmm? Oh! A detective! How scientific.',
    item: 'Teddy called Mr Snuggles',
    itemHint: 'He is wearing a tiny lab coat.',
    secret: 'I cannot sleep without Mr Snuggles! He is my best friend!',
  ),
  Suspect(
    id: 'bernardo',
    name: 'Chef Bernardo',
    job: 'World famous chef',
    hair: 'blonde',
    hello: 'Quick, quick! My soup is getting cold!',
    item: '100 microwave meal boxes',
    itemHint: 'Somebody has written "MY RECIPE" on them.',
    secret: 'I cannot cook! All my dinners come out of a MICROWAVE!',
  ),
  Suspect(
    id: 'custard',
    name: 'Captain Custard',
    job: 'Brave sea captain',
    hair: 'blonde',
    hello: 'Ahoy there, detective!',
    item: 'Rubber duck armbands',
    itemHint: 'They are still wet with sea water.',
    secret: 'I cannot SWIM! I wear armbands in the bath!',
  ),
  Suspect(
    id: 'violet',
    name: 'Violet Sparkle',
    job: 'Super famous singer',
    hair: 'black',
    hello: 'No photos please, darling!',
    item: 'Tape marked "press play"',
    itemHint: 'It has a beautiful song on it. And glitter.',
    secret: 'I do not really sing! I just move my mouth to a TAPE!',
  ),
  Suspect(
    id: 'bumble',
    name: 'Butler Bumble',
    job: 'Serious butler',
    hair: 'black',
    hello: 'Good evening. May I take your hat?',
    item: 'Shiny tap shoes',
    itemHint: 'They are polished very, very neatly.',
    secret: 'When nobody is looking I TAP DANCE! Tappity tap!',
  ),
  Suspect(
    id: 'doodle',
    name: 'Doctor Doodle',
    job: 'Friendly doctor',
    hair: 'red',
    hello: 'Say aaah! Sorry. Habit.',
    item: 'Chewed box of crayons',
    itemHint: 'There is a plaster stuck on the box.',
    secret: 'It was ME who drew a bottom on the wall! I love doodling!',
  ),
  Suspect(
    id: 'zoom',
    name: 'Zoe Zoom',
    job: 'Racing driver',
    hair: 'red',
    hello: 'Make it fast. I do everything fast.',
    item: 'Letter: "You failed. Again."',
    itemHint: 'It is from a driving school. It has tyre marks on it.',
    secret: 'I have failed my driving test TWELVE times!',
  ),
  Suspect(
    id: 'magnus',
    name: 'Magnus the Magnificent',
    job: 'Mysterious magician',
    hair: 'black',
    hello: 'I knew you would come. It was in the cards.',
    item: 'Book: Magic for Babies',
    itemHint: 'A playing card is keeping the page.',
    secret: 'I only know ONE trick! And I need the baby book to do it!',
  ),
  Suspect(
    id: 'gadget',
    name: 'Granny Gadget',
    job: 'Clever inventor',
    hair: 'white',
    hello: 'Mind the wires, dear.',
    item: 'Tiny hamster helmet',
    itemHint: 'It has a little spanner drawn on it.',
    secret: 'My robots are just HAMSTERS in tins! They get paid in seeds!',
  ),
  Suspect(
    id: 'pete',
    name: 'Postie Pete',
    job: 'Speedy postman',
    hair: 'red',
    hello: 'Special delivery! Oh. It is only you.',
    item: 'Pillow armour',
    itemHint: 'It has stamps stuck on it, and tiny bite marks.',
    secret: 'I am scared of tiny DOGS! I wear pillows under my uniform!',
  ),
  Suspect(
    id: 'bling',
    name: 'Baroness Bling',
    job: 'Richest lady in town',
    hair: 'blonde',
    hello: 'Do not stand so close. You will dim my sparkle.',
    item: 'Bag of plastic jewels',
    itemHint: 'The label says "Won at the fair". It smells of fancy hand cream.',
    secret: 'My jewels are PLASTIC! I won them throwing balls at coconuts!',
  ),
  Suspect(
    id: 'clank',
    name: 'Sir Clankalot',
    job: 'Brave knight',
    hair: 'blonde',
    hello: 'Halt! Who goes... oh, hello there.',
    item: 'Squeaky toy sword',
    itemHint: 'It has been polished until it shines. It goes SQUEAK.',
    secret: 'My sword is a SQUEAKY TOY! Real ones are far too pointy!',
  ),
  Suspect(
    id: 'mystic',
    name: 'Madame Mystic',
    job: 'Fortune teller',
    hair: 'black',
    hello: 'I have been expecting you. Or somebody like you.',
    item: 'Phone full of weather apps',
    itemHint: 'The phone case has stars and moons all over it.',
    secret: 'I cannot see the future! I just look it up on my PHONE!',
  ),
  Suspect(
    id: 'turnip',
    name: 'Farmer Turnip',
    job: 'Prize-winning farmer',
    hair: 'red',
    hello: 'Mornin\'! Mind the mud on them boots.',
    item: 'Supermarket shopping bag',
    itemHint: 'It is full of turnips, with a bit of straw.',
    secret: 'I do not grow my turnips! I buy them at the SUPERMARKET!',
  ),
  Suspect(
    id: 'bella',
    name: 'Bella Ballerina',
    job: 'Graceful dancer',
    hair: 'blonde',
    hello: 'Shhh. I am balancing.',
    item: 'Muddy football boots',
    itemHint: 'Somebody has tied them with pink ribbons.',
    secret: 'I sneak out to play FOOTBALL! In the mud! I LOVE mud!',
  ),
  Suspect(
    id: 'major',
    name: 'Major Bristle',
    job: 'Very old soldier',
    hair: 'white',
    hello: 'Stand up straight, detective! Chop chop!',
    item: 'Box of spare moustaches',
    itemHint: 'There is a shiny medal pinned to the box.',
    secret: 'My moustache is STUCK ON! I have one for every day of the week!',
  ),
  Suspect(
    id: 'rocky',
    name: 'Rocky Riff',
    job: 'Loud rock star',
    hair: 'black',
    hello: 'HELLO DETECTIVE! ARE YOU READY TO ROCK?',
    item: 'Half-knitted bobble hat',
    itemHint: 'There is a guitar pick stuck in the wool.',
    secret: 'I am not wild at all! I stay in and do KNITTING!',
  ),
  Suspect(
    id: 'judge',
    name: 'Judge Grumble',
    job: 'Grumpy judge',
    hair: 'white',
    hello: 'Order! ORDER! Yes, what is it?',
    item: 'Giant book of knock-knock jokes',
    itemHint: 'Somebody has stamped "GUILTY" on all the bad ones.',
    secret: 'I love KNOCK-KNOCK jokes! I tell them to my wig!',
  ),
  Suspect(
    id: 'coach',
    name: 'Coach Whistle',
    job: 'Sporty coach',
    hair: 'red',
    hello: 'Knees up! Faster! Oh, are you not here to run?',
    item: 'Box of 24 doughnuts',
    itemHint: 'There is a whistle in with the sprinkles.',
    secret: 'I have never done a star jump! I hide and eat DOUGHNUTS!',
  ),
];

/// A place where a treasure has been stolen.
class CasePlace {
  final String id, name, treasure, headline;
  final List<String> rooms;
  const CasePlace(this.id, this.name, this.treasure, this.headline, this.rooms);
}

const List<CasePlace> kPlaces = [
  CasePlace(
    'manor',
    'Spooky Manor',
    'Moonlight Diamond',
    'DIAMOND DISAPPEARS!',
    [
      'Library', 'Kitchen', 'Bedroom', 'Music Room', 'Greenhouse', //
      'Bathroom', 'Dining Hall', 'Attic', 'Throne Room', 'Study',
    ],
  ),
  CasePlace(
    'museum',
    'Wonder Museum',
    'Golden Cat Mask',
    'CAT MASK CAT-NAPPED!',
    [
      'Dinosaur Hall', 'Egypt Room', 'Space Room', 'Gift Shop', 'Café', //
      'Ocean Room', 'Castle Room', 'Toy Room', 'Jungle Room', 'Science Lab',
    ],
  ),
  CasePlace(
    'ship',
    'SS Wobble',
    'Pirate King\'s Crown',
    'CROWN GOES OVERBOARD?',
    [
      'Bridge', 'Ballroom', 'Cabin', 'Engine Room', 'Sun Deck', //
      'Galley', 'Games Room', 'Pool Deck', 'Cargo Hold', 'Captain\'s Den',
    ],
  ),
];

/// Something in the notebook.
sealed class Find {}

/// A clue about the thief. It might be a trick!
class Clue extends Find {
  final Trait trait;
  final String value;
  final bool trick;
  bool tested = false;
  Clue(this.trait, this.value, {this.trick = false});
}

/// The thing that gives away [owner]'s secret.
class SecretItem extends Find {
  final Suspect owner;
  bool shown = false;
  SecretItem(this.owner);
}

/// Proof that somebody didn't do it.
class Proof extends Find {
  final Suspect innocent;
  Proof(this.innocent);
}

enum PuzzleKind { safe, code, picture, fingerprint }

/// Somewhere you can search.
class Spot {
  final int room;

  /// Which piece of furniture in the room (0-4), or -1 for a locked box.
  final int slot;
  final PuzzleKind? puzzle;
  Find? find;
  bool searched = false;
  Spot(this.room, this.slot, {this.puzzle, this.find});
}

enum Question { at8, at9, about, saw }

/// Somebody in this case, and what they say.
class Person {
  final Suspect who;
  final Map<Trait, String> traits;
  final int room;

  /// Where they say they were at 9 o'clock, and where they really were.
  final int claimRoom, trueRoom;

  /// The same for 8 o'clock, and who they say was with them.
  final int claim8, true8;
  final List<Suspect> with8;
  final bool thief;

  /// Fibs about where they were and what they saw.
  final bool liar;
  final (Trait, String) tip;
  final (Trait, String) trueTip;

  final Set<Question> asked = {};
  final Set<Question> caught = {};
  bool confessed = false;
  bool crossedOff = false;

  Person({
    required this.who,
    required this.traits,
    required this.room,
    required this.claimRoom,
    required this.trueRoom,
    required this.claim8,
    required this.true8,
    required this.with8,
    required this.thief,
    required this.liar,
    required this.tip,
    required this.trueTip,
  });

  /// Whether their answer to [q] is a lie nobody has caught yet.
  bool lyingAbout(Question q) =>
      liar && !confessed && q != Question.about && !caught.contains(q);
}

/// [wrong] means you blamed somebody innocent. You only get one go!
enum CaseResult { playing, solved, wrong, escaped }

class DetectiveCase {
  final CasePlace place;
  final int difficulty;
  final List<Person> people;
  final List<Spot> spots;

  /// Which of the place's rooms are in this case.
  final List<int> roomIds;
  final List<Find> notebook = [];
  final int startTime;
  int time;
  int room = 0;
  /// Who you said did it.
  Person? blamed;
  CaseResult result = CaseResult.playing;

  DetectiveCase._(
    this.place,
    this.difficulty,
    this.people,
    this.spots,
    this.roomIds,
  ) : startTime = const [70, 75, 80][difficulty],
      time = const [70, 75, 80][difficulty];

  // Big cases have a lot more to do, so each thing takes less time.
  int get moveCost => const [5, 3, 2][difficulty];
  int get searchCost => const [2, 1, 1][difficulty];
  int get askCost => const [2, 2, 1][difficulty];
  int get labCost => const [10, 8, 5][difficulty];

  int get roomCount => roomIds.length;
  String roomName(int r) => place.rooms[roomIds[r]];

  Person get thief => people.firstWhere((p) => p.thief);
  int get minutesLeft => max(0, kMidnight - time);
  Iterable<Clue> get clues => notebook.whereType<Clue>();
  List<Person> inRoom(int r) => [
    for (final p in people)
      if (p.room == r) p,
  ];
  List<Spot> spotsIn(int r) => [
    for (final s in spots)
      if (s.room == r) s,
  ];

  static String clock(int time) {
    final m = 8 * 60 + time;
    if (time >= kMidnight) return '12:00 midnight';
    return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')} pm';
  }

  /// Uses up time. At midnight the thief gets away.
  void spend(int minutes) {
    if (result != CaseResult.playing) return;
    time = min(kMidnight, time + minutes);
    if (time >= kMidnight) result = CaseResult.escaped;
  }

  void goTo(int r) {
    if (r == room) return;
    room = r;
    spend(moveCost);
  }

  /// Looks in a spot and writes down anything found there.
  Find? search(Spot s) {
    if (s.searched) return null;
    s.searched = true;
    if (s.puzzle == null) spend(searchCost);
    final f = s.find;
    if (f != null) {
      notebook.add(f);
      if (f is Proof) _person(f.innocent).crossedOff = true;
    }
    return f;
  }

  /// Sends a clue to the lab. True if it's real.
  bool test(Clue c) {
    if (!c.tested) {
      c.tested = true;
      spend(labCost);
    }
    return !c.trick;
  }

  Person _person(Suspect s) => people.firstWhere((p) => p.who == s);

  String ask(Person p, Question q) {
    // People always tell you about themselves, and it takes no time.
    if (p.asked.add(q) && q != Question.about) spend(askCost);
    return answer(p, q);
  }

  /// Meeting somebody: they say hello and tell you about themselves.
  String meet(Person p) => '${p.who.hello} ${ask(p, Question.about)}';

  static String _names(List<Suspect> l) => [
    if (l.length > 1) l.take(l.length - 1).map((s) => s.name).join(', '),
    l.last.name,
  ].join(' and ');

  String answer(Person p, Question q) {
    switch (q) {
      case Question.at8:
        if (p.confessed) {
          return p.thief
              ? 'At 8 o\'clock? Um... I was just looking at the ${place.treasure}. ONLY looking!'
              : 'At 8 o\'clock I was in the ${roomName(p.true8)}, getting ready to do my secret.';
        }
        if (p.caught.contains(q)) {
          return 'OK, OK! I was NOT with ${_names(p.with8)}. But I am not telling you why!';
        }
        return 'At 8 o\'clock I was in the ${roomName(p.claim8)} with ${_names(p.with8)}.';
      case Question.at9:
        if (p.confessed) {
          return p.thief
              ? 'Where was I at 9 o\'clock? Er... um... that is none of your business!'
              : 'At 9 o\'clock I was in the ${roomName(p.trueRoom)}. Everybody heard me. It is true!';
        }
        if (p.caught.contains(q)) {
          return 'OK, OK! I was NOT in the ${roomName(p.claimRoom)}. But I am not telling you why. It is a SECRET!';
        }
        return 'At 9 o\'clock I was in the ${roomName(p.claimRoom)}. I was all on my own in there.';
      case Question.about:
        return 'I am ${p.traits[Trait.hand]}-handed, I love ${p.traits[Trait.snack]}, '
            'and my shoes have ${p.traits[Trait.shoes]} on the bottom.';
      case Question.saw:
        if (p.liar && p.thief && (p.confessed || p.caught.contains(q))) {
          return 'Fine! I made that up. I did not see anything at all. Stop looking at me!';
        }
        if (p.liar && (p.confessed || p.caught.contains(q))) {
          return 'Sorry, I fibbed. The truth is, ${p.trueTip.$1.notThis(p.trueTip.$2)}.';
        }
        return 'I saw somebody run past! It was dark, but ${p.tip.$1.notThis(p.tip.$2)}.';
    }
  }

  /// "That's a lie!" True if it was.
  bool callLie(Person p, Question q) {
    if (p.lyingAbout(q)) {
      p.caught.add(q);
      return true;
    }
    spend(kWrongLieCost);
    return false;
  }

  /// Shows somebody a secret item. True if it was theirs.
  bool show(Person p, SecretItem item) {
    if (item.owner != p.who) {
      spend(kWrongEvidenceCost);
      return false;
    }
    item.shown = true;
    p.confessed = true;
    if (!p.thief) p.crossedOff = true;
    return true;
  }

  String confession(Person p) => p.thief
      ? 'Oh no! ${p.who.secret} But... I am NOT saying where I was at 9 o\'clock.'
      : 'Oh no! ${p.who.secret} That is what I was doing in the ${roomName(p.trueRoom)} at 9 o\'clock. I did not steal anything!';

  /// You can only do this once in a case.
  bool accuse(Person p) {
    blamed = p;
    result = p.thief ? CaseResult.solved : CaseResult.wrong;
    return p.thief;
  }

  /// 3 stars for solving it with an hour to spare, 2 for half an hour.
  int get stars {
    if (result != CaseResult.solved) return 0;
    if (minutesLeft >= 60) return 3;
    return minutesLeft >= 30 ? 2 : 1;
  }

  /// Who fits all of [clues].
  static List<Person> fitting(List<Person> people, Iterable<Clue> clues) => [
    for (final p in people)
      if (clues.every((c) => p.traits[c.trait] == c.value)) p,
  ];

  /// How many games' worth of names to remember.
  static const int memory = 12;

  /// Picks the thief (first) and the other suspects. People from your last
  /// game stay at home if they can, so it's somebody different every time.
  /// The past lists have the newest names last.
  static List<Suspect> pickCast(
    Random rnd,
    int count, {
    List<String> pastThieves = const [],
    List<String> pastSuspects = const [],
    List<String> lastGame = const [],
  }) {
    final everybody = [...kSuspects]..shuffle(rnd);
    // How long ago each person was the thief: bigger is longer.
    int since(Suspect s) {
      final i = pastThieves.lastIndexOf(s.id);
      return i < 0 ? memory : min(memory, pastThieves.length - 1 - i);
    }

    final rested = [
      for (final s in everybody)
        if (!lastGame.contains(s.id)) s,
    ];
    final longest = rested.map(since).reduce(max);
    final due = rested.where((s) => since(s) == longest);
    // Strangers first, then whoever you saw longest ago.
    final seen = pastSuspects.sublist(max(0, pastSuspects.length - memory));
    final thief = due.firstWhere(
      (s) => !seen.contains(s.id),
      orElse: () => due.first,
    );
    final rest = [
      for (final s in everybody)
        if (s != thief && !seen.contains(s.id)) s,
      for (final id in seen)
        for (final s in everybody)
          if (s != thief && s.id == id) s,
    ];
    return [thief, ...rest.toSet().take(count - 1)];
  }

  /// Makes up a new mystery. Real clues always point at just one person.
  factory DetectiveCase.make({
    required CasePlace place,
    int difficulty = 0,
    int? seed,
    List<String> pastThieves = const [],
    List<String> pastSuspects = const [],
    List<String> lastGame = const [],
  }) {
    final rnd = Random(seed);
    final count = kCaseSizes[difficulty];
    final roomCount = count;
    T pick<T>(List<T> l) => l[rnd.nextInt(l.length)];

    late List<Map<Trait, String>> traits;
    late List<Clue> real;
    final cast = pickCast(
      rnd,
      count,
      pastThieves: pastThieves,
      pastSuspects: pastSuspects,
      lastGame: lastGame,
    );
    // A different mix of rooms each time (hard uses them all).
    final roomIds = ([for (var i = 0; i < place.rooms.length; i++) i]
          ..shuffle(rnd))
        .take(roomCount)
        .toList();
    List<int> mixed() =>
        [for (var r = 0; r < roomCount; r++) r]..shuffle(rnd);
    while (true) {
      traits = [
        for (final s in cast)
          {
            for (final t in Trait.values)
              t: t == Trait.hair ? s.hair : pick(t.values),
          },
      ];
      final kinds = [...Trait.values]..shuffle(rnd);
      real = [for (final t in kinds.take(3)) Clue(t, traits[0][t]!)];
      List<int> fit(Iterable<Clue> cs) => [
        for (var i = 0; i < count; i++)
          if (cs.every((c) => traits[i][c.trait] == c.value)) i,
      ];
      // All three together give the thief away, but never just one.
      if (fit(real).length == 1 &&
          real.every((c) => fit([c]).length > 1)) {
        break;
      }
    }

    // Tricks use the traits that the real clues don't.
    final tricks = <Clue>[];
    final spare = [
      for (final t in Trait.values)
        if (!real.any((c) => c.trait == t)) t,
    ]..shuffle(rnd);
    for (final t in spare.take(difficulty == 2 ? 2 : 1)) {
      final wrong = [
        for (final m in traits.skip(1))
          if (m[t] != traits[0][t]) m[t]!,
      ];
      tricks.add(
        Clue(
          t,
          wrong.isEmpty
              ? pick([
                  for (final v in t.values)
                    if (v != traits[0][t]) v,
                ])
              : pick(wrong),
          trick: true,
        ),
      );
    }

    // Person 0 is the thief. The next few fib to hide a secret, and
    // each fibber says they were alone in a room where somebody honest was.
    final fibbers = const [1, 2, 3][difficulty];
    final at9 = mixed();
    final claims = List.filled(count, 0);
    final truths = List.filled(count, 0);
    final honest = [for (var i = 1 + fibbers; i < count; i++) i];
    for (final (n, i) in honest.indexed) {
      claims[i] = truths[i] = at9[n];
    }
    for (var i = 0; i <= fibbers; i++) {
      claims[i] = claims[honest[i]];
      // Really they were somewhere nobody honest was.
      truths[i] = at9[honest.length + i % (roomCount - honest.length)];
    }
    // At 8 the honest people were in twos (or a three), and say so. Each
    // fibber says they were with somebody who was really somewhere else.
    final at8 = mixed();
    final claims8 = List.filled(count, 0);
    final truths8 = List.filled(count, 0);
    final with8 = List.generate(count, (_) => <Suspect>[]);
    final groups = honest.length ~/ 2;
    for (final (n, i) in honest.indexed) {
      final group = min(n ~/ 2, groups - 1);
      claims8[i] = truths8[i] = at8[group];
      with8[i] = [
        for (final (m, j) in honest.indexed)
          if (j != i && min(m ~/ 2, groups - 1) == group) cast[j],
      ];
    }
    for (var i = 0; i <= fibbers; i++) {
      final friend = pick(honest);
      with8[i] = [cast[friend]];
      claims8[i] = pick([
        for (var r = 0; r < roomCount; r++)
          if (r != truths8[friend]) r,
      ]);
      truths8[i] = pick([
        for (final r in at8.skip(groups))
          if (r != claims8[i]) r,
      ]);
    }

    (Trait, String) tip({required bool honest}) {
      final t = pick(Trait.values);
      final v = traits[0][t]!;
      return honest
          ? (t, pick([for (final o in t.values) if (o != v) o]))
          : (t, v);
    }

    final stand = mixed();
    final people = [
      for (var i = 0; i < count; i++)
        Person(
          who: cast[i],
          traits: traits[i],
          room: stand[i],
          claimRoom: claims[i],
          trueRoom: truths[i],
          claim8: claims8[i],
          true8: truths8[i],
          with8: with8[i],
          thief: i == 0,
          liar: i <= fibbers,
          tip: tip(honest: i > fibbers),
          trueTip: tip(honest: true),
        ),
    ]..shuffle(rnd);

    // Hide everything. Locked boxes never hold tricks.
    final spots = <Spot>[
      for (var r = 0; r < roomCount; r++)
        for (var s = 0; s < 5; s++) Spot(r, s),
    ];
    real.shuffle(rnd);
    final locked = <Find>[
      real[0],
      real[1],
      if (difficulty > 0)
        Proof(cast[1 + fibbers + rnd.nextInt(honest.length)]),
    ];
    final loose = <Find>[
      real[2],
      ...tricks,
      for (final s in cast) SecretItem(s),
    ];
    // Spread things round the rooms, no more than two or three in each.
    final order = mixed();
    for (final (i, f) in loose.indexed) {
      final free = [
        for (final s in spots)
          if (s.room == order[i % roomCount] && s.find == null) s,
      ];
      pick(free).find = f;
    }
    final puzzles = [...PuzzleKind.values]..shuffle(rnd);
    final boxRooms = mixed();
    for (final (i, f) in locked.indexed) {
      spots.add(Spot(boxRooms[i], -1, puzzle: puzzles[i], find: f));
    }
    return DetectiveCase._(place, difficulty, people, spots, roomIds);
  }
}

/// Your detective rank, from how many cases you've solved.
String detectiveRank(int solved) => switch (solved) {
  0 => 'Trainee Sleuth',
  < 3 => 'Junior Detective',
  < 6 => 'Detective',
  < 10 => 'Inspector',
  < 15 => 'Chief Inspector',
  _ => 'Super Sleuth',
};

/// How many more cases until the next rank, or null at the top.
int? casesToNextRank(int solved) {
  for (final n in const [1, 3, 6, 10, 15]) {
    if (solved < n) return n - solved;
  }
  return null;
}
