import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'live_line_test.dart' show clickLiveLine;
import 'queue_test.dart' as queue;

/// The first line of the reviewer's report, which its line quotes.
const reviewed = 'B: recent searches sit under the thumb.';

/// Opens Search with [thread], among [chats].
Future<void> openSearch(
  WidgetTester tester,
  List<ThreadItem> thread, {
  required List<Chat> chats,
}) async {
  await pumpApp(
    tester,
    backend: FakeBackend(chats: chats, threads: {ChatState.search.id: thread}),
  );
  await queue.showChat(tester, ChatState.search.id);
}

/// Taps the thread's line that says [what], and lets what it starts end.
Future<void> tapLine(WidgetTester tester, String what) async {
  await tester.tap(queue.inThread(what));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The parts of the thread's line that says [what].
Finder lineOf(String what) =>
    find.ancestor(of: queue.inThread(what), matching: find.byType(InfoLineRow));

/// The face the thread's line that says [what] leads with.
Avatar faceOf(WidgetTester tester, String what) => tester.widget<Avatar>(
  find.descendant(of: lineOf(what), matching: find.byType(Avatar)),
);

/// The fold that holds what [content] finds.
Finder foldOf(Finder content) =>
    find.ancestor(of: content, matching: find.byType(Fold)).first;

void main() {
  group('Given Search\'s thread with its members\' reports,', () {
    testWidgets('when the chat opens, '
        'then its run rests on the reviewer\'s report, From reviewer.', (
      tester,
    ) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );

      expect(queue.inThread('From reviewer'), findsOneWidget);
      expect(queue.inThread('From prototyper'), findsNothing);
    });

    testWidgets(
      'when the chat opens, '
      'then the reviewer\'s line quotes the first line of its report alone.',
      (tester) async {
        await openSearch(
          tester,
          ChatState.searchThreadWithReports,
          chats: ChatState.atRest,
        );

        expect(queue.inThread(reviewed), findsOneWidget);
        expect(queue.inThread(ChatState.reviewerReport.text), findsNothing);
      },
    );

    testWidgets(
      'when the chat opens, '
      'then the reviewer\'s line leads with the run\'s chevron, then its face with the arrow in.',
      (tester) async {
        await openSearch(
          tester,
          ChatState.searchThreadWithReports,
          chats: ChatState.atRest,
        );

        final arrow = find.descendant(
          of: lineOf('From reviewer'),
          matching: find.byWidgetPredicate(
            (widget) => widget is Glyph && widget.data == Glyphs.messageIn,
          ),
        );
        expect(
          tester.widget<InfoLineRow>(lineOf('From reviewer')).glyph,
          Glyphs.chevronRight,
        );
        expect(arrow, findsOneWidget);
      },
    );

    testWidgets(
      'when the chat opens, '
      'then the reviewer\'s face is drawn from its name in the colours of Search\'s project.',
      (tester) async {
        await openSearch(
          tester,
          ChatState.searchThreadWithReports,
          chats: ChatState.atRest,
        );

        final face = faceOf(tester, 'From reviewer');
        expect((face.seed, face.colors), ('reviewer', AvatarPalettes.larch));
      },
    );

    testWidgets('when you open its run, '
        'then the prototyper\'s line leads with its face and no icon.', (
      tester,
    ) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );

      await tapLine(tester, 'From reviewer');

      expect(tester.widget<InfoLineRow>(lineOf('From prototyper')).glyph, null);
      expect(
        find.descendant(
          of: lineOf('From prototyper'),
          matching: find.byType(Avatar),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when you click the reviewer\'s report, '
        'then its run opens and the report stays folded.', (tester) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );

      await tapLine(tester, 'From reviewer');

      expect(queue.inThread('From prototyper'), findsOneWidget);
      expect(queue.inThread(ChatState.reviewerReport.text), findsNothing);
    });
  });

  group('Given a report from Design pages\' agent, which the app started,', () {
    final report = FromAgent(
      id: 'design-report',
      at: DateTime(2026, 11, 6, 14, 20),
      text: 'Drawing the Projects view.',
      terminal: 't9',
      name: 'coordinator',
      chat: ChatState.designPages.id,
    );

    testWidgets('when Search opens, '
        'then the report\'s line names Design pages.', (tester) async {
      await openSearch(tester, [report], chats: ChatState.atRest);

      expect(queue.inThread('From Design pages'), findsOneWidget);
    });

    testWidgets(
      'when Search opens, '
      'then the report\'s line leads with Design pages\' avatar, in its project\'s colours.',
      (tester) async {
        await openSearch(tester, [report], chats: ChatState.atRest);

        final face = faceOf(tester, 'From Design pages');
        expect(
          (face.seed, face.colors),
          (ChatState.designPages.avatarSeed, AvatarPalettes.kestrel),
        );
      },
    );
  });

  testWidgets(
    'Given a report from an agent the app didn\'t start, which hc doesn\'t name, '
    'when Search opens, '
    'then the report\'s line names its terminal and draws its face from it.',
    (tester) async {
      final report = FromAgent(
        id: 'unnamed-report',
        at: DateTime(2026, 11, 6, 14, 13),
        text: reviewed,
        terminal: 't12',
      );

      await openSearch(tester, [report], chats: ChatState.atRest);

      expect(queue.inThread('From t12'), findsOneWidget);
      expect(faceOf(tester, 'From t12').seed, 't12');
    },
  );

  testWidgets('Given a report from a chat whose name is longer than the line, '
      'when Search opens on the phone, '
      'then the name is cut short within the line.', (tester) async {
    setPhoneDrawingSize(tester);
    final sender = Chat(
      id: const ChatId(9),
      name:
          'Search: the empty state, two layouts at both widths, '
          'in light and dark',
      project: 'Larch',
      folder: '~/code/Larch',
      seed: 'ac8y',
    );
    final report = FromAgent(
      id: 'long-report',
      at: DateTime(2026, 11, 6, 14, 13),
      text: reviewed,
      terminal: 't12',
      chat: sender.id,
    );
    await pumpFrame(
      tester,
      PhoneChat(chat: ChatState.search.id),
      backend: FakeBackend(
        chats: [...ChatState.atRest, sender],
        threads: {
          ChatState.search.id: [report],
        },
      ),
    );
    await tester.pump(motionLimit);
    await tester.pump();

    final overflow = tester.takeException();
    final name = queue.inThread('From ${sender.name}');
    expect(overflow, isNull);
    expect(
      tester.getRect(name).right,
      lessThanOrEqualTo(tester.getRect(lineOf('From ${sender.name}')).right),
    );
  });

  group('Given Search\'s run open on its members\' reports,', () {
    testWidgets('when you click the reviewer\'s report, '
        'then its whole message shows under its line.', (tester) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );
      await tapLine(tester, 'From reviewer');

      await tapLine(tester, 'From reviewer');

      final message = queue.inThread(ChatState.reviewerReport.text);
      expect(
        tester.getRect(message).top,
        greaterThan(tester.getRect(queue.inThread('From reviewer')).bottom),
      );
    });

    testWidgets('when you click the reviewer\'s report, '
        'then the run stays open.', (tester) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );
      await tapLine(tester, 'From reviewer');

      await tapLine(tester, 'From reviewer');

      expect(queue.inThread('From prototyper'), findsOneWidget);
    });

    testWidgets(
      'when you click the reviewer\'s report, '
      'then its message opens over the motion with its foot fixed, and the reply stays where it was.',
      (tester) async {
        await openSearch(
          tester,
          ChatState.searchThreadWithReports,
          chats: ChatState.atRest,
        );
        await tapLine(tester, 'From reviewer');
        final reply = queue.inThread(ChatState.searchReply);
        final replyBefore = tester.getRect(reply);

        await tester.tap(queue.inThread('From reviewer'));
        await tester.pump();
        await tester.pump(midMotion);
        final message = queue.inThread(ChatState.reviewerReport.text);
        final opening = tester.getSize(foldOf(message)).height;
        final openingFoot = tester.getRect(message).bottom;
        final replyDuring = tester.getRect(reply);
        final moved = await settle(tester);

        expect(
          opening,
          inExclusiveRange(0, tester.getSize(foldOf(message)).height),
        );
        expect(openingFoot, moreOrLessEquals(tester.getRect(message).bottom));
        expect(replyDuring, replyBefore);
        expect(moved, lessThanOrEqualTo(motionLimit));
      },
    );
  });

  testWidgets(
    'Given Search\'s agent at work, its members\' reports folded into the line of what it does now at the thread\'s end, '
    'when you open them from that line and click the reviewer\'s report, '
    'then its message opens under it.',
    (tester) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports.take(8).toList(),
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.search.id
                ? chat.copyWith(state: AgentState.working)
                : chat,
        ],
      );

      await clickLiveLine(tester);
      await tester.tap(queue.inThread('From reviewer'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        tester.getRect(queue.inThread(ChatState.reviewerReport.text)).top,
        greaterThan(tester.getRect(queue.inThread('From reviewer')).bottom),
      );
    },
  );

  testWidgets(
    'Given reduced motion and Search\'s run open on its members\' reports, '
    'when you click the reviewer\'s report, '
    'then one frame shows its whole message and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );
      await tapLine(tester, 'From reviewer');

      await tester.tap(queue.inThread('From reviewer'));
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(queue.inThread(ChatState.reviewerReport.text), findsOneWidget);
    },
  );

  testWidgets(
    'Given the reviewer\'s whole report open in Search\'s run, '
    'when you click the reviewer\'s line again, '
    'then its message folds back away with its foot fixed, and the reply stays where it was.',
    (tester) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );
      await tapLine(tester, 'From reviewer');
      await tapLine(tester, 'From reviewer');
      final reply = queue.inThread(ChatState.searchReply);
      final replyBefore = tester.getRect(reply);
      final message = queue.inThread(ChatState.reviewerReport.text);
      final full = tester.getSize(foldOf(message)).height;
      final foot = tester.getRect(message).bottom;

      await tester.tap(queue.inThread('From reviewer'));
      await tester.pump();
      await tester.pump(midMotion);
      final folding = tester.getSize(foldOf(message)).height;
      final foldingFoot = tester.getRect(message).bottom;
      final replyDuring = tester.getRect(reply);
      final moved = await settle(tester);

      expect(folding, inExclusiveRange(0, full));
      expect(foldingFoot, moreOrLessEquals(foot));
      expect(replyDuring, replyBefore);
      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(message, findsNothing);
      expect(tester.getRect(reply), replyBefore);
    },
  );

  testWidgets('Given an open report at the end of an open run, '
      'when the run closes from another line, '
      'then the message folds away over the motion with its foot fixed.', (
    tester,
  ) async {
    await openSearch(
      tester,
      ChatState.searchThreadWithReports,
      chats: ChatState.atRest,
    );
    await tapLine(tester, 'From reviewer');
    await tapLine(tester, 'From reviewer');
    final message = queue.inThread(ChatState.reviewerReport.text);
    final full = tester.getSize(foldOf(message)).height;
    final foot = tester.getRect(message).bottom;

    await tester.tap(queue.inThread('Ask the reviewer to compare A and B'));
    await tester.pump();
    await tester.pump(midMotion);
    final during = message.evaluate().isEmpty ? null : tester.getRect(message);
    final folding = message.evaluate().isEmpty
        ? 0.0
        : tester.getSize(foldOf(message)).height;
    await tester.pump(motionLimit);
    await tester.pump();

    expect(folding, inExclusiveRange(0, full));
    expect(during?.bottom, moreOrLessEquals(foot));
    expect(message, findsNothing);
  });

  testWidgets('Given an app-started sender whose report is already drawn, '
      'when its chat name changes, '
      'then the report names the renamed chat and keeps its face.', (
    tester,
  ) async {
    final report = FromAgent(
      id: 'report',
      at: DateTime(2026, 11, 6),
      text: 'The tests passed.',
      terminal: 't9',
      name: 'worker',
      chat: ChatState.designPages.id,
    );
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {
        ChatState.search.id: [report],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    final before = faceOf(tester, 'From Design pages').seed;

    backend.chats = [
      for (final chat in ChatState.atRest)
        chat.id == ChatState.designPages.id
            ? Chat(
                id: chat.id,
                name: 'Updated drawings',
                project: chat.project,
                folder: chat.folder,
                seed: chat.seed,
                latest: chat.latest,
                latestAt: chat.latestAt,
              )
            : chat,
    ];
    await deliver(tester);

    expect(queue.inThread('From Design pages'), findsNothing);
    expect(faceOf(tester, 'From Updated drawings').seed, before);
  });

  testWidgets(
    'Given a single report on a narrow phone with a long sender and long message, '
    'when the report opens and closes under reduced motion, '
    'then its whole text wraps inside the thread and folds away at once.',
    (tester) async {
      setWindowSize(tester, const Size(320, 720));
      setReducedMotion(tester);
      final report = FromAgent(
        id: 'report',
        at: DateTime(2026, 11, 6),
        text:
            'The tests passed on a small phone.\nEvery detail remains available even when the sender name uses all of the summary line.',
        terminal: 't9',
        name: 'A long named reviewer of the smallest supported layout',
      );
      await pumpFrame(
        tester,
        PhoneChat(chat: ChatState.search.id),
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [report],
          },
        ),
      );
      await tester.pump();

      await tester.tap(queue.inThread('From ${report.name}'));
      await tester.pump();
      final message = queue.inThread(report.text);
      final body = tester.getRect(message);
      final shown = message.evaluate().length;
      await tester.tap(queue.inThread('From ${report.name}'));
      await tester.pump();

      final error = tester.takeException();

      expect(shown, 1);
      expect(body.left, greaterThanOrEqualTo(0));
      expect(
        body.right,
        lessThanOrEqualTo(
          tester.view.physicalSize.width / tester.view.devicePixelRatio,
        ),
      );
      expect(message, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
      expect(error, isNull);
    },
  );
}
