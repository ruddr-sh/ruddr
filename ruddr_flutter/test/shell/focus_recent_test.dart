import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';

// Focus's Working and new keeps the chats you wrote in within three hours,
// after those working or with news, the newest first, each as any row reads
// (A217; shell.md, Focus).

/// Design pages, its agent at work.
Chat designPagesWorking() =>
    ChatState.designPages.copyWith(machineAtWork: true);

/// [chat] at rest, everything in it seen at 14:30, last written in by you
/// at [wrote], and its agent's answer to you at [answered], when given.
Chat restingSeen(Chat chat, {required DateTime wrote, DateTime? answered}) =>
    chat.copyWith(
      state: AgentState.idle,
      machineAtWork: false,
      wroteAt: wrote,
      newsAt: answered ?? wrote,
      forYouAt: answered,
      seenAt: DateTime(2026, 11, 6, 14, 30),
    );

/// A backend with [chats] alone, in their projects.
FakeBackend backendOf(List<Chat> chats) =>
    FakeBackend(chats: chats, projects: Projects.all);

void main() {
  group(
    'Given Design pages working, and Triage resting and seen, which you last wrote in at 13:31, an hour before 14:31,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendOf([
          designPagesWorking(),
          restingSeen(ChatState.triage, wrote: DateTime(2026, 11, 6, 13, 31)),
        ]);
      });

      testWidgets('when the desktop lists Focus, '
          'then Working and new lists Design pages, then Triage.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await lookThrough(tester, 'Focus');

        expect(focusLines(tester), [
          'Working and new',
          'Design pages',
          'Triage',
        ]);
      });

      testWidgets('when the desktop lists Focus, '
          "then Triage's row reads its latest message, with no dot.", (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await lookThrough(tester, 'Focus');

        expect(
          (line: rowReads(tester, 'Triage').line, dot: dotOn(tester, 'Triage')),
          (line: 'Batch 3 of 4: 12 issues carded.', dot: null),
        );
      });

      testWidgets("when the phone's Home lists Focus, "
          'then Working and new lists Design pages, then Triage.', (
        tester,
      ) async {
        await showHome(tester, backend, at: ChatState.drawnAt);

        await lookThrough(tester, 'Focus');

        expect(focusLines(tester), [
          'Working and new',
          'Design pages',
          'Triage',
        ]);
      });
    },
  );

  testWidgets(
    'Given Triage and its member triager, both resting and seen, and triager last written in by you at 13:31, '
    'when the desktop lists Focus, '
    'then Working and new lists Triage, which stands for its member.',
    (tester) async {
      final triager = restingSeen(
        TeamState.triager,
        wrote: DateTime(2026, 11, 6, 13, 31),
      );
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backendOf([
          TeamState.teamOf(ChatState.triage, [triager]).copyWith(
            machineAtWork: false,
            seenAt: DateTime(2026, 11, 6, 14, 30),
          ),
          triager,
        ]),
      );

      await lookThrough(tester, 'Focus');

      expect(focusLines(tester), ['Working and new', 'Triage']);
    },
  );

  testWidgets(
    'Given Triage, which you last wrote in at 14:01, and Contagens, which you last wrote in at 13:31 and whose agent answered at 14:05, both resting and seen, '
    'when the desktop lists Focus, '
    'then Working and new lists Triage first, your message there the newer.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backendOf([
          restingSeen(ChatState.triage, wrote: DateTime(2026, 11, 6, 14, 1)),
          restingSeen(
            ChatState.contagens,
            wrote: DateTime(2026, 11, 6, 13, 31),
            answered: DateTime(2026, 11, 6, 14, 5),
          ),
        ]),
      );

      await lookThrough(tester, 'Focus');

      expect(focusLines(tester), [
        'Working and new',
        'Triage',
        'Contagens',
      ]);
    },
  );

  testWidgets(
    "Given Triage with news you haven't seen since 14:15, which you last wrote in at 14:10, "
    'and Contagens resting and seen, which you last wrote in at 14:20, '
    'when the desktop lists Focus, '
    'then Working and new lists Triage once, first, as news, then Contagens.',
    (tester) async {
      final news = DateTime(2026, 11, 6, 14, 15);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backendOf([
          ChatState.triage.copyWith(
            state: AgentState.idle,
            machineAtWork: false,
            wroteAt: DateTime(2026, 11, 6, 14, 10),
            newsAt: news,
            forYouAt: news,
            seenAt: DateTime(2026, 11, 6, 14, 10),
          ),
          restingSeen(
            ChatState.contagens,
            wrote: DateTime(2026, 11, 6, 14, 20),
          ),
        ]),
      );

      await lookThrough(tester, 'Focus');

      expect(focusLines(tester), [
        'Working and new',
        'Triage',
        'Contagens',
      ]);
    },
  );

  testWidgets(
    'Given Design pages working, and Triage resting and seen, which you last wrote in at 11:32, 2 h 59 min before 14:31, '
    'when the desktop lists Focus and a minute passes, '
    'then Working and new lists Design pages alone, Triage with it before.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backendOf([
          designPagesWorking(),
          restingSeen(ChatState.triage, wrote: DateTime(2026, 11, 6, 11, 32)),
        ]),
      );

      await lookThrough(tester, 'Focus');
      final before = focusLines(tester);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump(motionLimit);
      final after = focusLines(tester);

      expect(before, ['Working and new', 'Design pages', 'Triage']);
      expect(after, ['Working and new', 'Design pages']);
    },
  );
}
