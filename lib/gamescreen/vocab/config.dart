// Languages (English, with Spanish help) and on-screen text: see l10n.dart.

/// How long the Spanish stays on screen after a tap on "Español".
const spanishHelpTime = Duration(seconds: 5);

/// Local passcode for the teacher screen. Not an account; just keeps children
/// out. TODO: let the teacher change it.
const teacherPasscode = '1234';

/// Questions or cards per round.
const roundLength = 8;

/// Shown small on the home screen so it's clear which build is running.
/// Set at build time: `flutter build web --dart-define=BUILD=<label>`.
const buildLabel = String.fromEnvironment('BUILD', defaultValue: 'dev');

/// Pseudo-category for "Mix everything": a round with words from every group.
const mixCategory = 'mix';

/// Find it: how long a missed question stays up (right picture marked),
/// long enough to reach for "Español"; and how much longer it stays once
/// "Español" is tapped.
const quizMissTime = Duration(milliseconds: 3000);
const quizHelpStay = Duration(milliseconds: 3500);

/// Bubble Pop: length of a round, and how long bubbles take to float up
/// (starts slow, gets faster with each right answer, never below the min).
const bubbleRoundTime = Duration(seconds: 60);
const bubbleRiseStart = Duration(milliseconds: 7000);
const bubbleRiseMin = Duration(milliseconds: 4000);
const bubbleRiseStep = Duration(milliseconds: 250);

/// Bubble Pop: how long bubbles and clock wait after a tap on "Español".
const bubbleHelpPause = Duration(milliseconds: 2500);

/// Bubble Pop: how long "it was this one" stays up after a miss, long
/// enough to reach for "Español"; and how much longer it stays (with the
/// clock stopped) once "Español" is tapped.
const bubbleMissTime = Duration(milliseconds: 3000);
const bubbleHelpStay = Duration(milliseconds: 3500);

/// Player id used when nobody says who is playing (no PIN from a host app,
/// no ?kid= in the link). Everyone on the device shares it.
const defaultPlayer = 'anon';

/// Memory: pairs per round (each pair = a picture card and its word card).
const memoryPairs = 6;

/// Flip & Match: how long a wrong pair stays open after a tap on "Español".
const memoryHelpHold = Duration(milliseconds: 2500);

/// Bridge Run: planks to cross to win, and wrong steps allowed before the
/// child falls in the river.
const bridgeLength = 10;
const bridgeLives = 3;

/// Bridge Run: how long a missed question stays up after a tap on
/// "Español" (or on a plank's speaker while the Spanish is showing).
const bridgeHelpStay = Duration(milliseconds: 3500);

/// Bridge Run: how long a missed question stays up before the next one,
/// long enough to look at the right word and reach for "Español".
const bridgeMissTime = Duration(milliseconds: 3500);
