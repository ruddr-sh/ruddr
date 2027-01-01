import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/app.dart' show drawingClock;
import '../support/captures.dart';
import '../support/draft_first.dart' show talkHead;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_two_cards_test.dart' show answeredByMira, talkOnTheirs;

// Captures of page 154's A (A786; thread-apart/p1 A), for the coordinator to hold
// to its states, light and dark: GitHub's thread with mira-k's answer over your
// talk with the agent (`a`); the same with the reply its agent drafted waiting
// (`draft`); GitHub's card alone, nothing said to its agent yet (`gh`); and your
// note alone, nothing on GitHub yet (`notes`); and your talk as its agent began
// it, open and folded (L770). The phone's is in
// test/phone/review_two_cards_captures_test.dart.

/// PR #212's review with tvaldez's thread on GitHub, mira-k's answer in it, and
/// [talk] there.
FakeBackend answeredThread(List<PageEntry> talk) {
  final backend = PullReview.backend(thread: talk);
  answeredByMira(
    backend,
    'It keeps the list from flickering: the file is written on each pick.',
  );
  return backend;
}

/// The reply its agent drafted in your talk there.
final _draft = PageEntry(
  kind: PageEntryKind.draft,
  at: DateTime(2026, 11, 23, 11, 4),
  id: 'n6',
  note: 'n4',
  words:
      'It returns so that a second pick of the same model keeps nothing, as '
      'the settings file is written on each keep.',
);

/// Your talk there as its agent began it, and your word after it (L770).
final agentFirst = [
  PageEntry(
    kind: PageEntryKind.agentNote,
    at: DateTime(2026, 11, 23, 11),
    id: 'n4',
    note: 'n4',
    words: 'It returns so that a second pick of the same model keeps nothing.',
    path: '${ReviewPage.picker}:42-43',
    byChat: ReviewPage.chat.id,
    github: 501,
  ),
  PageEntry(
    kind: PageEntryKind.write,
    at: DateTime(2026, 11, 23, 11, 2),
    id: 'n5',
    note: 'n4',
    words: 'Leave it, then.',
  ),
];

/// Shows [backend]'s review given the window on the picker, in [theme].
Future<void> _show(
  WidgetTester tester,
  FakeBackend backend,
  Brightness theme,
) async {
  setSystemBrightness(tester, theme);
  await startWithReview(
    tester,
    backend,
    clock: drawingClock(DateTime(2026, 11, 23, 15)),
  );
  await openReviewOnFile(tester, 'picker.dart');
  await letPageSettle(tester);
}

/// The review with nothing on GitHub, and your note on lines 42 to 43.
FakeBackend get _noteAlone => PullReview.backend(
  thread: [ReviewPage.note],
  github: PullReview.githubOf(threads: const []),
);

void main() {
  readsSemantics();

  testWidgets(
    "Given GitHub's thread with an answer over your talk with the agent, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, answeredThread(talkOnTheirs), Brightness.light);

      final size = await captureWindow(tester, 'a786/a.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk with the agent, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, answeredThread(talkOnTheirs), Brightness.dark);

      final size = await captureWindow(tester, 'a786/a.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with a reply its agent drafted waiting in it, over your talk, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(
        tester,
        answeredThread([...talkOnTheirs, _draft]),
        Brightness.light,
      );

      final size = await captureWindow(tester, 'a786/draft.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with a reply its agent drafted waiting in it, over your talk, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(
        tester,
        answeredThread([...talkOnTheirs, _draft]),
        Brightness.dark,
      );

      final size = await captureWindow(tester, 'a786/draft.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with nothing said to its agent, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, answeredThread(const []), Brightness.light);

      final size = await captureWindow(tester, 'a786/gh.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with nothing said to its agent, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, answeredThread(const []), Brightness.dark);

      final size = await captureWindow(tester, 'a786/gh.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your note on lines with nothing on GitHub, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _noteAlone, Brightness.light);

      final size = await captureWindow(tester, 'a786/notes.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your note on lines with nothing on GitHub, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _noteAlone, Brightness.dark);

      final size = await captureWindow(tester, 'a786/notes.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, given the window, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (L770).',
    (tester) async {
      await _show(tester, answeredThread(agentFirst), Brightness.light);

      final size = await captureWindow(tester, 'l770/open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, given the window, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (L770).',
    (tester) async {
      await _show(tester, answeredThread(agentFirst), Brightness.dark);

      final size = await captureWindow(tester, 'l770/open.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, given the window, in the light theme, "
    'when your talk is folded and the window is captured, '
    'then the capture is the size of a desktop drawing (L770).',
    (tester) async {
      await _show(tester, answeredThread(agentFirst), Brightness.light);
      await tester.tap(find.text(talkHead));
      await letPageSettle(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'l770/folded.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, given the window, in the dark theme, "
    'when your talk is folded and the window is captured, '
    'then the capture is the size of a desktop drawing (L770).',
    (tester) async {
      await _show(tester, answeredThread(agentFirst), Brightness.dark);
      await tester.tap(find.text(talkHead));
      await letPageSettle(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'l770/folded.dark');

      expect(size, desktopDrawing);
    },
  );
}
