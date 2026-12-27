import 'dart:math';

import 'package:flutter/material.dart';

import '../boost_ball/boost_ball_3d.dart' show V3;
import '../outplay/outplay_3d.dart' show Scene3D, kUp;
import 'detective_case.dart';

// The Secret Detective in 3D: people, furniture and rooms. In a room x goes
// right (-4.2 to 4.2), y goes away from the camera (0 to 5) and z is height.

const double kRoomHalf = 4.2;
const double kRoomDeep = 5;
const double kRoomFront = -2;
const double kRoomHigh = 3.1;
const Color kDark = Color(0xFF1A1A2E);
const Color _wood = Color(0xFF8D5A34);
const Color _woodDark = Color(0xFF5D3A22);
const Color _brass = Color(0xFFFFC93C);
const V3 _x = V3(1, 0, 0);
const V3 _y = V3(0, 1, 0);

const Map<String, Color> kTraitColours = {
  'black': Color(0xFF2B2B3A),
  'red': Color(0xFFE53935),
  'white': Color(0xFFECEFF1),
  'blonde': Color(0xFFFFD54F),
  'blue': Color(0xFF1E88E5),
  'green': Color(0xFF43A047),
};

// ===========================================================================
// Shapes.
// ===========================================================================

/// A round thing standing up: radius [r0] at height [z0], [r1] at [z1].
void _tube(
  Scene3D s,
  V3 base,
  double z0,
  double z1,
  double r0,
  double r1,
  Color c, {
  int n = 8,
  Color? top,
  bool soft = false,
}) {
  V3 at(int i, double r, double z) {
    final a = (i + 0.5) / n * pi * 2;
    return base + V3(cos(a) * r, sin(a) * r, z);
  }

  for (var i = 0; i < n; i++) {
    final a = (i + 1) / n * pi * 2;
    final normal = V3(cos(a), sin(a), (r0 - r1) / max(0.01, z1 - z0)).unit;
    // Faces get gentler shadows than furniture.
    final dim = soft ? 0.12 * (1 - normal.dot(Scene3D.light)).clamp(0, 1) : 0.0;
    s.poly(
      [at(i, r0, z0), at(i + 1, r0, z0), at(i + 1, r1, z1), at(i, r1, z1)],
      soft ? Color.lerp(c, const Color(0xFF7A3B2E), dim)! : c,
      normal: normal,
      lit: !soft,
    );
  }
  if (r1 > 0.005) {
    s.poly([for (var i = 0; i < n; i++) at(i, r1, z1)], top ?? c, normal: kUp);
  }
}

/// A ball, near enough.
void _ball(
  Scene3D s,
  V3 mid,
  double r,
  Color c, {
  double tall = 1,
  bool soft = false,
}) {
  const cuts = [-1.0, -0.72, -0.2, 0.35, 0.78, 1.0];
  double rad(double k) => sqrt(max(0.0, 1 - k * k)) * r;
  for (var i = 0; i < cuts.length - 1; i++) {
    _tube(
      s,
      mid,
      cuts[i] * r * tall,
      cuts[i + 1] * r * tall,
      rad(cuts[i]),
      rad(cuts[i + 1]),
      c,
      soft: soft,
    );
  }
}

void _box(
  Scene3D s,
  double x,
  double y,
  double z,
  double hx,
  double hy,
  double hz,
  Color c, {
  Color? top,
}) => s.box(V3(x, y, z), _x, _y, kUp, hx, hy, hz, c, top: top);

// ===========================================================================
// People.
// ===========================================================================

enum Hat {
  none, tiara, chef, captain, top, racing, detective, goggles, bow, //
  deerstalker, bowler, flatCap, police, helmet, starry, straw,
}

enum HairStyle { short, bun, long, wild, bald, curly, spiky, ponytail }

/// How somebody looks.
class Look {
  final Color skin, hair, coat, trim, legs;
  final HairStyle style;
  final Hat hat;
  final bool glasses, tash, beard, dress;

  /// Detectives show their shirt and tie, might have shirt sleeves or a
  /// cape, and carry a magnifying glass.
  final Color? shirt, sleeves;
  final bool cape, magnifier, monocle;
  final double size;
  const Look({
    required this.skin,
    required this.hair,
    required this.coat,
    required this.trim,
    this.legs = const Color(0xFF37474F),
    this.style = HairStyle.short,
    this.hat = Hat.none,
    this.glasses = false,
    this.tash = false,
    this.beard = false,
    this.dress = false,
    this.shirt,
    this.sleeves,
    this.cape = false,
    this.magnifier = false,
    this.monocle = false,
    this.size = 1,
  });
}

const Look kPoliceLook = Look(
  skin: Color(0xFFE0A878),
  hair: Color(0xFF3E2723),
  coat: Color(0xFF1B2350),
  trim: Color(0xFFD4F03A),
  legs: Color(0xFF14183A),
  hat: Hat.police,
  tash: true,
);

const Map<String, Look> _looks = {
  'crumpet': Look(
    skin: Color(0xFFFFDCC4),
    hair: Color(0xFFECEFF1),
    coat: Color(0xFFAB47BC),
    trim: Color(0xFFFFE082),
    style: HairStyle.bun,
    hat: Hat.tiara,
    dress: true,
  ),
  'pickle': Look(
    skin: Color(0xFFF1C27D),
    hair: Color(0xFFECEFF1),
    coat: Color(0xFFF5F5F5),
    trim: Color(0xFF7CB342),
    style: HairStyle.wild,
    glasses: true,
    dress: true,
    size: 0.94,
  ),
  'bernardo': Look(
    skin: Color(0xFFE8B48A),
    hair: Color(0xFFFFD54F),
    coat: Color(0xFFFAFAFA),
    trim: Color(0xFFE53935),
    hat: Hat.chef,
    tash: true,
    size: 1.02,
  ),
  'custard': Look(
    skin: Color(0xFFE8A87C),
    hair: Color(0xFFFFD54F),
    coat: Color(0xFF1565C0),
    trim: Color(0xFFFFC93C),
    legs: Color(0xFFF5F5F5),
    hat: Hat.captain,
    beard: true,
    size: 1.05,
  ),
  'violet': Look(
    skin: Color(0xFF8D5524),
    hair: Color(0xFF2B2B3A),
    coat: Color(0xFFEC407A),
    trim: Color(0xFFFFF59D),
    style: HairStyle.long,
    dress: true,
  ),
  'bumble': Look(
    skin: Color(0xFFFFDCC4),
    hair: Color(0xFF2B2B3A),
    coat: Color(0xFF263238),
    trim: Color(0xFFFFFFFF),
    legs: Color(0xFF263238),
    hat: Hat.bow,
    tash: true,
    size: 1.08,
  ),
  'doodle': Look(
    skin: Color(0xFFFFDCC4),
    hair: Color(0xFFE53935),
    coat: Color(0xFF80DEEA),
    trim: Color(0xFFFFFFFF),
    style: HairStyle.curly,
    glasses: true,
  ),
  'zoom': Look(
    skin: Color(0xFFC68642),
    hair: Color(0xFFE53935),
    coat: Color(0xFFFF7043),
    trim: Color(0xFFFFFFFF),
    legs: Color(0xFFFF7043),
    style: HairStyle.long,
    hat: Hat.racing,
    size: 0.96,
  ),
  'magnus': Look(
    skin: Color(0xFFE0AC69),
    hair: Color(0xFF2B2B3A),
    coat: Color(0xFF4527A0),
    trim: Color(0xFFFFC93C),
    hat: Hat.top,
    beard: true,
    dress: true,
    size: 1.02,
  ),
  'gadget': Look(
    skin: Color(0xFFFFE0CC),
    hair: Color(0xFFECEFF1),
    coat: Color(0xFF26A69A),
    trim: Color(0xFFFF8A65),
    style: HairStyle.bun,
    hat: Hat.goggles,
    dress: true,
    size: 0.86,
  ),
  'pete': Look(
    skin: Color(0xFFFFDCC4),
    hair: Color(0xFFE53935),
    coat: Color(0xFFD32F2F),
    trim: Color(0xFFFFEB3B),
    legs: Color(0xFF283593),
    hat: Hat.flatCap,
    tash: true,
  ),
  'bling': Look(
    skin: Color(0xFFFFE0CC),
    hair: Color(0xFFFFD54F),
    coat: Color(0xFF00897B),
    trim: Color(0xFFFFC93C),
    style: HairStyle.long,
    hat: Hat.tiara,
    dress: true,
    monocle: true,
  ),
  'clank': Look(
    skin: Color(0xFFF1C27D),
    hair: Color(0xFFFFD54F),
    coat: Color(0xFFB0BEC5),
    trim: Color(0xFF1E63B5),
    legs: Color(0xFF90A4AE),
    hat: Hat.helmet,
    tash: true,
    size: 1.06,
  ),
  'mystic': Look(
    skin: Color(0xFFF3CDA8),
    hair: Color(0xFF2B2B3A),
    coat: Color(0xFF6A1B9A),
    trim: Color(0xFFFF8F00),
    style: HairStyle.long,
    hat: Hat.starry,
    dress: true,
  ),
  'turnip': Look(
    skin: Color(0xFFFFC9A0),
    hair: Color(0xFFE53935),
    coat: Color(0xFF3F6FB5),
    trim: Color(0xFFFFE082),
    legs: Color(0xFF3F6FB5),
    sleeves: Color(0xFFC0392B),
    hat: Hat.straw,
    beard: true,
    size: 1.03,
  ),
  'bella': Look(
    skin: Color(0xFFC68642),
    hair: Color(0xFFFFD54F),
    coat: Color(0xFFF8BBD0),
    trim: Color(0xFFFFFFFF),
    legs: Color(0xFFFFFFFF),
    style: HairStyle.bun,
    dress: true,
    size: 0.94,
  ),
  'major': Look(
    skin: Color(0xFFFFCDB0),
    hair: Color(0xFFECEFF1),
    coat: Color(0xFF9E1B32),
    trim: Color(0xFFFFC93C),
    legs: Color(0xFF22262E),
    tash: true,
    monocle: true,
    size: 0.95,
  ),
  'rocky': Look(
    skin: Color(0xFFE0AC69),
    hair: Color(0xFF2B2B3A),
    coat: Color(0xFF212121),
    trim: Color(0xFF76FF03),
    legs: Color(0xFF7B1FA2),
    style: HairStyle.spiky,
    size: 1.03,
  ),
  'judge': Look(
    skin: Color(0xFF8D5524),
    hair: Color(0xFFECEFF1),
    coat: Color(0xFF1C1C24),
    trim: Color(0xFFFFFFFF),
    style: HairStyle.curly,
    glasses: true,
    dress: true,
  ),
  'coach': Look(
    skin: Color(0xFFE8B48A),
    hair: Color(0xFFE53935),
    coat: Color(0xFF7CB342),
    trim: Color(0xFFFFFFFF),
    legs: Color(0xFF33691E),
    style: HairStyle.ponytail,
    hat: Hat.racing,
  ),
};

Look lookOf(Suspect s) => _looks[s.id]!;

/// Draws somebody with their feet at ([x], [y]) facing [angle] (-pi/2 is
/// towards the camera). [eyes] slides their eyes sideways, -1 to 1.
void addDetectivePerson(
  Scene3D s,
  Look k,
  double x,
  double y,
  double angle, {
  double z = 0,
  double walk = 0,
  double time = 0,
  double eyes = 0,
  bool talking = false,
  Color? scarf,
}) {
  final base = V3(x, y, z);
  final f = V3(cos(angle), sin(angle), 0);
  final r = f.cross(kUp).unit;
  final m = k.size;
  final bob = sin(time * 2.2) * 0.012;
  V3 at(double fw, double rt, double up) =>
      base + f * (fw * m) + r * (rt * m) + kUp * (up * m);
  void b(V3 p, double hf, double hr, double hu, Color c) =>
      s.box(p, f, r, kUp, hf * m, hr * m, hu * m, c);
  void t(V3 p, double z0, double z1, double r0, double r1, Color c, {int n = 8}) =>
      _tube(s, p, z0 * m, z1 * m, r0 * m, r1 * m, c, n: n);

  s.group(() {
    for (final side in [-1.0, 1.0]) {
      final step = sin(walk) * 0.16 * side;
      b(at(step + 0.04, side * 0.11, 0.05), 0.14, 0.075, 0.05, kDark);
      t(at(step, side * 0.11, 0.08), 0, 0.5, 0.075, 0.085, k.legs, n: 6);
    }
    // Body.
    if (k.dress) {
      t(at(0, 0, bob), 0.28, 0.85, 0.33, 0.21, k.coat);
    } else {
      t(at(0, 0, bob), 0.5, 0.85, 0.23, 0.22, k.coat);
    }
    t(at(0, 0, bob), 0.85, 1.14, 0.225, 0.2, k.coat);
    t(at(0, 0, bob), 0.82, 0.88, 0.235, 0.235, k.trim);
    final shirt = k.shirt;
    if (shirt != null) {
      s.poly(
        [at(0.232, -0.1, 1.14 + bob), at(0.232, 0.1, 1.14 + bob), at(0.232, 0, 0.9 + bob)],
        shirt,
        normal: f,
        lit: false,
        decal: true,
      );
      s.quad(
        at(0.236, 0, 1.03 + bob),
        r * (0.022 * m),
        kUp * (0.1 * m),
        k.trim,
        normal: f,
        lit: false,
        decal: true,
      );
    }
    for (final up in shirt != null ? const [0.76, 0.66] : const [0.97, 1.08]) {
      s.quad(
        at(k.dress && shirt != null ? 0.29 : 0.225, 0, up + bob),
        r * (0.02 * m),
        kUp * (0.02 * m),
        k.trim,
        normal: f,
        lit: false,
        decal: true,
      );
    }
    // Arms. One waves about when they're talking.
    for (final side in [-1.0, 1.0]) {
      final up = talking && side > 0 ? 0.16 + sin(time * 9) * 0.07 : 0.0;
      final sw = -sin(walk) * 0.14 * side;
      final sleeve = k.sleeves ?? k.coat;
      b(at(0.04 + sw * 0.5, side * 0.27, 0.98 + bob), 0.065, 0.06, 0.13, sleeve);
      b(
        at(0.12 + sw, side * 0.28, 0.82 + up + bob),
        0.06,
        0.055,
        0.11,
        sleeve,
      );
      b(
        at(0.14 + sw, side * 0.28, 0.69 + up * 2 + bob),
        0.055,
        0.05,
        0.05,
        k.skin,
      );
    }
    if (k.cape) {
      // Down the back and over the shoulders.
      t(at(-0.05, 0, bob), 1.0, 1.17, 0.33, 0.2, k.coat);
      b(at(-0.27, 0, 0.72 + bob), 0.03, 0.3, 0.38, k.coat);
    }
    if (k.magnifier) {
      final c = at(0.24, 0.3, 0.86 + bob);
      b(at(0.2, 0.3, 0.7 + bob), 0.02, 0.02, 0.09, _woodDark);
      V3 ring(int i, double rad) =>
          c + r * (cos(i * pi / 4) * rad * m) + kUp * (sin(i * pi / 4) * rad * m);
      s.poly([for (var i = 0; i < 8; i++) ring(i, 0.1)], const Color(0x88B3E5FC), lit: false);
      for (var i = 0; i < 8; i++) {
        s.poly([ring(i, 0.1), ring(i + 1, 0.1), ring(i + 1, 0.13), ring(i, 0.13)], _brass);
      }
    }
    // Scarf.
    if (scarf != null) {
      t(at(0, 0, bob), 1.1, 1.21, 0.2, 0.17, scarf);
      s.quad(
        at(0.245, -0.09, 1.0 + bob),
        r * (0.05 * m),
        kUp * (0.12 * m),
        scarf,
        normal: f,
        decal: true,
      );
    }
    _addHead(s, k, at, f, r, m, bob, time, eyes, talking);
  });
}

void _addHead(
  Scene3D s,
  Look k,
  V3 Function(double, double, double) at,
  V3 f,
  V3 r,
  double m,
  double bob,
  double time,
  double eyes,
  bool talking,
) {
  final up = 1.42 + bob;
  const rad = 0.23;
  _ball(s, at(0, 0, up), rad * m, k.skin, tall: 1.08, soft: true);
  void b(V3 p, double hf, double hr, double hu, Color c) =>
      s.box(p, f, r, kUp, hf * m, hr * m, hu * m, c);
  // Things on the face are little flat shapes in front of the head.
  void dot(double rt, double h, double w, double hh, Color c, [double fw = 0]) {
    final mid = at(0.235 + fw, rt, up + h);
    s.poly(
      [
        for (var i = 0; i < 8; i++)
          mid +
              r * (cos(i * pi / 4) * w * m) +
              kUp * (sin(i * pi / 4) * hh * m),
      ],
      c,
      normal: f,
      lit: false,
      decal: true,
    );
  }

  // Hair goes round the back and over the top.
  final h = k.hair;
  if (k.style != HairStyle.bald) {
    _ball(s, at(-0.045, 0, up + 0.055), 0.232 * m, h, tall: 1.03);
    _ball(s, at(-0.095, 0, up - 0.02), 0.2 * m, h);
  }
  switch (k.style) {
    case HairStyle.bun:
      _ball(s, at(-0.06, 0, up + 0.31), 0.1 * m, h);
    case HairStyle.long:
      b(at(-0.13, 0, up - 0.17), 0.08, 0.21, 0.24, h);
    case HairStyle.wild:
      for (final side in [-1.0, 1.0]) {
        _ball(s, at(-0.03, side * 0.23, up + 0.06), 0.1 * m, h);
        _ball(s, at(-0.06, side * 0.18, up + 0.2), 0.09 * m, h);
      }
    case HairStyle.curly:
      for (var i = 0; i < 5; i++) {
        final a = i / 4 * pi;
        _ball(
          s,
          at(-0.02, cos(a) * 0.21, up + 0.06 + sin(a) * 0.18),
          0.09 * m,
          h,
        );
      }
    case HairStyle.spiky:
      for (var i = 0; i < 7; i++) {
        final a = i * pi * 2 / 6;
        final out = i == 6 ? 0.0 : 0.13;
        _tube(
          s,
          at(-0.03 + cos(a) * out, sin(a) * out, up),
          0.17 * m,
          (i == 6 ? 0.42 : 0.36) * m,
          0.08 * m,
          0,
          h,
          n: 4,
        );
      }
    case HairStyle.ponytail:
      _ball(s, at(-0.29, 0, up + 0.1), 0.08 * m, h);
      b(at(-0.34, 0, up - 0.14), 0.045, 0.06, 0.2, h);
    case HairStyle.short || HairStyle.bald:
      break;
  }

  final blink = (time % 3.4) < 0.12;
  for (final side in [-1.0, 1.0]) {
    dot(side * 0.085, 0.03, 0.05, blink ? 0.008 : 0.055, Colors.white);
    if (!blink) {
      dot(side * 0.085 + eyes * 0.025, 0.025, 0.024, 0.03, kDark, 0.004);
    }
    dot(side * 0.085, 0.105, 0.05, 0.011, Color.lerp(h, kDark, 0.35)!, 0.004);
    if (k.glasses) {
      dot(side * 0.085, 0.03, 0.068, 0.07, const Color(0x5533B5E5), 0.012);
      dot(side * 0.16, 0.03, 0.02, 0.014, kDark, 0.012);
    }
  }
  if (k.glasses) dot(0, 0.03, 0.024, 0.012, kDark, 0.012);
  if (k.monocle) {
    dot(0.085, 0.03, 0.075, 0.078, _brass, 0.0);
    dot(0.085, 0.03, 0.06, 0.063, Colors.white, 0.004);
    dot(0.085 + eyes * 0.025, 0.025, 0.028, 0.035, kDark, 0.008);
  }
  if (k.beard) dot(0, -0.16, 0.14, 0.085, h);
  final open = talking ? 0.018 + sin(time * 16).abs() * 0.03 : 0.013;
  dot(0, -0.115, 0.05, open, const Color(0xFF8E2A2A), 0.006);
  if (k.tash) {
    dot(-0.055, -0.07, 0.065, 0.024, h, 0.012);
    dot(0.055, -0.07, 0.065, 0.024, h, 0.012);
  }
  b(at(0.245, 0, up - 0.025), 0.035, 0.03, 0.03, Color.lerp(k.skin, Colors.red, 0.12)!);

  void hat(double z0, double z1, double r0, double r1, Color c) =>
      _tube(s, at(0, 0, up), z0 * m, z1 * m, r0 * m, r1 * m, c);
  switch (k.hat) {
    case Hat.none:
      break;
    case Hat.bow:
      for (final side in [-1.0, 1.0]) {
        b(at(0.22, side * 0.06, 1.17 + bob), 0.02, 0.05, 0.035, const Color(0xFFE53935));
      }
    case Hat.tiara:
      hat(0.17, 0.21, 0.21, 0.2, _brass);
      for (final i in [-1, 0, 1]) {
        b(at(0.17, i * 0.08, up + 0.25), 0.015, 0.02, i == 0 ? 0.07 : 0.04, _brass);
      }
    case Hat.chef:
      hat(0.14, 0.32, 0.22, 0.2, Colors.white);
      _ball(s, at(0, 0, up + 0.41), 0.27 * m, Colors.white, tall: 0.55);
    case Hat.captain:
      hat(0.12, 0.2, 0.235, 0.235, kDark);
      hat(0.2, 0.31, 0.25, 0.32, k.coat);
      b(at(0.22, 0, up + 0.13), 0.1, 0.16, 0.012, kDark);
      b(at(0.29, 0, up + 0.25), 0.02, 0.04, 0.04, _brass);
    case Hat.top:
      hat(0.14, 0.17, 0.36, 0.36, kDark);
      hat(0.17, 0.24, 0.215, 0.215, k.coat);
      hat(0.24, 0.56, 0.21, 0.24, kDark);
    case Hat.racing:
      hat(0.1, 0.22, 0.245, 0.2, Colors.white);
      hat(0.22, 0.3, 0.2, 0.08, k.coat);
      b(at(0.24, 0, up + 0.13), 0.08, 0.15, 0.012, k.coat);
    case Hat.goggles:
      hat(0.12, 0.17, 0.245, 0.235, kDark);
      for (final side in [-1.0, 1.0]) {
        b(at(0.23, side * 0.09, up + 0.17), 0.04, 0.065, 0.055, const Color(0xFFFF8A65));
        b(at(0.265, side * 0.09, up + 0.17), 0.02, 0.04, 0.035, const Color(0xFF80DEEA));
      }
    case Hat.deerstalker:
      final check = Color.lerp(k.coat, kDark, 0.4)!;
      hat(0.1, 0.24, 0.245, 0.235, k.coat);
      hat(0.24, 0.36, 0.235, 0.1, k.coat);
      hat(0.15, 0.18, 0.25, 0.248, check);
      b(at(0.27, 0, up + 0.11), 0.1, 0.15, 0.012, check);
      b(at(-0.27, 0, up + 0.11), 0.1, 0.15, 0.012, check);
      for (final side in [-1.0, 1.0]) {
        b(at(0, side * 0.215, up + 0.25), 0.09, 0.02, 0.09, check);
        b(at(0, side * 0.06, up + 0.38), 0.03, 0.05, 0.03, check);
      }
    case Hat.bowler:
      hat(0.11, 0.14, 0.33, 0.33, kDark);
      hat(0.14, 0.19, 0.235, 0.235, k.trim);
      hat(0.19, 0.29, 0.235, 0.2, kDark);
      hat(0.29, 0.35, 0.2, 0.09, kDark);
    case Hat.flatCap:
      hat(0.11, 0.18, 0.25, 0.27, k.coat);
      hat(0.18, 0.25, 0.27, 0.13, Color.lerp(k.coat, Colors.white, 0.12)!);
      b(at(0.25, 0, up + 0.11), 0.09, 0.16, 0.014, Color.lerp(k.coat, kDark, 0.4)!);
    case Hat.helmet:
      const steel = Color(0xFFB0BEC5);
      hat(0.09, 0.2, 0.26, 0.26, const Color(0xFF90A4AE));
      hat(0.2, 0.33, 0.26, 0.12, steel);
      hat(0.33, 0.37, 0.12, 0.04, steel);
      b(at(-0.05, 0, up + 0.44), 0.14, 0.025, 0.08, const Color(0xFFE53935));
    case Hat.starry:
      // A tall pointy hat with a gold star on it.
      hat(0.1, 0.13, 0.36, 0.34, k.coat);
      hat(0.13, 0.19, 0.235, 0.225, k.trim);
      hat(0.19, 0.62, 0.225, 0.02, k.coat);
      b(at(0.2, 0, up + 0.3), 0.02, 0.035, 0.035, _brass);
    case Hat.straw:
      hat(0.1, 0.13, 0.42, 0.4, const Color(0xFFE6C35C));
      hat(0.13, 0.18, 0.225, 0.225, const Color(0xFFC0392B));
      hat(0.18, 0.32, 0.225, 0.17, const Color(0xFFF0D27A));
    case Hat.police:
      hat(0.1, 0.13, 0.29, 0.27, kDark);
      hat(0.13, 0.36, 0.25, 0.2, k.coat);
      hat(0.36, 0.46, 0.2, 0.08, k.coat);
      _ball(s, at(0, 0, up + 0.48), 0.04 * m, _brass);
      b(at(0.235, 0, up + 0.26), 0.02, 0.05, 0.06, _brass);
    case Hat.detective:
      hat(0.1, 0.13, 0.4, 0.38, Color.lerp(k.coat, kDark, 0.25)!);
      hat(0.13, 0.19, 0.225, 0.22, kDark);
      hat(0.19, 0.36, 0.22, 0.17, k.coat);
  }
}

/// Somebody's head and shoulders, for the notebook and the chase.
class FacePainter extends CustomPainter {
  final Look look;
  final Color? scarf;
  final bool crossed;
  final bool whole;
  final double time;
  final double turn;
  FacePainter(
    this.look, {
    this.scarf,
    this.crossed = false,
    this.whole = false,
    this.time = 0.5,
    this.turn = 0.25,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final mid = (whole ? 1.02 : 1.5) * look.size;
    final tall = whole ? 2.3 : 1.12;
    final s = Scene3D(
      V3(0, -6, mid + 0.25),
      const V3(0, 1, -0.04),
      size.height / tall * 6,
      Offset(size.width / 2, size.height / 2),
      fogFar: 1e9,
      fogMax: 0,
    )..decalsInOrder = true;
    addDetectivePerson(
      s,
      look,
      0,
      0,
      -pi / 2 + turn,
      scarf: scarf,
      time: time,
    );
    s.draw(canvas);
    if (crossed) {
      final p = Paint()
        ..color = const Color(0xDDE53935)
        ..strokeWidth = size.width * 0.09
        ..strokeCap = StrokeCap.round;
      final w = size.width, h = size.height;
      canvas.drawLine(Offset(w * .14, h * .14), Offset(w * .86, h * .86), p);
      canvas.drawLine(Offset(w * .86, h * .14), Offset(w * .14, h * .86), p);
    }
  }

  @override
  bool shouldRepaint(FacePainter old) =>
      old.look != look ||
      old.scarf != scarf ||
      old.crossed != crossed ||
      old.time != time ||
      old.turn != turn;
}

// ===========================================================================
// Furniture.
// ===========================================================================

enum Prop {
  bookcase('bookcase', 0.85, 2.3),
  desk('desk', 0.85, 1.2),
  clock('grandfather clock', 0.4, 2.3),
  armchair('armchair', 0.6, 1.2),
  globe('globe', 0.45, 1.3),
  fridge('fridge', 0.55, 2.0),
  oven('oven', 0.6, 1.5),
  cake('giant cake', 0.6, 1.4),
  bin('bin', 0.38, 0.9),
  sink('sink', 0.75, 1.3),
  bed('bed', 1.0, 1.2),
  wardrobe('wardrobe', 0.75, 2.2),
  chest('chest', 0.65, 0.8),
  plant('plant', 0.45, 1.5),
  mirror('mirror', 0.5, 2.0),
  piano('piano', 0.95, 1.4),
  drum('drum', 0.55, 1.1),
  harp('harp', 0.5, 1.9),
  speaker('speaker', 0.5, 1.7),
  bigPlant('giant plant', 0.6, 2.4),
  cactus('cactus', 0.5, 1.8),
  flowers('flower bed', 0.85, 0.9),
  barrel('barrel', 0.5, 1.1),
  dino('dinosaur skeleton', 1.05, 2.5),
  egg('dinosaur egg', 0.5, 1.1),
  crate('crate', 0.6, 1.1),
  mummy('mummy case', 0.5, 2.2),
  pyramid('little pyramid', 0.8, 1.3),
  catStatue('cat statue', 0.45, 1.6),
  rocket('rocket', 0.55, 2.8),
  telescope('telescope', 0.6, 1.8),
  alien('alien model', 0.45, 1.6),
  planet('planet', 0.6, 1.8),
  teddies('teddy shelf', 0.85, 1.9),
  till('shop till', 0.7, 1.3),
  table('café table', 0.65, 1.1),
  wheel('ship\'s wheel', 0.6, 1.8),
  radar('radar', 0.6, 1.4),
  lifeboat('lifeboat', 1.0, 1.0),
  engine('engine', 0.95, 1.9),
  pipes('pipes', 0.7, 2.2),
  sunbed('sunbed', 0.75, 0.8),
  parasol('parasol', 0.75, 2.2),
  hammock('hammock', 0.95, 1.4),
  bath('bath', 1.0, 1.0),
  throne('throne', 0.6, 2.2),
  cannon('cannon', 0.8, 1.1),
  fireplace('fireplace', 0.9, 1.8),
  fishTank('fish tank', 0.85, 1.6),
  vending('snack machine', 0.6, 2.2),
  armour('suit of armour', 0.45, 2.2);

  /// How far it reaches either side of its middle, and how tall it is.
  final String title;
  final double half, high;
  const Prop(this.title, this.half, this.high);
}

/// The look of a room and its five searchable things: three along the back
/// wall, then one near the front on each side.
class RoomLook {
  final Color wall, floor, floor2;
  final List<Prop> props;
  final bool outside;
  const RoomLook(
    this.wall,
    this.floor,
    this.floor2,
    this.props, {
    this.outside = false,
  });
}

const Map<String, List<RoomLook>> kRoomLooks = {
  'manor': [
    RoomLook(Color(0xFF2E6B4F), Color(0xFF8A5A3A), Color(0xFF7A4E31), [
      Prop.bookcase, Prop.clock, Prop.desk, Prop.armchair, Prop.globe, //
    ]),
    RoomLook(Color(0xFFF2C14E), Color(0xFFF5F5F5), Color(0xFF78909C), [
      Prop.fridge, Prop.sink, Prop.oven, Prop.bin, Prop.cake, //
    ]),
    RoomLook(Color(0xFF7E74C9), Color(0xFF9C6B47), Color(0xFF8C5E3D), [
      Prop.wardrobe, Prop.bed, Prop.mirror, Prop.chest, Prop.plant, //
    ]),
    RoomLook(Color(0xFFB5475D), Color(0xFF8A5A3A), Color(0xFF7A4E31), [
      Prop.harp, Prop.piano, Prop.speaker, Prop.drum, Prop.chest, //
    ]),
    RoomLook(Color(0xFF8FD3C1), Color(0xFFB0A48F), Color(0xFFA39680), [
      Prop.bigPlant, Prop.flowers, Prop.cactus, Prop.barrel, Prop.plant, //
    ]),
    RoomLook(Color(0xFF6EC1D6), Color(0xFFF5F5F5), Color(0xFFB3DDE8), [
      Prop.mirror, Prop.bath, Prop.sink, Prop.bin, Prop.plant, //
    ]),
    RoomLook(Color(0xFF8C3B2E), Color(0xFF8A5A3A), Color(0xFF7A4E31), [
      Prop.armour, Prop.fireplace, Prop.clock, Prop.table, Prop.cake, //
    ]),
    RoomLook(Color(0xFF8D7B68), Color(0xFF9C7A54), Color(0xFF8E6E4A), [
      Prop.wardrobe, Prop.crate, Prop.bookcase, Prop.chest, Prop.drum, //
    ]),
    RoomLook(Color(0xFF5B3E96), Color(0xFFC9B8E8), Color(0xFF8E74C2), [
      Prop.armour, Prop.throne, Prop.mirror, Prop.plant, Prop.chest, //
    ]),
    RoomLook(Color(0xFF3E5C76), Color(0xFF8A5A3A), Color(0xFF7A4E31), [
      Prop.bookcase, Prop.fireplace, Prop.desk, Prop.telescope, Prop.armchair, //
    ]),
  ],
  'museum': [
    RoomLook(Color(0xFF6C8EAD), Color(0xFFD7CCC8), Color(0xFFBCAAA4), [
      Prop.crate, Prop.dino, Prop.bookcase, Prop.egg, Prop.bin, //
    ]),
    RoomLook(Color(0xFFE0B25C), Color(0xFFE6CF9C), Color(0xFFD8BE86), [
      Prop.mummy, Prop.pyramid, Prop.catStatue, Prop.chest, Prop.barrel, //
    ]),
    RoomLook(Color(0xFF28307A), Color(0xFF5C6BC0), Color(0xFF4A58A8), [
      Prop.rocket, Prop.planet, Prop.alien, Prop.telescope, Prop.crate, //
    ]),
    RoomLook(Color(0xFFFF8FB1), Color(0xFFFFF3E0), Color(0xFFFFE0B2), [
      Prop.teddies, Prop.till, Prop.bookcase, Prop.crate, Prop.globe, //
    ]),
    RoomLook(Color(0xFF55B6A5), Color(0xFFFAFAFA), Color(0xFFD84F4F), [
      Prop.fridge, Prop.cake, Prop.sink, Prop.table, Prop.bin, //
    ]),
    RoomLook(Color(0xFF1C6E8C), Color(0xFFA7D8E8), Color(0xFF8CC7DA), [
      Prop.fishTank, Prop.lifeboat, Prop.barrel, Prop.chest, Prop.egg, //
    ]),
    RoomLook(Color(0xFF7C7F86), Color(0xFFA9A9A9), Color(0xFF98989A), [
      Prop.armour, Prop.throne, Prop.cannon, Prop.barrel, Prop.chest, //
    ]),
    RoomLook(Color(0xFFF4A259), Color(0xFFFFF3E0), Color(0xFF8CD3FF), [
      Prop.teddies, Prop.rocket, Prop.alien, Prop.drum, Prop.crate, //
    ]),
    RoomLook(Color(0xFF4C8C4A), Color(0xFF8D6E4B), Color(0xFF7D6040), [
      Prop.bigPlant, Prop.fishTank, Prop.cactus, Prop.plant, Prop.egg, //
    ]),
    RoomLook(Color(0xFFC5D3DC), Color(0xFFECEFF1), Color(0xFFB0C4CE), [
      Prop.radar, Prop.engine, Prop.pipes, Prop.telescope, Prop.bin, //
    ]),
  ],
  'ship': [
    RoomLook(Color(0xFF4F7CAC), Color(0xFFB08968), Color(0xFFA17B5B), [
      Prop.radar, Prop.wheel, Prop.desk, Prop.telescope, Prop.globe, //
    ]),
    RoomLook(Color(0xFFC75B7A), Color(0xFFF3E5D8), Color(0xFFC9A66B), [
      Prop.speaker, Prop.piano, Prop.mirror, Prop.table, Prop.plant, //
    ]),
    RoomLook(Color(0xFF6FA8C9), Color(0xFF9C6B47), Color(0xFF8C5E3D), [
      Prop.wardrobe, Prop.bed, Prop.clock, Prop.chest, Prop.armchair, //
    ]),
    RoomLook(Color(0xFF7D6B5D), Color(0xFF607D8B), Color(0xFF546E7A), [
      Prop.pipes, Prop.engine, Prop.pipes, Prop.barrel, Prop.crate, //
    ]),
    RoomLook(
      Color(0xFF34407F),
      Color(0xFFD9B382),
      Color(0xFFCBA473),
      [Prop.parasol, Prop.lifeboat, Prop.hammock, Prop.sunbed, Prop.barrel],
      outside: true,
    ),
    RoomLook(Color(0xFFE8A44C), Color(0xFFF5F5F5), Color(0xFF90A4AE), [
      Prop.fridge, Prop.oven, Prop.sink, Prop.barrel, Prop.bin, //
    ]),
    RoomLook(Color(0xFF4B4E9B), Color(0xFF37386E), Color(0xFF44468A), [
      Prop.vending, Prop.teddies, Prop.speaker, Prop.table, Prop.drum, //
    ]),
    RoomLook(Color(0xFF34407F), Color(0xFF7FD6E8), Color(0xFF69C6DA), [
      Prop.parasol, Prop.bath, Prop.hammock, Prop.sunbed, Prop.plant, //
    ], outside: true),
    RoomLook(Color(0xFF6B5B4B), Color(0xFF7A6A58), Color(0xFF6E5F4F), [
      Prop.crate, Prop.cannon, Prop.pipes, Prop.barrel, Prop.chest, //
    ]),
    RoomLook(Color(0xFF7A2E3A), Color(0xFF9C6B47), Color(0xFF8C5E3D), [
      Prop.bookcase, Prop.throne, Prop.fishTank, Prop.globe, Prop.chest, //
    ]),
  ],
};

/// Where the five searchable things stand.
const List<Offset> kPropSpots = [
  Offset(-2.75, 4.35),
  Offset(-0.45, 4.35),
  Offset(2.9, 4.35),
  Offset(-3.1, 1.5),
  Offset(3.1, 1.5),
];

/// Where a locked box stands.
const Offset kBoxSpot = Offset(1.35, 4.4);

/// Where people stand, one or two to a room.
const List<Offset> kPeopleSpots = [Offset(-1.35, 2.7), Offset(1.45, 2.6)];

void addProp(Scene3D s, Prop p, double x, double y, double time) {
  void b(double dx, double dy, double z, double hx, double hy, double hz, Color c, [Color? top]) =>
      _box(s, x + dx, y + dy, z, hx, hy, hz, c, top: top);
  void t(double dx, double dy, double z0, double z1, double r0, double r1, Color c, {int n = 8, Color? top}) =>
      _tube(s, V3(x + dx, y + dy, 0), z0, z1, r0, r1, c, n: n, top: top);
  void ball(double dx, double dy, double z, double r, Color c, [double tall = 1]) =>
      _ball(s, V3(x + dx, y + dy, z), r, c, tall: tall);
  // A flat patch on the front, [dy] in front of the middle.
  void face(double dx, double dy, double z, double hx, double hz, Color c) => s.quad(
    V3(x + dx, y - dy, z),
    _x * hx,
    kUp * hz,
    c,
    normal: const V3(0, -1, 0),
    lit: false,
    decal: true,
  );
  const steel = Color(0xFFB0BEC5);
  const leaf = Color(0xFF43A047);
  const bone = Color(0xFFFFF8E1);
  const books = [
    Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFFFFB300), //
    Color(0xFF43A047), Color(0xFF8E24AA), Color(0xFFFF7043),
  ];

  s.group(() {
    switch (p) {
      case Prop.bookcase:
        b(0, 0, 1.15, 0.85, 0.25, 1.15, _woodDark);
        for (var row = 0; row < 4; row++) {
          face(0, 0.251, 0.35 + row * 0.53, 0.76, 0.22, const Color(0xFF2B1A10));
          for (var i = 0; i < 9; i++) {
            final h = 0.13 + ((i * 7 + row * 5) % 4) * 0.022;
            face(-0.66 + i * 0.165, 0.256, 0.14 + row * 0.53 + h, 0.068, h, books[(i + row * 2) % 6]);
          }
        }
      case Prop.teddies:
        b(0, 0, 0.95, 0.85, 0.25, 0.95, const Color(0xFF7E57C2));
        for (var row = 0; row < 3; row++) {
          face(0, 0.251, 0.33 + row * 0.6, 0.76, 0.25, const Color(0xFF3B2470));
          for (var i = 0; i < 4; i++) {
            final c = const [Color(0xFFBF8040), Color(0xFFFFAB91), Color(0xFF90CAF9), Color(0xFFFFF176)][(i + row) % 4];
            final cx = -0.54 + i * 0.36, cz = 0.13 + row * 0.6;
            face(cx, 0.255, cz + 0.08, 0.1, 0.09, c);
            face(cx, 0.257, cz + 0.24, 0.085, 0.08, c);
            face(cx - 0.07, 0.256, cz + 0.32, 0.03, 0.03, c);
            face(cx + 0.07, 0.256, cz + 0.32, 0.03, 0.03, c);
            face(cx - 0.03, 0.259, cz + 0.26, 0.012, 0.015, kDark);
            face(cx + 0.03, 0.259, cz + 0.26, 0.012, 0.015, kDark);
          }
        }
      case Prop.desk:
        b(0, 0, 0.74, 0.85, 0.36, 0.05, _wood);
        b(-0.58, 0, 0.35, 0.22, 0.3, 0.35, _woodDark);
        b(0.58, 0, 0.35, 0.22, 0.3, 0.35, _woodDark);
        for (final dx in [-0.58, 0.58]) {
          for (final z in [0.2, 0.5]) {
            face(dx, 0.301, z, 0.17, 0.11, _wood);
            face(dx, 0.305, z, 0.03, 0.025, _brass);
          }
        }
        t(-0.5, 0, 0.79, 0.95, 0.03, 0.03, _brass);
        t(-0.5, 0, 0.95, 1.18, 0.18, 0.09, const Color(0xFF66BB6A));
        b(0.2, 0, 0.81, 0.17, 0.13, 0.02, Colors.white);
        b(0.55, 0.05, 0.85, 0.12, 0.09, 0.06, books[0]);
      case Prop.clock:
        b(0, 0, 0.2, 0.36, 0.24, 0.2, _woodDark);
        b(0, 0, 1.0, 0.26, 0.18, 0.65, _wood);
        b(0, 0, 1.92, 0.36, 0.23, 0.36, _woodDark);
        face(0, 0.236, 1.92, 0.27, 0.27, const Color(0xFFFFF8E1));
        face(0.0, 0.24, 2.02, 0.018, 0.1, kDark);
        face(0.06, 0.24, 1.93, 0.07, 0.016, kDark);
        face(0, 0.183, 1.0, 0.18, 0.52, const Color(0xFF2B1A10));
        face(sin(time * 3) * 0.08, 0.187, 0.75, 0.07, 0.07, _brass);
        face(sin(time * 3) * 0.04, 0.186, 1.1, 0.012, 0.32, _brass);
      case Prop.armchair:
        const c = Color(0xFFC62828);
        b(0, 0, 0.3, 0.42, 0.38, 0.2, c);
        b(0, 0.32, 0.75, 0.42, 0.12, 0.45, c);
        b(-0.5, 0, 0.45, 0.12, 0.42, 0.35, const Color(0xFFA31F1F));
        b(0.5, 0, 0.45, 0.12, 0.42, 0.35, const Color(0xFFA31F1F));
        b(0, -0.05, 0.54, 0.38, 0.33, 0.05, const Color(0xFFE57373));
      case Prop.globe:
        t(0, 0, 0, 0.08, 0.3, 0.26, _woodDark);
        t(0, 0, 0.08, 0.5, 0.05, 0.05, _wood);
        ball(0, 0, 0.88, 0.4, const Color(0xFF42A5F5));
        face(-0.12, 0.39, 0.95, 0.13, 0.12, leaf);
        face(0.13, 0.385, 0.8, 0.1, 0.13, leaf);
      case Prop.fridge:
        b(0, 0, 1, 0.55, 0.35, 1, const Color(0xFFE3F2FD));
        face(0, 0.352, 1.35, 0.53, 0.015, const Color(0xFF90A4AE));
        face(-0.42, 0.36, 1.6, 0.03, 0.14, steel);
        face(-0.42, 0.36, 1.0, 0.03, 0.2, steel);
        face(0.18, 0.36, 1.68, 0.1, 0.12, const Color(0xFFFFF176));
        face(0.05, 0.36, 0.95, 0.06, 0.06, books[0]);
        face(0.3, 0.36, 1.08, 0.06, 0.06, books[1]);
      case Prop.oven:
        b(0, 0, 0.5, 0.6, 0.36, 0.5, const Color(0xFF455A64), const Color(0xFF263238));
        face(0, 0.362, 0.4, 0.45, 0.25, kDark);
        face(0, 0.366, 0.36, 0.36, 0.14, Color.lerp(const Color(0xFFFF8F00), const Color(0xFFFFCA28), sin(time * 4).abs())!);
        for (var i = 0; i < 4; i++) {
          face(-0.4 + i * 0.27, 0.366, 0.85, 0.05, 0.05, Colors.white);
        }
        t(-0.22, 0, 1.0, 1.32, 0.24, 0.24, steel, top: const Color(0xFFFF7043));
        t(0.32, 0, 1.0, 1.12, 0.2, 0.2, books[0]);
      case Prop.sink:
        b(0, 0, 0.45, 0.75, 0.35, 0.45, const Color(0xFF81C784), Colors.white);
        for (final dx in [-0.37, 0.37]) {
          face(dx, 0.352, 0.42, 0.32, 0.34, const Color(0xFFA5D6A7));
          face(dx * 0.35, 0.356, 0.5, 0.025, 0.08, steel);
        }
        b(0, 0.05, 0.905, 0.4, 0.22, 0.01, steel, const Color(0xFF80DEEA));
        t(0, 0.25, 0.9, 1.25, 0.04, 0.04, steel);
        b(0, 0.14, 1.25, 0.04, 0.14, 0.035, steel);
        for (var i = 0; i < 3; i++) {
          t(0.58, 0, 0.92 + i * 0.05, 0.95 + i * 0.05, 0.13, 0.15, Colors.white);
        }
      case Prop.cake:
        t(0, 0, 0, 0.45, 0.42, 0.34, _wood);
        t(0, 0, 0.45, 0.5, 0.6, 0.6, Colors.white, n: 10);
        t(0, 0, 0.5, 0.8, 0.5, 0.5, const Color(0xFFF48FB1), n: 10);
        t(0, 0, 0.8, 1.05, 0.36, 0.36, Colors.white, n: 10);
        t(0, 0, 1.05, 1.25, 0.22, 0.22, const Color(0xFFF48FB1), n: 10);
        ball(0, 0, 1.33, 0.09, books[0]);
      case Prop.bin:
        t(0, 0, 0, 0.7, 0.28, 0.36, const Color(0xFF78909C));
        t(0, 0, 0.7, 0.78, 0.4, 0.38, const Color(0xFF546E7A));
        ball(0.06, 0, 0.8, 0.13, Colors.white);
        b(-0.14, 0, 0.84, 0.1, 0.05, 0.08, const Color(0xFFFFEB3B));
      case Prop.bed:
        b(0, 0.1, 0.28, 1.0, 0.55, 0.2, _woodDark);
        b(0, 0.1, 0.55, 0.96, 0.52, 0.1, Colors.white);
        b(0.25, 0.08, 0.62, 0.72, 0.54, 0.09, const Color(0xFF42A5F5), const Color(0xFF64B5F6));
        b(-0.68, 0.1, 0.7, 0.2, 0.36, 0.08, const Color(0xFFFFF8E1));
        b(-1.0, 0.1, 0.65, 0.06, 0.58, 0.55, _wood);
      case Prop.wardrobe:
        b(0, 0, 1.1, 0.75, 0.32, 1.1, _wood);
        for (final dx in [-0.36, 0.36]) {
          face(dx, 0.322, 1.1, 0.32, 0.95, _woodDark);
          face(dx, 0.324, 1.45, 0.22, 0.45, _wood);
          face(dx, 0.324, 0.55, 0.22, 0.3, _wood);
          face(dx * 0.25, 0.328, 1.05, 0.03, 0.06, _brass);
        }
      case Prop.chest:
        b(0, 0, 0.27, 0.62, 0.36, 0.27, _wood);
        b(0, 0, 0.63, 0.64, 0.38, 0.1, _woodDark);
        for (final dx in [-0.45, 0.45]) {
          face(dx, 0.385, 0.37, 0.05, 0.35, _brass);
        }
        face(0, 0.386, 0.5, 0.09, 0.1, _brass);
        face(0, 0.39, 0.49, 0.02, 0.04, kDark);
      case Prop.plant:
        t(0, 0, 0, 0.45, 0.22, 0.32, const Color(0xFFD87040));
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3 + 0.3;
          ball(cos(a) * 0.22, sin(a) * 0.2, 0.8 + (i % 3) * 0.16, 0.22, i.isEven ? leaf : const Color(0xFF66BB6A));
        }
        ball(0, 0, 1.2, 0.24, leaf);
      case Prop.mirror:
        b(0, 0.05, 1.05, 0.5, 0.06, 0.95, _brass);
        face(0, 0.02, 1.08, 0.4, 0.82, const Color(0xFFB3E5FC));
        face(-0.15, 0.024, 1.35, 0.05, 0.35, const Color(0xFFE1F5FE));
      case Prop.piano:
        b(0, 0.08, 0.7, 0.95, 0.28, 0.65, kDark);
        b(0, -0.26, 0.68, 0.9, 0.16, 0.06, kDark, Colors.white);
        for (var i = 0; i < 10; i++) {
          s.quad(V3(x - 0.76 + i * 0.17, y - 0.2, 0.745), _x * 0.035, _y * 0.09, kDark, normal: kUp, lit: false, decal: true);
        }
        face(0, 0.205, 1.05, 0.3, 0.18, const Color(0xFFFFF8E1));
        face(0, 0.423, 0.68, 0.9, 0.03, Colors.white);
        b(-0.8, -0.3, 0.3, 0.06, 0.06, 0.3, kDark);
        b(0.8, -0.3, 0.3, 0.06, 0.06, 0.3, kDark);
      case Prop.drum:
        t(0, 0, 0.08, 0.8, 0.5, 0.5, books[0], n: 10, top: const Color(0xFFFFF8E1));
        t(0, 0, 0.08, 0.16, 0.52, 0.52, _brass, n: 10);
        t(0, 0, 0.74, 0.83, 0.52, 0.52, _brass, n: 10, top: const Color(0xFFFFF8E1));
        b(-0.1, 0, 0.87, 0.3, 0.02, 0.02, _wood);
        b(0.1, 0.1, 0.87, 0.3, 0.02, 0.02, _wood);
      case Prop.harp:
        b(0, 0, 0.1, 0.42, 0.22, 0.1, _wood);
        b(-0.36, 0, 1.0, 0.06, 0.08, 0.85, _brass);
        b(0, 0, 1.8, 0.42, 0.08, 0.07, _brass);
        b(0.36, 0, 1.0, 0.09, 0.1, 0.85, _wood);
        for (var i = 0; i < 6; i++) {
          face(-0.24 + i * 0.09, 0.02, 0.98, 0.009, 0.78, Colors.white);
        }
      case Prop.speaker:
        b(0, 0, 0.85, 0.48, 0.35, 0.85, const Color(0xFF37474F));
        for (final (z, r) in [(0.55, 0.34), (1.3, 0.24)]) {
          final boom = r * (1 + sin(time * 8) * 0.04);
          face(0, 0.352, z, boom, boom, kDark);
          face(0, 0.356, z, boom * 0.6, boom * 0.6, const Color(0xFF90A4AE));
          face(0, 0.36, z, boom * 0.25, boom * 0.25, kDark);
        }
      case Prop.bigPlant:
        t(0, 0, 0, 0.5, 0.3, 0.42, const Color(0xFF5C6BC0));
        t(0, 0, 0.5, 1.5, 0.08, 0.06, const Color(0xFF558B2F));
        for (var i = 0; i < 7; i++) {
          final a = i * pi * 2 / 7;
          final sway = sin(time + i) * 0.03;
          s.poly([
            V3(x, y, 1.4), V3(x + cos(a) * 0.35 - sin(a) * 0.16, y + sin(a) * 0.3, 1.95 + sway),
            V3(x + cos(a) * 0.72, y + sin(a) * 0.45, 1.75 + sway + (i % 2) * 0.4),
            V3(x + cos(a) * 0.35 + sin(a) * 0.16, y + sin(a) * 0.3, 1.75 + sway),
          ], i.isEven ? leaf : const Color(0xFF7CB342));
        }
        ball(0, 0, 1.75, 0.2, books[0]);
      case Prop.cactus:
        t(0, 0, 0, 0.4, 0.28, 0.36, const Color(0xFFD87040));
        t(0, 0, 0.4, 1.6, 0.2, 0.18, leaf);
        ball(0, 0, 1.6, 0.18, leaf);
        b(-0.3, 0, 1.0, 0.14, 0.08, 0.08, leaf);
        t(-0.4, 0, 0.95, 1.4, 0.09, 0.08, leaf);
        b(0.3, 0, 0.85, 0.14, 0.08, 0.08, leaf);
        t(0.4, 0, 0.8, 1.2, 0.09, 0.08, leaf);
        ball(0, -0.05, 1.8, 0.09, const Color(0xFFF06292));
      case Prop.flowers:
        b(0, 0, 0.2, 0.85, 0.36, 0.2, _wood, const Color(0xFF5D4037));
        for (var i = 0; i < 7; i++) {
          final fx = -0.7 + i * 0.235, fy = i.isEven ? -0.14 : 0.14;
          t(fx, fy, 0.4, 0.68, 0.02, 0.02, leaf, n: 4);
          ball(fx, fy, 0.75, 0.12, books[i % 6]);
        }
      case Prop.barrel:
        t(0, 0, 0, 0.5, 0.36, 0.46, _wood, n: 10);
        t(0, 0, 0.5, 1.0, 0.46, 0.36, _wood, n: 10, top: _woodDark);
        t(0, 0, 0.16, 0.24, 0.415, 0.425, kDark, n: 10);
        t(0, 0, 0.76, 0.84, 0.425, 0.41, kDark, n: 10);
      case Prop.dino:
        b(0, 0, 0.08, 1.0, 0.34, 0.08, _woodDark);
        for (final dx in [-0.12, 0.25]) {
          b(dx, 0, 0.55, 0.06, 0.08, 0.42, bone);
          b(dx - 0.08, 0, 0.18, 0.14, 0.1, 0.04, bone);
        }
        for (var i = 0; i < 6; i++) {
          b(-0.3 + i * 0.14, 0, 1.15 - i * 0.02, 0.035, 0.16, 0.2 - i * 0.018, bone);
        }
        b(0.05, 0, 1.36, 0.46, 0.06, 0.05, bone);
        for (var i = 0; i < 4; i++) {
          b(0.58 + i * 0.13, 0, 1.2 - i * 0.12, 0.08, 0.05, 0.05, bone);
        }
        for (var i = 0; i < 4; i++) {
          b(-0.42 - i * 0.07, 0, 1.48 + i * 0.15, 0.06, 0.06, 0.08, bone);
        }
        b(-0.75, 0, 2.18, 0.3, 0.17, 0.12, bone);
        b(-0.78, 0, 1.98 + sin(time * 2) * 0.03, 0.26, 0.14, 0.04, bone);
        face(-0.65, 0.172, 2.21, 0.05, 0.05, kDark);
        for (var i = 0; i < 4; i++) {
          face(-0.98 + i * 0.12, 0.172, 2.04, 0.03, 0.04, Colors.white);
        }
      case Prop.egg:
        t(0, 0, 0, 0.35, 0.42, 0.36, const Color(0xFFCBA05A));
        ball(0, 0, 0.72, 0.3, const Color(0xFFB2DFDB), 1.3);
        face(-0.08, 0.31, 0.85, 0.05, 0.05, const Color(0xFF4DB6AC));
        face(0.1, 0.31, 0.68, 0.06, 0.06, const Color(0xFF4DB6AC));
      case Prop.crate:
        b(0, 0, 0.55, 0.55, 0.42, 0.55, const Color(0xFFC79A5B));
        for (final z in [0.08, 1.02]) {
          face(0, 0.422, z, 0.55, 0.08, _wood);
        }
        for (final dx in [-0.47, 0.47]) {
          face(dx, 0.424, 0.55, 0.08, 0.55, _wood);
        }
        face(0, 0.424, 0.55, 0.2, 0.13, books[0]);
        face(0, 0.428, 0.55, 0.15, 0.03, Colors.white);
      case Prop.mummy:
        b(0, 0, 1.0, 0.45, 0.28, 1.0, const Color(0xFFE0A526));
        ball(0, -0.02, 1.95, 0.3, const Color(0xFFE0A526));
        face(0, 0.282, 0.65, 0.34, 0.5, const Color(0xFF1E88E5));
        for (var i = 0; i < 4; i++) {
          face(0, 0.286, 0.28 + i * 0.25, 0.34, 0.05, _brass);
        }
        face(0, 0.33, 1.72, 0.22, 0.22, const Color(0xFFFFE0A3));
        face(-0.09, 0.335, 1.77, 0.05, 0.03, kDark);
        face(0.09, 0.335, 1.77, 0.05, 0.03, kDark);
        face(0, 0.335, 1.61, 0.06, 0.02, kDark);
      case Prop.pyramid:
        for (var i = 0; i < 5; i++) {
          final h = 0.8 - i * 0.16;
          b(0, 0, 0.13 + i * 0.25, h, h * 0.55, 0.125, i.isEven ? const Color(0xFFE8C66A) : const Color(0xFFD9B355));
        }
        face(0, 0.46, 0.13, 0.13, 0.13, kDark);
      case Prop.catStatue:
        b(0, 0, 0.25, 0.4, 0.32, 0.25, const Color(0xFFCBA05A));
        t(0, 0, 0.5, 1.05, 0.26, 0.17, kDark);
        ball(0, -0.03, 1.22, 0.2, kDark);
        for (final d in [-0.12, 0.12]) {
          t(d, -0.03, 1.34, 1.56, 0.07, 0.0, kDark, n: 4);
          face(d * 0.65, 0.245, 1.25, 0.045, 0.03, _brass);
        }
        t(0, 0, 0.98, 1.06, 0.2, 0.19, _brass);
      case Prop.rocket:
        for (var i = 0; i < 4; i++) {
          final a = i * pi / 2 + pi / 4;
          b(cos(a) * 0.36, sin(a) * 0.3, 0.35, 0.12, 0.05, 0.35, books[0]);
        }
        t(0, 0, 0.2, 1.7, 0.34, 0.34, Colors.white, n: 10);
        t(0, 0, 1.7, 2.7, 0.34, 0.0, books[0], n: 10);
        t(0, 0, 0.9, 1.0, 0.35, 0.35, books[1], n: 10);
        face(0, 0.36, 1.4, 0.16, 0.16, kDark);
        face(0, 0.365, 1.4, 0.12, 0.12, const Color(0xFF80DEEA));
      case Prop.telescope:
        for (final d in [-0.3, 0.3]) {
          b(d * 0.6, 0, 0.45, 0.035, 0.035, 0.45, _woodDark);
        }
        b(0, 0.2, 0.45, 0.035, 0.035, 0.45, _woodDark);
        s.box(V3(x, y, 1.2), const V3(0.8, 0, 0.6), _y, const V3(-0.6, 0, 0.8), 0.6, 0.13, 0.13, const Color(0xFF3949AB));
        s.box(V3(x + 0.42, y, 1.515), const V3(0.8, 0, 0.6), _y, const V3(-0.6, 0, 0.8), 0.1, 0.17, 0.17, _brass);
      case Prop.alien:
        t(0, 0, 0, 0.15, 0.4, 0.36, const Color(0xFF90A4AE));
        t(0, 0, 0.15, 0.85, 0.2, 0.14, const Color(0xFF66BB6A));
        ball(0, 0, 1.12, 0.32, const Color(0xFF9CCC65), 0.95);
        for (final d in [-0.13, 0.13]) {
          face(d, 0.32, 1.16, 0.085, 0.11, kDark);
          face(d - 0.02, 0.325, 1.2, 0.025, 0.03, Colors.white);
          t(d, 0, 1.38, 1.6, 0.015, 0.015, leaf, n: 4);
          ball(d, 0, 1.62, 0.05, _brass);
        }
        face(0, 0.31, 0.96, 0.07, 0.015, kDark);
      case Prop.planet:
        t(0, 0, 0, 0.1, 0.35, 0.3, steel);
        t(0, 0, 0.1, 0.8, 0.04, 0.04, steel, n: 5);
        ball(0, 0, 1.25, 0.45, const Color(0xFFFFB74D));
        for (var i = 0; i < 12; i++) {
          final a = i * pi / 6 + time * 0.4, a2 = a + pi / 6;
          V3 p(double a, double r) => V3(x + cos(a) * r, y + sin(a) * r, 1.25 + cos(a) * r * 0.25);
          s.poly([p(a, 0.52), p(a2, 0.52), p(a2, 0.68), p(a, 0.68)], const Color(0xFFBA68C8));
        }
      case Prop.till:
        b(0, 0, 0.45, 0.7, 0.36, 0.45, books[1], Colors.white);
        for (var i = 0; i < 5; i++) {
          face(-0.56 + i * 0.28, 0.362, 0.45, 0.07, 0.44, Colors.white);
        }
        b(0, 0, 1.03, 0.3, 0.22, 0.13, const Color(0xFF455A64));
        b(0, 0.1, 1.22, 0.22, 0.05, 0.1, kDark);
        face(0, -0.045, 1.22, 0.17, 0.06, const Color(0xFF69F0AE));
      case Prop.table:
        t(0, 0, 0, 0.06, 0.32, 0.3, kDark);
        t(0, 0, 0.06, 0.72, 0.05, 0.05, kDark);
        t(0, 0, 0.72, 0.79, 0.62, 0.62, Colors.white, n: 12);
        t(-0.25, 0, 0.79, 0.95, 0.09, 0.11, books[0], top: const Color(0xFF5D4037));
        t(0.22, 0, 0.79, 0.82, 0.2, 0.2, const Color(0xFFB3E5FC));
        t(0.22, 0, 0.82, 0.94, 0.12, 0.1, const Color(0xFFF48FB1));
      case Prop.wheel:
        b(0, 0.1, 0.5, 0.14, 0.14, 0.5, _woodDark);
        final turn = sin(time * 0.8) * 0.5;
        for (var i = 0; i < 8; i++) {
          final a = i * pi / 4 + turn, a2 = a + pi / 4;
          V3 p(double a, double r) => V3(x + cos(a) * r, y - 0.08, 1.2 + sin(a) * r);
          s.poly([p(a, 0.36), p(a2, 0.36), p(a2, 0.46), p(a, 0.46)], _wood);
          final n = V3(-sin(a), 0, cos(a)) * 0.025;
          s.poly([p(a, 0.05) - n, p(a, 0.6) - n, p(a, 0.6) + n, p(a, 0.05) + n], _wood);
        }
        b(0, -0.08, 1.2, 0.08, 0.05, 0.08, _brass);
      case Prop.radar:
        b(0, 0, 0.5, 0.6, 0.35, 0.5, const Color(0xFF607D8B));
        b(0, 0.1, 1.15, 0.48, 0.22, 0.2, const Color(0xFF455A64));
        face(-0.15, 0.13, 1.15, 0.2, 0.16, const Color(0xFF0B3D1E));
        final a = time * 2;
        face(-0.15 + cos(a) * 0.1, 0.135, 1.15 + sin(a) * 0.08, 0.03, 0.03, const Color(0xFF69F0AE));
        for (var i = 0; i < 6; i++) {
          face(-0.4 + i * 0.16, 0.352, 0.75, 0.05, 0.05, (time * 2 + i).floor() % 3 == 0 ? books[i] : const Color(0xFF37474F));
        }
      case Prop.lifeboat:
        for (final d in [-0.6, 0.6]) {
          b(d, 0, 0.15, 0.08, 0.34, 0.15, _woodDark);
        }
        s.box(V3(x, y, 0.52), _x, _y, kUp, 0.9, 0.34, 0.2, const Color(0xFFFF7043), top: _woodDark);
        b(0, 0, 0.76, 1.0, 0.4, 0.06, Colors.white, _wood);
        ball(-0.4, -0.36, 0.5, 0.16, Colors.white);
        ball(-0.4, -0.42, 0.5, 0.1, books[0]);
      case Prop.engine:
        b(0, 0, 0.5, 0.95, 0.4, 0.5, const Color(0xFF455A64));
        for (var i = 0; i < 3; i++) {
          final up = sin(time * 6 + i * 2.1) * 0.12;
          t(-0.55 + i * 0.55, 0, 1.0, 1.4, 0.2, 0.2, const Color(0xFF78909C));
          t(-0.55 + i * 0.55, 0, 1.4, 1.65 + up, 0.1, 0.1, _brass);
        }
        for (final d in [-0.5, 0.5]) {
          face(d, 0.402, 0.5, 0.26, 0.26, kDark);
          face(d, 0.406, 0.5, 0.2, 0.2, const Color(0xFFFFF8E1));
          final a = time * 3 + d;
          face(d + cos(a) * 0.09, 0.41, 0.5 + sin(a) * 0.09, 0.035, 0.035, books[0]);
        }
      case Prop.pipes:
        for (var i = 0; i < 3; i++) {
          final c = const [Color(0xFFD87040), Color(0xFF78909C), Color(0xFF66BB6A)][i];
          t(-0.45 + i * 0.45, 0, 0, 2.2, 0.13, 0.13, c);
          t(-0.45 + i * 0.45, 0, 0.5 + i * 0.5, 0.62 + i * 0.5, 0.18, 0.18, c);
        }
        b(0, 0, 1.75, 0.6, 0.09, 0.09, const Color(0xFFD87040));
        face(-0.45, 0.2, 1.15, 0.14, 0.14, books[0]);
      case Prop.sunbed:
        b(0.15, 0, 0.35, 0.58, 0.32, 0.05, const Color(0xFFFFEB3B));
        s.box(V3(x - 0.55, y, 0.52), const V3(0.6, 0, -0.8), _y, const V3(0.8, 0, 0.6), 0.28, 0.32, 0.05, const Color(0xFFFFEB3B));
        for (final d in [-0.4, 0.6]) {
          b(d, 0, 0.15, 0.04, 0.28, 0.15, Colors.white);
        }
        b(0.35, 0, 0.42, 0.22, 0.3, 0.02, const Color(0xFFE91E63));
      case Prop.parasol:
        t(0, 0, 0, 0.12, 0.3, 0.26, steel);
        t(0, 0, 0.12, 1.8, 0.035, 0.035, Colors.white, n: 5);
        for (var i = 0; i < 8; i++) {
          final a = i * pi / 4, a2 = a + pi / 4;
          s.poly([
            V3(x, y, 2.2),
            V3(x + cos(a) * 0.75, y + sin(a) * 0.6, 1.72),
            V3(x + cos(a2) * 0.75, y + sin(a2) * 0.6, 1.72),
          ], i.isEven ? books[0] : Colors.white);
        }
      case Prop.bath:
        for (final d in [-0.75, 0.75]) {
          b(d, -0.2, 0.08, 0.06, 0.06, 0.08, _brass);
          b(d, 0.2, 0.08, 0.06, 0.06, 0.08, _brass);
        }
        b(0, 0, 0.42, 0.95, 0.36, 0.28, Colors.white, const Color(0xFF80DEEA));
        for (final (i, dx) in [-0.6, -0.3, 0.0, 0.25].indexed) {
          ball(dx, i.isEven ? 0.1 : -0.12, 0.74 + sin(time * 2 + i) * 0.02, 0.15, Colors.white);
        }
        // A rubber duck.
        ball(0.5, -0.05, 0.78, 0.11, _brass);
        ball(0.56, -0.05, 0.92, 0.075, _brass);
        b(0.65, -0.05, 0.91, 0.04, 0.03, 0.015, const Color(0xFFFF7043));
        t(0.88, 0, 0.7, 1.0, 0.04, 0.04, steel);
        b(0.8, 0, 1.0, 0.11, 0.035, 0.035, steel);
      case Prop.throne:
        b(0, 0, 0.08, 0.6, 0.42, 0.08, const Color(0xFF8E1B3A));
        b(0, 0, 0.42, 0.42, 0.34, 0.26, _brass, const Color(0xFFC62828));
        b(0, 0.27, 1.2, 0.42, 0.08, 0.75, _brass);
        face(0, -0.185, 1.25, 0.32, 0.55, const Color(0xFFC62828));
        for (final d in [-0.4, 0.4]) {
          b(d, -0.02, 0.78, 0.07, 0.3, 0.06, _brass);
          ball(d, 0.27, 2.02, 0.09, const Color(0xFFE53935));
        }
        ball(0, 0.27, 2.08, 0.12, const Color(0xFF26C6DA));
      case Prop.cannon:
        s.box(V3(x, y, 0.62), const V3(0.94, 0, 0.34), _y, const V3(-0.34, 0, 0.94), 0.7, 0.19, 0.19, const Color(0xFF37474F));
        s.box(V3(x + 0.62, y, 0.85), const V3(0.94, 0, 0.34), _y, const V3(-0.34, 0, 0.94), 0.07, 0.24, 0.24, kDark);
        b(-0.15, 0, 0.32, 0.5, 0.2, 0.1, _wood);
        for (final d in [-0.42, 0.2]) {
          for (var i = 0; i < 8; i++) {
            final a = i * pi / 4, a2 = a + pi / 4;
            V3 p(double a, double r) => V3(x + d + cos(a) * r, y - 0.3, 0.26 + sin(a) * r);
            s.poly([p(a, 0), p(a, 0.26), p(a2, 0.26)], i.isEven ? _wood : _woodDark);
          }
        }
        for (final (dx, z) in [(-0.75, 0.1), (-0.95, 0.1), (-0.85, 0.27)]) {
          ball(dx + 0.15, -0.25, z, 0.1, kDark);
        }
      case Prop.fireplace:
        b(0, 0, 0.75, 0.85, 0.28, 0.75, const Color(0xFFA1563F));
        for (var row = 0; row < 5; row++) {
          for (var i = 0; i < 4; i++) {
            face(-0.62 + i * 0.4 + (row % 2) * 0.1, 0.281, 0.16 + row * 0.29, 0.13, 0.05, const Color(0xFFBF6D52));
          }
        }
        face(0, 0.284, 0.48, 0.48, 0.46, kDark);
        for (var i = 0; i < 5; i++) {
          final h = 0.2 + sin(time * 7 + i * 2).abs() * 0.16;
          face(-0.28 + i * 0.14, 0.288, 0.1 + h, 0.085, h, i.isEven ? const Color(0xFFFF7043) : const Color(0xFFFFB300));
        }
        face(0, 0.292, 0.09, 0.4, 0.05, _woodDark);
        b(0, 0, 1.55, 0.95, 0.34, 0.06, _woodDark);
        t(-0.55, 0, 1.61, 1.82, 0.07, 0.07, Colors.white);
        t(0.55, 0, 1.61, 1.82, 0.07, 0.07, Colors.white);
      case Prop.fishTank:
        b(0, 0, 0.3, 0.8, 0.32, 0.3, _woodDark);
        b(0, 0, 1.05, 0.8, 0.32, 0.45, const Color(0xFF4FC3F7));
        face(0, 0.322, 0.67, 0.78, 0.07, const Color(0xFFFFE0A3));
        for (final dx in [-0.6, 0.35, 0.62]) {
          face(dx + sin(time * 2 + dx) * 0.02, 0.324, 0.9, 0.035, 0.2, leaf);
        }
        for (var i = 0; i < 3; i++) {
          final fx = sin(time * (0.5 + i * 0.2) + i * 2) * 0.5;
          final way = cos(time * (0.5 + i * 0.2) + i * 2).sign;
          final z = 0.92 + i * 0.18;
          final c = const [Color(0xFFFF7043), Color(0xFFFFEB3B), Color(0xFFAB47BC)][i];
          face(fx, 0.328, z, 0.1, 0.055, c);
          face(fx - way * 0.12, 0.328, z, 0.035, 0.075, c);
          face(fx + way * 0.05, 0.332, z + 0.015, 0.014, 0.016, kDark);
        }
        b(0, 0, 1.53, 0.83, 0.35, 0.05, kDark);
      case Prop.vending:
        b(0, 0, 1.08, 0.6, 0.36, 1.08, const Color(0xFFD32F2F));
        face(-0.12, 0.362, 1.25, 0.4, 0.75, const Color(0xFF1C2333));
        for (var row = 0; row < 4; row++) {
          for (var i = 0; i < 3; i++) {
            face(-0.38 + i * 0.26, 0.366, 0.7 + row * 0.36, 0.08, 0.11, books[(row * 3 + i) % 6]);
          }
        }
        face(0.44, 0.366, 1.5, 0.1, 0.16, (time * 2).floor().isEven ? const Color(0xFF69F0AE) : const Color(0xFF2E9E5B));
        face(-0.12, 0.366, 0.27, 0.4, 0.1, kDark);
      case Prop.armour:
        b(0, 0, 0.06, 0.42, 0.32, 0.06, _woodDark);
        for (final d in [-0.13, 0.13]) {
          t(d, 0, 0.12, 0.85, 0.11, 0.1, steel);
          t(d * 2.5, 0, 0.85, 1.45, 0.08, 0.1, steel);
        }
        t(0, 0, 0.8, 1.5, 0.2, 0.28, const Color(0xFFCFD8DC));
        face(0, 0.3, 1.2, 0.035, 0.2, const Color(0xFF1E63B5));
        face(0, 0.302, 1.25, 0.12, 0.035, const Color(0xFF1E63B5));
        t(0, 0, 1.5, 1.85, 0.18, 0.19, steel);
        t(0, 0, 1.85, 2.0, 0.19, 0.05, steel);
        face(0, 0.2, 1.72, 0.13, 0.03, kDark);
        b(0, 0, 2.08, 0.03, 0.12, 0.09, books[0]);
      case Prop.hammock:
        for (final d in [-0.9, 0.9]) {
          b(d, 0, 0.7, 0.05, 0.05, 0.7, _wood);
        }
        for (var i = 0; i < 8; i++) {
          double sag(int k) => 1.15 - sin(k / 8 * pi) * 0.55;
          final x0 = x - 0.88 + i * 0.22, x1 = x0 + 0.22;
          final c = i.isEven ? const Color(0xFF26C6DA) : Colors.white;
          s.poly([V3(x0, y - 0.28, sag(i)), V3(x1, y - 0.28, sag(i + 1)), V3(x1, y + 0.28, sag(i + 1)), V3(x0, y + 0.28, sag(i))], c);
        }
    }
  });
}

/// A locked box with a puzzle on it.
void addLockedBox(Scene3D s, double x, double y, bool open, double time) {
  s.group(() {
    const c = Color(0xFF546E7A);
    _box(s, x, y, 0.42, 0.42, 0.32, 0.42, c);
    void face(double dx, double z, double hx, double hz, Color c, [double dy = 0]) => s.quad(
      V3(x + dx, y - 0.322 - dy, z),
      _x * hx,
      kUp * hz,
      c,
      normal: const V3(0, -1, 0),
      lit: false,
      decal: true,
    );
    if (open) {
      face(0, 0.42, 0.34, 0.34, kDark);
      s.quad(V3(x - 0.36, y - 0.6, 0.42), _y * 0.28, kUp * 0.36, const Color(0xFF78909C));
    } else {
      face(0, 0.42, 0.35, 0.35, const Color(0xFF78909C));
      face(-0.02, 0.45, 0.16, 0.16, _brass, 0.004);
      face(-0.02, 0.45, 0.1, 0.1, kDark, 0.008);
      final a = time * 1.5;
      face(-0.02 + cos(a) * 0.06, 0.45 + sin(a) * 0.06, 0.025, 0.025, Colors.white, 0.012);
      face(0.24, 0.45, 0.03, 0.1, _brass, 0.004);
    }
  });
}

/// The floor, walls and doors.
void addRoom(Scene3D s, RoomLook look, int seed) {
  void p(List<V3> pts, Color c, V3 n) => s.poly(pts, c, normal: n, floor: true);
  const w = kRoomHalf, d = kRoomDeep, h = kRoomHigh;
  // The floor comes forward past the camera's feet.
  const tile = 1.05;
  for (var i = 0; i < 8; i++) {
    for (var j = 0; j < 7; j++) {
      final x = -w + i * tile, y = -2.0 + j;
      p(
        [V3(x, y, 0), V3(x + tile, y, 0), V3(x + tile, y + 1, 0), V3(x, y + 1, 0)],
        (i + j).isEven ? look.floor : look.floor2,
        kUp,
      );
    }
  }
  // A rug in the middle.
  void rug(double hx, double hy, Color c) => p([
    V3(-hx, 0.9 - hy, 0), V3(hx, 0.9 - hy, 0), //
    V3(hx, 0.9 + hy, 0), V3(-hx, 0.9 + hy, 0),
  ], c, kUp);
  final rugColour = Color.lerp(look.wall, const Color(0xFFB03A4A), 0.55)!;
  rug(1.7, 1.15, Color.lerp(rugColour, _brass, 0.6)!);
  rug(1.58, 1.03, rugColour);
  rug(1.2, 0.7, Color.lerp(rugColour, Colors.white, 0.25)!);
  if (!look.outside) {
    p(
      const [
        V3(-w, kRoomFront, h), V3(w, kRoomFront, h), V3(w, d, h), V3(-w, d, h),
      ],
      Color.lerp(look.wall, Colors.white, 0.6)!,
      const V3(0, 0, -1),
    );
  }
  const back = V3(0, -1, 0);
  final trim = Color.lerp(look.wall, Colors.white, 0.45)!;
  final low = Color.lerp(look.wall, kDark, 0.28)!;
  // Everything on the back wall is on the front wall too.
  void onBack(double x, double z, double hx, double hz, Color c) {
    for (final (y, n) in [(d, back), (kRoomFront, back * -1)]) {
      p([
        V3(x - hx, y, z - hz), V3(x + hx, y, z - hz), //
        V3(x + hx, y, z + hz), V3(x - hx, y, z + hz),
      ], c, n);
    }
  }

  if (look.outside) {
    // A starry sky, the sea and a railing.
    onBack(0, 2.4, 9, 2.4, look.wall);
    onBack(0, 0.55, 9, 0.55, const Color(0xFF1B4F8F));
    for (var i = 0; i < 9; i++) {
      onBack(-4 + i * 1.0 + (i % 2) * 0.3, 0.3 + (i % 3) * 0.28, 0.25, 0.02, const Color(0xFF90CAF9));
    }
    onBack(2.2, 2.5, 0.35, 0.35, const Color(0xFFFFF59D));
    for (final (x, z) in [(-2.6, 2.6), (-2.2, 2.75), (0.4, 2.3), (0.8, 2.42)]) {
      onBack(x, z, 0.4, 0.13, const Color(0xFF7C88C2));
    }
    for (var i = 0; i < 14; i++) {
      onBack(-4 + i * 0.63, 1.5 + (i * 7 % 10) * 0.15, 0.018, 0.018, Colors.white);
    }
    for (var i = 0; i < 9; i++) {
      onBack(-w + i * 1.05, 0.5, 0.035, 0.5, Colors.white);
    }
    onBack(0, 1.0, w, 0.05, Colors.white);
    onBack(0, 0.55, w, 0.03, Colors.white);
  } else {
    onBack(0, h / 2, w, h / 2, look.wall);
    for (var i = 0; i < 8; i++) {
      onBack(-w + 0.52 + i * 1.05, 2, 0.2, h - 2, Color.lerp(look.wall, Colors.white, 0.08)!);
    }
    onBack(0, 0.45, w, 0.45, low);
    onBack(0, 0.92, w, 0.04, trim);
    onBack(0, h - 0.06, w, 0.06, trim);
    // A window and two pictures.
    final wx = seed.isEven ? 1.35 : -1.6;
    onBack(wx, 2.0, 0.55, 0.62, trim);
    onBack(wx, 2.0, 0.47, 0.54, const Color(0xFF14204A));
    onBack(wx + 0.18, 2.25, 0.13, 0.13, const Color(0xFFFFF59D));
    for (final (dx, dz) in [(-0.3, 0.3), (-0.2, -0.1), (0.1, -0.3), (0.32, -0.05)]) {
      onBack(wx + dx, 2 + dz, 0.015, 0.015, Colors.white);
    }
    onBack(wx, 2.0, 0.02, 0.54, trim);
    onBack(wx, 2.0, 0.47, 0.02, trim);
  }
  for (final side in [-1.0, 1.0]) {
    final n = V3(-side, 0, 0);
    void onSide(double y, double z, double hy, double hz, Color c) => p([
      V3(w * side, y - hy, z - hz), V3(w * side, y + hy, z - hz), //
      V3(w * side, y + hy, z + hz), V3(w * side, y - hy, z + hz),
    ], c, n);
    if (look.outside) {
      onSide(1.5, 2.4, 12, 2.4, look.wall);
      onSide(1.5, 0.55, 12, 0.55, const Color(0xFF1B4F8F));
      onSide(1.5, 0.5, 3.5, 0.04, Colors.white);
      onSide(1.5, 1.0, 3.5, 0.05, Colors.white);
    } else {
      onSide(1.5, h / 2, 3.5, h / 2, Color.lerp(look.wall, kDark, 0.1)!);
      onSide(1.5, 0.45, 3.5, 0.45, low);
      onSide(1.5, 0.92, 3.5, 0.04, trim);
    }
    if (!look.outside) {
      // A painting.
      onSide(0.2, 1.9, 0.75, 0.55, _brass);
      onSide(0.2, 1.9, 0.65, 0.45, side < 0 ? const Color(0xFF90CAF9) : const Color(0xFFFFCC80));
      onSide(0.2, 1.62, 0.65, 0.17, side < 0 ? const Color(0xFF43A047) : const Color(0xFF1E88E5));
      onSide(0.45, 2.1, 0.12, 0.12, const Color(0xFFFFF59D));
      onSide(-0.05, 1.82, 0.12, 0.2, side < 0 ? const Color(0xFF8D5A34) : Colors.white);
    }
    // The door to the next room.
    onSide(3.2, 1.05, 0.62, 1.08, trim);
    onSide(3.2, 1.0, 0.52, 1.0, _woodDark);
    onSide(3.2, 1.42, 0.34, 0.38, _wood);
    onSide(3.2, 0.5, 0.34, 0.34, _wood);
    onSide(2.8, 0.98, 0.05, 0.05, _brass);
  }
}

/// The treasure, for the front of the case.
class TreasurePainter extends CustomPainter {
  final String place;
  final double time;
  TreasurePainter(this.place, this.time);

  @override
  void paint(Canvas canvas, Size size) {
    final s = Scene3D(
      const V3(0, -5, 1.1),
      const V3(0, 1, -0.12),
      size.height * 2.4,
      Offset(size.width / 2, size.height / 2),
      fogFar: 1e9,
      fogMax: 0,
    )..decalsInOrder = true;
    final a = time * 0.8;
    s.group(() {
      _tube(s, const V3(0, 0, -0.45), 0, 0.35, 0.5, 0.42, const Color(0xFF8E1B3A), n: 10);
      switch (place) {
        case 'manor':
          V3 g(int i, double r, double z) =>
              V3(cos(a + i * pi / 4) * r, sin(a + i * pi / 4) * r, z);
          for (var i = 0; i < 8; i++) {
            final c = i.isEven ? const Color(0xFF80DEEA) : const Color(0xFFE0F7FA);
            s.poly([g(i, 0.45, 0.65), g(i + 1, 0.45, 0.65), const V3(0, 0, 0)], c);
            s.poly([g(i, 0.45, 0.65), g(i + 1, 0.45, 0.65), g(i + 1, 0.28, 0.85), g(i, 0.28, 0.85)], c);
          }
          s.poly([for (var i = 0; i < 8; i++) g(i, 0.28, 0.85)], Colors.white);
        case 'museum':
          final f = V3(sin(a) * 0.5, -1, 0).unit;
          final r = f.cross(kUp).unit;
          _ball(s, const V3(0, 0, 0.38), 0.42, _brass, tall: 0.95);
          for (final side in [-1.0, 1.0]) {
            _tube(s, V3(0, 0, 0) + r * (0.24 * side), 0.6, 1.0, 0.14, 0, _brass, n: 4);
            void d(double rt, double z, double w, double h, Color c, double fw) => s.quad(
              f * fw + r * rt + kUp * z, r * w, kUp * h, c,
              normal: f, lit: false, decal: true,
            );
            d(side * 0.16, 0.45, 0.08, 0.05, const Color(0xFF00897B), 0.44);
            d(side * 0.16, 0.45, 0.02, 0.05, kDark, 0.45);
            d(side * 0.24, 0.27, 0.12, 0.01, kDark, 0.44);
            d(0, 0.32, 0.04, 0.03, const Color(0xFFD84315), 0.45);
          }
        default:
          _tube(s, const V3(0, 0, 0), 0, 0.3, 0.42, 0.45, _brass, n: 10);
          for (var i = 0; i < 6; i++) {
            final b = a + i * pi / 3;
            final p = V3(cos(b) * 0.43, sin(b) * 0.43, 0);
            _tube(s, p, 0.28, 0.65, 0.12, 0, _brass, n: 4);
            _ball(s, p + const V3(0, 0, 0.68), 0.05, const Color(0xFFE53935));
          }
          for (var i = 0; i < 6; i++) {
            final b = a + (i + 0.5) * pi / 3;
            _ball(s, V3(cos(b) * 0.44, sin(b) * 0.44, 0.15), 0.06, const Color(0xFF1E88E5));
          }
      }
    });
    s.draw(canvas);
  }

  @override
  bool shouldRepaint(TreasurePainter old) => old.time != time;
}
