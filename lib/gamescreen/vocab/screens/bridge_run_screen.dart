import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../data/session.dart';
import '../data/speaker.dart';
import '../l10n.dart';
import '../logic/scoring.dart';
import '../models/activity.dart';
import '../models/word.dart';
import '../theme.dart';
import '../widgets/bridge_scene.dart';
import '../widgets/score.dart';
import '../widgets/spanish_help.dart';
import '../widgets/word_picture.dart';
import 'round_done_screen.dart';

/// Bridge Run: cross a rope bridge over a river. A picture shows what to
/// find; three planks ahead each say a word when tapped. Step on the plank
/// that says the picture's word to move forward. Three wrong steps and the
/// child falls in (splash, round over). Reach the far side to win.
///
/// This tests the reverse direction of Find it and Bubble Pop: see the
/// picture, recognise the spoken word. Every step is logged like a quiz
/// answer, so it feeds the adaptive engine.
class BridgeRunScreen extends StatefulWidget {
  final String category;
  final Session session;
  final Speaker speaker;

  const BridgeRunScreen({
    super.key,
    required this.category,
    required this.session,
    required this.speaker,
  });

  @override
  State<BridgeRunScreen> createState() => _BridgeRunScreenState();
}

class _BridgeRunScreenState extends State<BridgeRunScreen>
    with SingleTickerProviderStateMixin, SpanishHelp {
  /// Shakes the whole screen on a wrong step (harder on the final fall).
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );
  double _shakeStrength = 14;

  static const _lang = defaultLanguage;

  late Word _word;
  late List<Word> _options;
  final _asked = <String>{};
  late final int _poolSize = widget.session.words.pool(widget.category).length;
  final _timer = Stopwatch();

  /// Planks crossed so far (0..bridgeLength).
  int _step = 0;
  int _lives = bridgeLives;
  bool _hard = false;
  bool _locked = false;
  bool _over = false;

  /// Plank just stepped on, until the next question.
  Word? _stepped;
  RunnerMood _mood = RunnerMood.running;
  int _points = 0, _streak = 0, _bestStreak = 0, _correct = 0, _questions = 0;
  AnswerPoints? _gain;

  /// Whether the child looked at the Spanish for this question.
  bool _helped = false;

  /// "Español": the planks show their Spanish under the English, and
  /// their speakers say it in Spanish. Nothing is said by itself and the
  /// picture gets no Spanish, so the answer is not given away. The answer
  /// then counts as helped, so the word comes back for more practice.
  void _spanish() {
    if (_over) return;
    if (!_locked) _helped = true;
    peekSpanish();
    // Asked after a wrong step: stay on this question a little longer, so
    // the right word can be read and heard in Spanish before it goes.
    final missed = _stepped != null && _stepped!.id != _word.id;
    if (missed && _lives > 0) {
      _stay?.cancel();
      _stay = Timer(bridgeHelpStay, () {});
    }
  }

  /// Running while a missed question stays up for the Spanish help.
  Timer? _stay;

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _stay?.cancel();
    _shake.dispose();
    super.dispose();
  }

  void _next() {
    if (_over || !mounted) return;
    if (_asked.length >= _poolSize) {
      // Out of new words before the far side (small group, or some misses):
      // bring this round's words back, except the one just asked. The
      // adaptive order puts the ones the child missed first. The round only
      // ends at the flag or in the river.
      final last = _word.id;
      _asked
        ..clear()
        ..add(last);
    }
    final session = widget.session;
    final pick = session.nextPick(widget.category, askedThisRound: _asked);
    setState(() {
      _word = pick.word;
      _asked.add(_word.id);
      _hard = session.isHard(_word);
      _options = session.optionsFor(_word, count: 2);
      _stepped = null;
      _gain = null;
      _locked = false;
      _helped = false;
      hideSpanish();
      _mood = RunnerMood.running;
    });
    _timer
      ..reset()
      ..start();
  }

  /// Hear a plank's word without stepping on it.
  /// While the Spanish help is showing, it is said in Spanish (and the
  /// help stays up a little longer).
  void _hear(Word w) {
    if (showSpanish) peekSpanish();
    if (showSpanish && (_stay?.isActive ?? false)) {
      _stay!.cancel();
      _stay = Timer(bridgeHelpStay, () {});
    }
    widget.speaker.say(w, showSpanish ? helpLanguage : _lang);
  }

  Future<void> _stepOn(Word chosen) async {
    if (_locked || _over) return;
    _locked = true;
    _timer.stop();
    final right = chosen.id == _word.id;
    _questions++;
    _streak = right ? _streak + 1 : 0;
    if (_streak > _bestStreak) _bestStreak = _streak;
    final gain = scoreAnswer(
      correct: right,
      streak: _streak,
      latency: _timer.elapsed,
      hard: _hard,
      helped: _helped,
    );
    setState(() {
      _stepped = chosen;
      _points += gain.total;
      if (right) {
        _correct++;
        _step++;
        _gain = gain;
        _mood = RunnerMood.hop;
      } else {
        _lives--;
        _mood = _lives <= 0 ? RunnerMood.fall : RunnerMood.stumble;
      }
    });
    if (!right) {
      _shakeStrength = _lives <= 0 ? 24 : 14;
      _shake.forward(from: 0);
      HapticFeedback.mediumImpact();
    }
    widget.speaker.say(_word, _lang);
    await widget.session.record(
      activity: Activity.bridgeRun,
      word: _word,
      chosen: chosen,
      latency: _timer.elapsed,
      helped: _helped,
    );
    await Future.delayed(
      right ? const Duration(milliseconds: 1500) : bridgeMissTime,
    );
    while (mounted && (_stay?.isActive ?? false)) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;
    if (_step >= bridgeLength) return _finish(won: true);
    if (_lives <= 0) return _finish(won: false);
    _next();
  }

  Future<void> _finish({required bool won}) async {
    if (_over || !mounted) return;
    _over = true;
    setState(() {
      if (won) _mood = RunnerMood.won;
    });
    // Let the child see the win or the splash before the score screen.
    await Future.delayed(const Duration(milliseconds: 2900));
    if (won) _points += pointsRoundDone + pointsBridgeCrossed;
    final outcome = await widget.session.finishRound(
      activity: Activity.bridgeRun,
      category: widget.category,
      points: _points,
      correct: _correct,
      questions: _questions,
      bestStreak: _bestStreak,
    );
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => RoundDoneScreen(
          stars: bridgeStars(_step, lives: _lives),
          outcome: outcome,
          bestStreak: _bestStreak,
          title: (t) => won ? t.madeIt : t.fellIn,
          playAgain: () => BridgeRunScreen(
            category: widget.category,
            session: widget.session,
            speaker: widget.speaker,
          ),
        ),
      ),
    );
  }

  /// The page, jolted sideways (and a little up and down) while [_shake]
  /// runs, fading out.
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _shake,
    builder: (context, child) {
      final v = _shake.value;
      final fade = _shake.isAnimating ? 1 - v : 0.0;
      return Transform.translate(
        key: const Key('shake'),
        offset: Offset(
          sin(v * pi * 10) * _shakeStrength * fade,
          cos(v * pi * 8) * _shakeStrength * 0.3 * fade,
        ),
        child: child,
      );
    },
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final color = categoryColor(widget.category);
    const t = enTexts;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            for (var i = 0; i < bridgeLives; i++)
              Icon(
                i < _lives
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                key: ValueKey('life-$i-${i < _lives}'),
                color: const Color(0xFFFF5C7A),
                size: 34,
              ),
            const SizedBox(width: 16),
            Expanded(
              child: LinearProgressIndicator(
                value: _step / bridgeLength,
                minHeight: 12,
                borderRadius: BorderRadius.circular(6),
                color: color,
                backgroundColor: color.withValues(alpha: 0.2),
              ),
            ),
          ],
        ),
        actions: [
          SpanishButton(active: showSpanish, onTap: _spanish),
          ScorePill(_points),
        ],
      ),
      body: Column(
        children: [
          // The question: what to find, and the three planks to choose from.
          // Kept apart from the scene so nothing ever covers the runner.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: LayoutBuilder(
              builder: (context, box) {
                final picture = Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: color, width: 5),
                        boxShadow: const [
                          BoxShadow(color: Color(0x22000000), blurRadius: 10),
                        ],
                      ),
                      child: WordPicture(_word, size: 96),
                    ),
                    if (_gain != null)
                      Positioned(
                        right: -18,
                        top: -10,
                        child: _Gain(_gain!, streak: _streak, tricky: t.tricky),
                      ),
                  ],
                );
                final planks = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final w in _options)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _Plank(
                          key: ValueKey('plank-${w.id}'),
                          word: w,
                          color: color,
                          state: _stepped == null
                              ? _PlankState.idle
                              : w.id == _word.id
                              ? _PlankState.right
                              : w.id == _stepped!.id
                              ? _PlankState.cracked
                              : _PlankState.idle,
                          onHear: () => _hear(w),
                          spanish: showSpanish,
                          onStep: () => _stepOn(w),
                          hearLabel: t.sayIt,
                          lang: _lang,
                        ),
                      ),
                  ],
                );
                // Side by side when there is room, else picture on top.
                return box.maxWidth >= 820
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [picture, const SizedBox(width: 40), planks],
                      )
                    : Column(
                        children: [
                          picture,
                          const SizedBox(height: 12),
                          FittedBox(child: planks),
                        ],
                      );
              },
            ),
          ),
          Expanded(
            child: BridgeScene(
              step: _step,
              length: bridgeLength,
              mood: _mood,
              accent: color,
            ),
          ),
        ],
      ),
    );
  }
}

enum _PlankState { idle, right, cracked }

/// An answer plank: tap the plank to step on it; tap its round speaker
/// button to hear the word first. Shows the word too, for readers.
class _Plank extends StatelessWidget {
  final Word word;
  final Color color;
  final _PlankState state;
  final VoidCallback onHear;
  final VoidCallback onStep;
  final String hearLabel;
  final String lang;

  /// Whether to show the Spanish under the word.
  final bool spanish;

  const _Plank({
    super.key,
    required this.word,
    required this.color,
    required this.state,
    required this.onHear,
    required this.onStep,
    required this.hearLabel,
    required this.lang,
    required this.spanish,
  });

  @override
  Widget build(BuildContext context) {
    final wood = switch (state) {
      _PlankState.idle => const Color(0xFFC98A4B),
      _PlankState.right => const Color(0xFF3CC46B),
      _PlankState.cracked => const Color(0xFF8D6E63),
    };
    return GestureDetector(
      onTap: onStep,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 210,
        height: 92,
        padding: const EdgeInsets.only(left: 10, right: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [wood, Color.lerp(wood, Colors.black, 0.18)!],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF6D4C41), width: 4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x44000000),
              blurRadius: 8,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            // Speaker: hear the word without stepping.
            Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 2,
              child: IconButton(
                key: ValueKey('hear-${word.id}'),
                onPressed: onHear,
                tooltip: hearLabel,
                iconSize: 30,
                color: color,
                icon: const Icon(Icons.volume_up_rounded),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Center(
                // The word stays on a cracked plank, so the child can
                // still read it (and ask for it in Spanish).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: WithSpanish(
                    word.label(lang),
                    spanish: spanish ? word.label(helpLanguage) : null,
                    style: wordStyle(size: 28, color: Colors.white),
                    scale: 0.75,
                    spanishColor: const Color(0xFFFFF3C4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "+20 🔥 3" after a right step.
class _Gain extends StatelessWidget {
  final AnswerPoints gain;
  final int streak;
  final String tricky;

  const _Gain(this.gain, {required this.streak, required this.tricky});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFF3CC46B),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '+${gain.total}',
          key: const Key('gain'),
          style: wordStyle(size: 28, color: Colors.white),
        ),
        if (gain.hard > 0) ...[
          const SizedBox(width: 8),
          const Icon(Icons.bolt_rounded, color: gold),
          Text(tricky, style: wordStyle(size: 20, color: Colors.white)),
        ],
        if (streak >= 2) ...[
          const SizedBox(width: 8),
          const Icon(Icons.local_fire_department_rounded, color: gold),
          Text('$streak', style: wordStyle(size: 22, color: Colors.white)),
        ],
      ],
    ),
  );
}

/// Stars for a Bridge Run: crossing with lives to spare earns three.
int bridgeStars(int step, {required int lives}) => step >= bridgeLength
    ? (lives >= 2 ? 3 : 2)
    : step >= bridgeLength ~/ 2
    ? 1
    : 1;
