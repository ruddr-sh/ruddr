import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/pause_test.dart'
    show pauseButton, pauseIn, teamPausedAt, withChats;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'compaction_test.dart' show openOnPhone;

void main() {
  group(
    'Given Search on the phone, at rest with its team, its agent at its terminal, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);

      testWidgets('when it is open, '
          'then its app bar has Pause right after its name, '
          "apart from its team's avatars at the bar's end.", (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          row: 'Search · Larch',
        );

        final name = tester.getRect(find.byType(ChatName));
        final pause = tester.getRect(pauseButton);
        final team = tester.getRect(find.byType(TeamButton));
        expect(pauseIn(tester).label, 'Pause Search');
        expect(pause.left, greaterThanOrEqualTo(name.right));
        expect(pause.right, lessThan(team.left));
        // Beside the name, far from the team.
        expect(pause.left - name.right, lessThan(team.left - pause.right));
      });

      testWidgets('when Pause is tapped, '
          'then the server is asked to pause Search.', (tester) async {
        final backend = FakeBackend(
          chats: PauseOneState.atRest,
          clock: drawingClock(now),
        );
        await openOnPhone(tester, backend, now: now, row: 'Search · Larch');

        await tester.tap(pauseButton);
        await tester.pump();

        expect(backend.pauses, [PauseOneState.search.id]);
      });

      testWidgets('when Pause is tapped and Search has paused, '
          'then Resume takes its place.', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          row: 'Search · Larch',
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);

        expect(
          (pauseIn(tester).label, pauseIn(tester).glyph),
          ('Resume Search', Glyphs.resume),
        );
      });
    },
  );

  testWidgets(
    'Given a paused chat on the phone named Review the empty state across desktop and phone, your message for it waiting in its thread, and the clock at 15:12, '
    'when Cancel under the message, on the second line of what it says, is tapped, '
    'then the server is asked to take the message back.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final chat = PauseOneState.search.copyWith(
        name: 'Review the empty state across desktop and phone',
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 15, 10),
      );
      final backend = FakeBackend(
        chats: withChats(PauseOneState.atRest, [chat]),
        threads: {
          chat.id: [
            YourMessage(
              id: 'held:1',
              at: DateTime(2026, 11, 6, 15, 11),
              text: 'Please continue.',
              queued: true,
              held: true,
            ),
          ],
        },
        clock: drawingClock(now),
      );
      await openOnPhone(
        tester,
        backend,
        now: now,
        row: 'Review the empty state across desktop and phone · Larch',
      );

      await tester.tap(find.text('Cancel'));
      await deliver(tester);

      expect(backend.cancelled, [(chat.id, 'held:1')]);
    },
  );

  testWidgets(
    'Given Search on the phone, it and its team paused at 15:10, and the clock at 15:12, '
    'when Resume is tapped, '
    'then the server is asked to resume Search.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final backend = FakeBackend(
        chats: teamPausedAt(DateTime(2026, 11, 6, 15, 10)),
        clock: drawingClock(now),
      );
      await openOnPhone(tester, backend, now: now, row: 'Search · Larch');

      await tester.tap(pauseButton);
      await tester.pump();

      expect(backend.resumes, [PauseOneState.search.id]);
    },
  );
}
