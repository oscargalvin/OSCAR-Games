import 'dart:js_interop';

@JS('speechSynthesis')
external _Synth? get _synth;

extension type _Synth._(JSObject _) implements JSObject {
  external void speak(_Words words);
  external void cancel();
}

@JS('SpeechSynthesisUtterance')
extension type _Words._(JSObject _) implements JSObject {
  external factory _Words(String text);
  external set pitch(double v);
  external set rate(double v);
  external set lang(String v);
}

void speak(String text, double pitch, double rate) {
  try {
    final synth = _synth;
    if (synth == null) return;
    synth.cancel();
    synth.speak(
      _Words(text)
        ..lang = 'en-GB'
        ..pitch = pitch
        ..rate = rate,
    );
  } catch (_) {
    // Some browsers can't. The words are on the screen anyway.
  }
}

void stopSpeaking() {
  try {
    _synth?.cancel();
  } catch (_) {}
}
