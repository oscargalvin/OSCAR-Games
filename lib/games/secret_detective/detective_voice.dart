import 'detective_voice_stub.dart'
    if (dart.library.js_interop) 'detective_voice_web.dart';

/// How high and how fast each suspect talks.
const Map<String, (double, double)> _voices = {
  'crumpet': (1.4, 0.9),
  'pickle': (0.8, 0.95),
  'bernardo': (0.95, 1.2),
  'custard': (0.5, 0.95),
  'violet': (1.6, 1.0),
  'bumble': (0.65, 0.85),
  'doodle': (1.1, 1.05),
  'zoom': (1.3, 1.4),
  'magnus': (0.4, 0.85),
  'gadget': (1.75, 0.95),
  'pete': (1.15, 1.25),
  'bling': (1.5, 0.8),
  'clank': (0.6, 1.05),
  'mystic': (1.2, 0.75),
  'turnip': (0.7, 0.85),
  'bella': (1.7, 1.1),
  'major': (0.45, 1.15),
  'rocky': (0.85, 1.3),
  'judge': (0.55, 0.8),
  'coach': (1.25, 1.3),
};

/// Says [line] out loud in a suspect's voice, if this device can.
void sayAloud(String who, String line) {
  final (pitch, rate) = _voices[who] ?? (1.0, 1.0);
  // Voices spell out shouting and read out brackets, so tidy it up.
  final text = line
      .replaceAll(RegExp(r'\(.*?\)'), '')
      .replaceAllMapped(RegExp(r'\b[A-Z]{2,}\b'), (m) => m[0]!.toLowerCase());
  speak(text, pitch, rate);
}

void hush() => stopSpeaking();
