import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'compaction_test.dart' show openAt;
import 'pause_test.dart' show withChats;
import 'team_test.dart' show stripAvatarOf, stripRowOf;

/// What the strip's row of the member named [name] says that reads [text].
Finder inStripRow(String name, String text) =>
    find.descendant(of: stripRowOf(name), matching: find.text(text));

/// Opens [chat] on [backend] at [now], and opens its team's strip.
Future<void> openStripAt(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime now,
  required ChatId chat,
}) async {
  await openAt(tester, backend, now: now, chat: chat);
  await tester.tap(find.byType(TeamButton));
  await settle(tester);
}

void main() {
  group(
    'Given Search open with its strip, its reviewer paused at 15:10, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);

      testWidgets('when the strip is open, '
          'then the reviewer reads paused.', (tester) async {
        await openStripAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        expect(inStripRow('reviewer', 'paused'), findsOneWidget);
      });

      testWidgets('when the strip is open, '
          "then the reviewer's step says Since 15:10.", (tester) async {
        await openStripAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        expect(inStripRow('reviewer', 'Since 15:10'), findsOneWidget);
      });

      testWidgets('when the strip is open, '
          "then the reviewer's avatar is faded and still.", (tester) async {
        await openStripAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        final avatar = stripAvatarOf(tester, 'reviewer');
        expect((avatar.dim, avatar.working), (true, false));
      });
    },
  );

  testWidgets(
    "Given Search's strip open, its reviewer paused at 23:50, and the clock at 23:59, "
    'when two minutes pass, '
    "then the reviewer's step says Since yesterday.",
    (tester) async {
      final now = DateTime(2026, 11, 6, 23, 59);
      await openStripAt(
        tester,
        FakeBackend(
          chats: withChats(PauseOneState.atRest, [
            PauseOneState.reviewer.copyWith(
              pausedAt: DateTime(2026, 11, 6, 23, 50),
            ),
          ]),
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      await tester.pump(const Duration(minutes: 2));

      expect(inStripRow('reviewer', 'Since yesterday'), findsOneWidget);
    },
  );

  group(
    "Given Search's strip open, its reviewer pausing at rest, and the clock at 15:12,",
    () {
      final now = DateTime(2026, 11, 6, 15, 12);
      final pausing = withChats(TeamState.atRest, [
        TeamState.reviewer.copyWith(pausing: true),
      ]);

      testWidgets('when the strip is open, '
          'then the reviewer reads pausing.', (tester) async {
        await openStripAt(
          tester,
          FakeBackend(chats: pausing, clock: drawingClock(now)),
          now: now,
          chat: TeamState.search.id,
        );

        expect(inStripRow('reviewer', 'pausing'), findsOneWidget);
      });

      testWidgets('when the strip is open, '
          "then the reviewer's step stays its own.", (tester) async {
        await openStripAt(
          tester,
          FakeBackend(chats: pausing, clock: drawingClock(now)),
          now: now,
          chat: TeamState.search.id,
        );

        expect(
          inStripRow('reviewer', 'Second opinion sent: B'),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given Search's strip open, its reviewer paused at 15:10 and resuming, and the clock at 15:12, "
    'when the strip is open, '
    'then the reviewer reads resuming, its step still saying since when.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openStripAt(
        tester,
        FakeBackend(
          chats: withChats(PauseOneState.atRest, [
            PauseOneState.reviewer.copyWith(resuming: true),
          ]),
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      expect(inStripRow('reviewer', 'resuming'), findsOneWidget);
      expect(inStripRow('reviewer', 'Since 15:10'), findsOneWidget);
    },
  );
}
