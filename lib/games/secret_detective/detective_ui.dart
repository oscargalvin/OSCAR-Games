import 'package:flutter/material.dart';

// Colours and buttons shared by The Secret Detective's screens.

const Color kNight = Color(0xFF14182E);
const Color kPaper = Color(0xFFFFF4D9);
const Color kPaperDark = Color(0xFFEBD9AE);
const Color kInkBlue = Color(0xFF2A2440);
const Color kLamp = Color(0xFFFFC93C);
const Color kStop = Color(0xFFE5484D);
const Color kGo = Color(0xFF2E9E5B);

/// A chunky button with a hard shadow.
class CaseButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;
  final bool done;
  final double size;
  const CaseButton(
    this.text, {
    super.key,
    this.icon,
    this.color = kLamp,
    this.textColor = kInkBlue,
    this.onTap,
    this.done = false,
    this.size = 15,
  });

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return Semantics(
      button: true,
      enabled: !off,
      child: MouseRegion(
        cursor: off ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Opacity(
            opacity: off ? 0.45 : 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kInkBlue, width: 2),
                boxShadow: const [
                  BoxShadow(color: kInkBlue, offset: Offset(0, 3)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: size + 5, color: textColor),
                    if (text.isNotEmpty) const SizedBox(width: 6),
                  ],
                  if (text.isNotEmpty)
                    Flexible(
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: textColor,
                          fontSize: size,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  if (done) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.check_circle, size: 16, color: textColor),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A piece of paper to put things on.
class PaperCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  const PaperCard({
    super.key,
    required this.child,
    this.color = kPaper,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kInkBlue, width: 2.5),
      boxShadow: const [
        BoxShadow(color: Color(0x66000000), offset: Offset(0, 5)),
      ],
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: kInkBlue, fontSize: 15, height: 1.3),
      child: child,
    ),
  );
}

const TextStyle kTitleInk = TextStyle(
  color: kInkBlue,
  fontSize: 21,
  height: 1.1,
  fontWeight: FontWeight.w900,
);
