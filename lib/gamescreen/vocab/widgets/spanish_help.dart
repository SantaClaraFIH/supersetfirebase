import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../l10n.dart';
import '../theme.dart';

const _spanishColor = Color(0xFF0E9384);

/// For a screen with an "Español" help button. The app is in English; a tap
/// shows the Spanish next to it for [spanishHelpTime], then it goes away
/// again, so children keep reading and answering in English.
mixin SpanishHelp<T extends StatefulWidget> on State<T> {
  /// True while the Spanish is on screen.
  bool showSpanish = false;
  Timer? _hide;

  void peekSpanish() {
    _hide?.cancel();
    setState(() => showSpanish = true);
    _hide = Timer(spanishHelpTime, () {
      if (mounted) setState(() => showSpanish = false);
    });
  }

  /// Takes the Spanish away now (e.g. for the next question). Call inside
  /// `setState`.
  void hideSpanish() {
    _hide?.cancel();
    showSpanish = false;
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }
}

/// The "Español" button, for the top right of every children's screen.
class SpanishButton extends StatelessWidget {
  final bool active;
  final VoidCallback onTap;

  const SpanishButton({super.key, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: FilledButton.icon(
      key: const Key('spanish-help'),
      style: FilledButton.styleFrom(
        backgroundColor: active ? _spanishColor : Colors.white,
        foregroundColor: active ? Colors.white : _spanishColor,
        side: const BorderSide(color: _spanishColor, width: 2),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      icon: const Icon(Icons.translate_rounded, size: 24),
      label: Text(
        helpTexts.name,
        style: wordStyle(
          size: 20,
          color: active ? Colors.white : _spanishColor,
        ),
      ),
      onPressed: onTap,
    ),
  );
}

/// English text and, while help is showing, the Spanish under it (smaller,
/// in the help colour, so it is clearly the helper and not the lesson).
class WithSpanish extends StatelessWidget {
  final String english;

  /// Null when help is not showing.
  final String? spanish;
  final TextStyle style;

  /// Spanish size as a share of the English size.
  final double scale;

  /// Spanish colour; defaults to the help colour. Use white on bright tiles.
  final Color? spanishColor;
  final CrossAxisAlignment align;

  const WithSpanish(
    this.english, {
    super.key,
    required this.spanish,
    required this.style,
    this.scale = 0.6,
    this.spanishColor,
    this.align = CrossAxisAlignment.center,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: align,
    children: [
      Text(
        english,
        style: style,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
      ),
      if (spanish != null)
        Text(
          spanish!,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(
            fontSize: (style.fontSize ?? 20) * scale,
            color: spanishColor ?? _spanishColor,
            fontStyle: FontStyle.italic,
            height: 1.1,
          ),
        ),
    ],
  );
}
