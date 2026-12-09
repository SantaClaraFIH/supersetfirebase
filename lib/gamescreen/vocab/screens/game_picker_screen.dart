import 'package:flutter/material.dart';

import '../data/session.dart';
import '../data/speaker.dart';
import '../l10n.dart';
import '../models/activity.dart';
import '../theme.dart';
import '../widgets/spanish_help.dart';
import 'bridge_run_screen.dart';
import 'bubble_pop_screen.dart';
import 'flashcard_screen.dart';
import 'memory_match_screen.dart';
import 'quiz_screen.dart';

/// The child picks which game to play; the app picks the words.
class GamePickerScreen extends StatefulWidget {
  final String category;
  final Session session;
  final Speaker speaker;

  const GamePickerScreen({
    super.key,
    required this.category,
    required this.session,
    required this.speaker,
  });

  @override
  State<GamePickerScreen> createState() => _GamePickerScreenState();
}

class _GamePickerScreenState extends State<GamePickerScreen> with SpanishHelp {
  String get category => widget.category;
  Session get session => widget.session;
  Speaker get speaker => widget.speaker;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(category);

    Widget game(IconData icon, Activity activity, Widget Function() screen) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: BigTile(
              color: color,
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => screen()),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 120, color: Colors.white),
                  const SizedBox(height: 8),
                  WithSpanish(
                    enTexts.game(activity),
                    spanish: showSpanish ? helpTexts.game(activity) : null,
                    style: wordStyle(size: 32, color: Colors.white),
                    scale: 0.75,
                    spanishColor: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: WithSpanish(
          session.groupName(category),
          spanish: showSpanish
              ? session.groupName(category, helpLanguage)
              : null,
          style: wordStyle(size: showSpanish ? 28 : 36, color: color),
        ),
        actions: [SpanishButton(active: showSpanish, onTap: peekSpanish)],
      ),
      body: Row(
        children: [
          game(
            Icons.style,
            Activity.flashcard,
            () => FlashcardScreen(
              category: category,
              session: session,
              speaker: speaker,
            ),
          ),
          game(
            Icons.search,
            Activity.pictureQuiz,
            () => QuizScreen(
              category: category,
              session: session,
              speaker: speaker,
            ),
          ),
          game(
            Icons.bubble_chart_rounded,
            Activity.bubblePop,
            () => BubblePopScreen(
              category: category,
              session: session,
              speaker: speaker,
            ),
          ),
          game(
            Icons.grid_view_rounded,
            Activity.memoryMatch,
            () => MemoryMatchScreen(
              category: category,
              session: session,
              speaker: speaker,
            ),
          ),
          game(
            Icons.directions_run_rounded,
            Activity.bridgeRun,
            () => BridgeRunScreen(
              category: category,
              session: session,
              speaker: speaker,
            ),
          ),
        ],
      ),
    );
  }
}
