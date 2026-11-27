import 'package:ruddr_server/src/agents/limit_questions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/limit_screens.dart';

/// Which window ran out, as Claude's screen says it over its limit's
/// question (S219), for a limit that wrote no line of its own, as a
/// `/compact` of Ruddr's: its five hours or its week. Claude's screens are
/// built from Claude Code 2.1.332's own strings (support/limit_screens.dart).
void main() {
  final question = limitQuestionOf(AgentKind.claude)!;

  test(
    'Given Claude\'s question over "Error during compaction: You\'ve hit your 5-hour limit · resets 2pm", '
    'when its window is read, '
    'then it is its five hours.',
    () {
      final screen = claudeLimitScreen(
        [stopAndWait, waitHere],
        said:
            '  ⎿  Error during compaction: You\'ve hit your 5-hour limit · '
            'resets 2pm',
      );

      expect(question.windowOn(screen), UsageWindowKind.fiveHours);
    },
  );

  test(
    'Given Claude\'s question over "You\'ve hit your weekly limit · resets Nov 30, 11am", '
    'when its window is read, '
    'then it is its week.',
    () {
      final screen = claudeLimitScreen(
        [stopAndWait, waitHere],
        said: '  ⎿  You\'ve hit your weekly limit · resets Nov 30, 11am',
      );

      expect(question.windowOn(screen), UsageWindowKind.week);
    },
  );

  test(
    'Given Claude\'s question over "You\'ve hit your limit · resets 7:30pm", which names no window, '
    'when its window is read, '
    'then it is none.',
    () {
      final screen = claudeLimitScreen([stopAndWait, waitHere]);

      expect(question.windowOn(screen), isNull);
    },
  );

  test(
    'Given Claude\'s question over "You\'ve hit your limit · resets 1pm", which names no window, an earlier "You\'ve hit your weekly limit · resets Sunday" above it, '
    'when its window is read, '
    'then it is none: the weekly line is an earlier limit\'s.',
    () {
      final screen = claudeLimitScreen(
        [stopAndWait, waitHere],
        said:
            '● You\'ve hit your weekly limit · resets Sunday\n\n'
            '● You\'ve hit your limit · resets 1pm',
      );

      expect(question.windowOn(screen), isNull);
    },
  );

  test(
    'Given Claude\'s question with no option that waits, over "Error during compaction: You\'ve hit your 5-hour limit", as a limit with no reset asks it, '
    'when it is looked for, '
    'then it shows: it is the limit\'s question, though nothing in it waits.',
    () {
      final screen = claudeLimitScreen(
        [stopAndWait, upgradePlan],
        said: '  ⎿  Error during compaction: You\'ve hit your 5-hour limit',
      );

      expect(
        [question.asksOn(screen), question.waitOn(screen)],
        [true, isNull],
      );
    },
  );

  test(
    'Given Claude\'s screen once its wait was taken, its prompt back, '
    'when its question is looked for, '
    'then it doesn\'t show.',
    () {
      expect(question.asksOn(claudeHeldScreen()), isFalse);
    },
  );
}
