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
