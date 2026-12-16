import 'package:flutter/material.dart';

import '../config.dart';
import '../data/session.dart';
import '../data/speaker.dart';
import '../l10n.dart';
import '../models/activity.dart';
import '../models/learner.dart';
import '../theme.dart';
import '../widgets/score.dart';
import '../widgets/spanish_help.dart';
import '../widgets/word_picture.dart';
import 'game_picker_screen.dart';
import 'kid_picker_screen.dart';
import 'teacher_screen.dart';

/// Children pick a category here: one bright tile per group, plus "Mix
/// everything". Their level and points sit on top.
class HomeScreen extends StatefulWidget {
  final Session session;
  final Speaker speaker;

  /// The child playing, if picked on the (currently unused) kid picker.
  final Learner? learner;

  /// Name to greet, when the player came from a host app or the link.
  final String? playerName;

  /// Leaves the game (back to a host app). No exit button when null.
  final VoidCallback? onExit;

  const HomeScreen({
    super.key,
    required this.session,
    required this.speaker,
    this.learner,
    this.playerName,
    this.onExit,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SpanishHelp {
  Session get session => widget.session;
  Learner? get learner => widget.learner;

  void _openGroup(String category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GamePickerScreen(
          category: category,
          session: session,
          speaker: widget.speaker,
        ),
      ),
    );
  }

  /// Redraws everything when the points change.
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: session, builder: (context, _) => _page());

  Widget _page() {
    final words = session.words;
    const t = enTexts;
    final es = showSpanish ? helpTexts : null;
    return Scaffold(
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          'build $buildLabel',
          textAlign: TextAlign.end,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ),
      appBar: AppBar(
        leading: widget.onExit == null
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: t.exit,
                onPressed: widget.onExit,
              ),
        title: learner == null
            ? _title(
                widget.playerName == null
                    ? t.learnToday
                    : t.hi(widget.playerName!),
                es == null
                    ? null
                    : widget.playerName == null
                    ? es.learnToday
                    : es.hi(widget.playerName!),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Avatar(words, learner!.avatar, size: 48),
                  const SizedBox(width: 12),
                  Flexible(
                    child: _title(t.hi(learner!.name), es?.hi(learner!.name)),
                  ),
                ],
              ),
        actions: [
          SpanishButton(active: showSpanish, onTap: peekSpanish),
          IconButton(
            icon: const Icon(Icons.lock_outline),
            tooltip: 'Teacher',
            onPressed: () => openTeacher(context, session),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Wrap(
                spacing: 32,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  LevelBar(session.totalPoints, texts: t, width: 380),
                  for (final game in Activity.values.where((a) => a.hasBest))
                    if (session.bestPoints(game) > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.emoji_events_rounded,
                            color: Color(0xFFFFB020),
                            size: 36,
                          ),
                          const SizedBox(width: 6),
                          WithSpanish(
                            t.best(t.game(game), session.bestPoints(game)),
                            spanish: es?.best(
                              es.game(game),
                              session.bestPoints(game),
                            ),
                            style: wordStyle(size: 22),
                            scale: 0.75,
                            align: CrossAxisAlignment.start,
                          ),
                        ],
                      ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverGrid.extent(
              maxCrossAxisExtent: 300,
              childAspectRatio: 1.15,
              mainAxisSpacing: 24,
              crossAxisSpacing: 24,
              children: [
                BigTile(
                  key: const ValueKey('mix'),
                  color: categoryColor(mixCategory),
                  onTap: () => _openGroup(mixCategory),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.shuffle_rounded,
                          size: 64,
                          color: categoryColor(mixCategory),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _tileName(mixCategory),
                    ],
                  ),
                ),
                for (final category in words.categories)
                  BigTile(
                    color: categoryColor(category),
                    onTap: () => _openGroup(category),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: WordPicture(
                            words.inCategory(category).first,
                            size: 72,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _tileName(category),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// App bar title, with the Spanish under it while help is showing.
  Widget _title(String english, String? spanish) => WithSpanish(
    english,
    spanish: spanish,
    style: wordStyle(size: spanish == null ? 32 : 26),
  );

  Widget _tileName(String category) => WithSpanish(
    session.groupName(category),
    spanish: showSpanish ? session.groupName(category, helpLanguage) : null,
    style: wordStyle(size: 30, color: Colors.white),
    scale: 0.75,
    spanishColor: Colors.white,
  );
}
