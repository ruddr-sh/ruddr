import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/pause_all.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_composer.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/large_team.dart';
import '../support/motion.dart';
import '../support/open_chat.dart';
import '../support/selection.dart' show dragAcross;
import 'copy_test.dart' show pressCopy;
import 'live_line_test.dart' show onLine;
import 'team_lines_test.dart' show clipboardOf;

// A524: the thread, the live line and the composer of an open chat each read
// what they draw of it, and build as that changed; and what you read,
// selected or opened stays where it is as its agent's news comes.

const search = ChatId(1);

/// Search, at work on your third question, its first call run and its second
/// running, open on its thread.
Future<FakeBackend> openAtWork(WidgetTester tester) => openOn(
  tester,
  [chatAtWork(1, name: 'Search', step: const StepWords('Reads the brief'))],
  open: search,
  threads: {
    search: [
      ...exchange(1),
      ...exchange(2),
      ...exchange(3).take(1),
      callOf(1, 'dart format lib'),
      callOf(2, 'dart test', running: true),
    ],
  },
);

/// Search, at work on your fortieth question, open on its thread and
/// scrolled up it.
Future<FakeBackend> openScrolledUp(WidgetTester tester) async {
  final backend = await openOn(
    tester,
    [chatAtWork(1, name: 'Search', step: const StepWords('Reads the brief'))],
    open: search,
    threads: {
      search: [
        for (var n = 1; n < 40; n++) ...exchange(n),
        ...exchange(40).take(1),
        callOf(1, 'dart format lib'),
        callOf(2, 'dart test', running: true),
      ],
    },
  );
  await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -1200);
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
  return backend;
}

/// Where each of the open thread's messages stands in the window, by its
/// words.
Map<String, double> messagesAt(WidgetTester tester) => {
  for (final element in find.byType(BubbleView).evaluate())
    wordsIn(tester, find.byWidget(element.widget)).join(' '):
        (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
};

/// The words of the first of the agent's replies that stand whole in the
/// open thread's view.
Finder replyInSight(WidgetTester tester) {
  final view = tester.getRect(find.byType(ThreadView)).deflate(80);
  return find.byElementPredicate((element) {
    final widget = element.widget;
    if (widget is! RichText ||
        !widget.text.toPlainText().startsWith('Reply ')) {
      return false;
    }
    final box = element.renderObject! as RenderBox;
    final at = box.localToGlobal(Offset.zero) & box.size;
    return view.contains(at.topLeft) && view.contains(at.bottomRight);
  }).first;
}

void main() {
  testWidgets(
    'Given a chat open while its agent works, '
    'when its latest line comes, '
    'then nothing of its thread, its live line or its composer builds, lays out or paints but the face that moves.',
    (tester) async {
      final backend = await openAtWork(tester);

      final work = await workUnder(
        find.byType(ChatBody),
        apart: workingFaces,
        () => tellLine(tester, backend, search, 'Runs the tests'),
      );

      expect(work, (built: 0, made: 0, laidOut: 0, painted: 0));
    },
  );

  testWidgets(
    'Given a chat open while its agent works, '
    'when its agent takes another model, '
    'then nothing of its thread, its live line or its composer builds, lays out or paints but the face that moves.',
    (tester) async {
      final backend = await openAtWork(tester);

      final work = await workUnder(
        find.byType(ChatBody),
        apart: workingFaces,
        () => tellChat(
          tester,
          backend,
          search,
          (chat) => chat.copyWith(runsOn: const RunsOn('Opus 5.6', 'high')),
        ),
      );

      expect(work, (built: 0, made: 0, laidOut: 0, painted: 0));
    },
  );

  testWidgets('Given a chat open while its agent works, '
      'when its step changes, '
      'then its live line says it, and it alone builds.', (tester) async {
    final backend = await openAtWork(tester);

    final built = await partsBuilt(
      () => tellStep(tester, backend, search, 'Writes the filters'),
    );

    expect(
      (
        says: wordsIn(tester, find.byType(LiveLine)).first,
        built: built.join(', '),
      ),
      (says: 'Writes the filters…', built: 'the live line'),
    );
  });

  testWidgets('Given a chat open while its agent works, '
      'when its agent makes a call, '
      'then its live line names it, and it alone builds.', (tester) async {
    final backend = await openAtWork(tester);

    final built = await partsBuilt(
      () => tellCall(
        tester,
        backend,
        search,
        callOf(3, 'dart analyze', running: true),
      ),
    );

    expect(
      (
        says: wordsIn(tester, find.byType(LiveLine)).first,
        built: built.join(', '),
      ),
      (says: 'dart analyze', built: 'the live line'),
    );
  });

  testWidgets('Given a chat open while its agent works, '
      "when its call's result comes, "
      'then no message, nor its composer, builds.', (tester) async {
    final backend = await openAtWork(tester);

    final built = await partsBuilt(() {
      backend.write(search, [callOf(2, 'dart test')]);
      return deliver(tester);
    });

    expect(built.difference({'the live line', 'the run'}), isEmpty);
  });

  testWidgets('Given a chat open while its agent works, '
      'when its agent writes a message, '
      'then the message builds, and no other does, nor its composer.', (
    tester,
  ) async {
    final backend = await openAtWork(tester);

    final built = await partsBuilt(
      () => tellMessage(tester, backend, search, 'Half way: the field is in.'),
    );

    expect(built.difference({'the live line', 'the run'}), {'Half way'});
  });

  testWidgets('Given a chat open while its agent works, '
      'when its turn ends, '
      'then its live line goes, and no message builds.', (tester) async {
    final backend = await openAtWork(tester);

    final built = await partsBuilt(() async {
      await tellChat(
        tester,
        backend,
        search,
        (chat) => chat.copyWith(
          state: AgentState.idle,
          machineAtWork: false,
          step: null,
        ),
      );
      await letItCome(tester);
    });

    expect(
      (
        lines: find.byType(LiveLine).evaluate().length,
        messages: built.where((part) => !part.startsWith('the ')).join(', '),
      ),
      (lines: 0, messages: ''),
    );
  });

  testWidgets(
    'Given a chat open while its agent reads the brief, '
    'when its turn ends, '
    'then its live line folds away with its face at rest and no … after its words.',
    (tester) async {
      final backend = await openAtWork(tester);

      await tellChat(
        tester,
        backend,
        search,
        (chat) => chat.copyWith(
          state: AgentState.idle,
          machineAtWork: false,
          step: null,
        ),
      );
      await tester.pump(midMotion);

      expect(
        (
          saying: onLine('Reads the brief').evaluate().length,
          moving: tester
              .widget<Avatar>(
                find.descendant(
                  of: find.byType(LiveLine),
                  matching: find.byType(Avatar),
                ),
              )
              .working,
        ),
        (saying: 1, moving: false),
      );
    },
  );

  testWidgets(
    'Given a chat open while its agent reads the brief, on a server that stops an agent at its step, '
    'when you pause it, '
    'then its live line says the pause waits for its step to end (handbrake/p1 A).',
    (tester) async {
      final backend = await openAtWork(tester);
      backend.pauseAllTold = const PauseAllTold();

      await tellChat(
        tester,
        backend,
        search,
        (chat) => chat.copyWith(pausing: true),
      );

      expect(onLine('Ending its step, then pausing…'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a chat open while your pause waits for its agent to end its step, '
    'when you archive it, '
    'then its live line says the pause waits for its turn to end (SPEC §21, One agent, 1).',
    (tester) async {
      final backend = await openAtWork(tester);
      backend.pauseAllTold = const PauseAllTold();
      await tellChat(
        tester,
        backend,
        search,
        (chat) => chat.copyWith(pausing: true),
      );

      await tellChat(
        tester,
        backend,
        search,
        (chat) => chat.copyWith(archivedAt: after(1)),
      );

      expect(onLine('Ending its turn, then pausing…'), findsOneWidget);
    },
  );

  testWidgets('Given a chat open while its agent works, '
      'when its context grows, '
      "then its composer's donut alone builds.", (tester) async {
    final backend = await openOn(tester, [
      chatAtWork(
        1,
        name: 'Search',
        step: const StepWords('Reads the brief'),
      ).copyWith(context: const AgentContext(tokens: 90000, window: 200000)),
    ], open: search);

    final built = await partsBuilt(
      () => tellChat(
        tester,
        backend,
        search,
        (chat) => chat.copyWith(
          context: const AgentContext(tokens: 120000, window: 200000),
        ),
      ),
    );

    expect(built, {'the donut'});
  });

  testWidgets('Given a chat open while its agent works, '
      'when it takes another name, '
      'then its composer says it.', (tester) async {
    final backend = await openAtWork(tester);

    await tellChat(
      tester,
      backend,
      search,
      (chat) => chat.copyWith(name: 'Search filters'),
    );

    expect(
      wordsIn(tester, find.byType(ChatComposer)),
      contains('Message Search filters…'),
    );
  });

  testWidgets('Given a chat scrolled up its long thread while its agent works, '
      'when a line, a call and a message of its agent come, '
      'then each message in sight stays where it stood.', (tester) async {
    final backend = await openScrolledUp(tester);
    final before = messagesAt(tester);

    await tellLine(tester, backend, search, 'Runs the tests');
    await tellCall(
      tester,
      backend,
      search,
      callOf(3, 'dart analyze', running: true),
    );
    await tellMessage(tester, backend, search, 'Half way: the field is in.');
    await letItCome(tester);

    expect(messagesAt(tester), before);
  });

  testWidgets(
    'Given a chat scrolled up its long thread while its agent works, a reply in it selected, '
    'when a line, a call and a message of its agent come and you copy, '
    "then the clipboard holds that reply's words.",
    (tester) async {
      final backend = await openScrolledUp(tester);
      final copied = clipboardOf(tester);
      final reply = replyInSight(tester);
      final words = tester.widget<RichText>(reply).text.toPlainText();
      await dragAcross(tester, from: reply, to: reply);

      await tellLine(tester, backend, search, 'Runs the tests');
      await tellCall(
        tester,
        backend,
        search,
        callOf(3, 'dart analyze', running: true),
      );
      await tellMessage(tester, backend, search, 'Half way: the field is in.');
      await letItCome(tester);
      await pressCopy(tester);

      expect(copied.singleOrNull, '$words\n');
    },
  );

  testWidgets(
    'Given a chat at work whose run you opened, '
    'when a line and a call of its agent come, '
    'then its live line names the call, and the run stays open, its first call where it stood.',
    (tester) async {
      final backend = await openAtWork(tester);
      await tester.tap(find.byType(LiveLine));
      await letItCome(tester);
      double top() => tester.getTopLeft(find.text('dart format lib')).dy;
      final before = top();

      await tellLine(tester, backend, search, 'Runs the tests');
      await tellCall(
        tester,
        backend,
        search,
        callOf(3, 'dart analyze', running: true),
      );
      await letItCome(tester);

      expect(
        (says: wordsIn(tester, find.byType(LiveLine)).first, top: top()),
        (says: 'dart analyze', top: before),
      );
    },
  );

  testWidgets('Given a chat open while its agent works, '
      'when its agent asks an Allow? of git push, '
      'then its card says what it asks, and no message builds.', (
    tester,
  ) async {
    final backend = await openAtWork(tester);

    final built = await partsBuilt(() async {
      await tellChat(
        tester,
        backend,
        search,
        (chat) => chat.copyWith(
          approvals: [
            Approval(
              id: 'push',
              tool: 'Bash',
              summary: 'git push',
              requestedAt: after(1),
            ),
          ],
        ),
      );
      await letItCome(tester);
    });

    expect(
      (
        asks: wordsIn(
          tester,
          find.byType(AttentionPiece),
        ).any((words) => words.contains('git push')),
        messages: built.where((part) => !part.startsWith('the ')).join(', '),
      ),
      (asks: true, messages: ''),
    );
  });

  testWidgets('Given a chat whose agent waits on an Allow? of git push, '
      'when you allow it, '
      'then its line says Allowed, and no message builds.', (tester) async {
    await openOn(
      tester,
      [
        chatAtWork(
          1,
          name: 'Search',
          step: const StepWords('Reads the brief'),
        ).copyWith(
          approvals: [
            Approval(
              id: 'push',
              tool: 'Bash',
              summary: 'git push',
              requestedAt: largeTeamAt,
            ),
          ],
        ),
      ],
      open: search,
      threads: {
        search: [...exchange(1), callOf(1, 'dart test')],
      },
    );

    final built = await partsBuilt(() async {
      await tester.tap(
        find.descendant(
          of: find.byType(AttentionPiece),
          matching: find.text('Allow'),
        ),
      );
      await deliver(tester);
      await letItCome(tester);
    });

    expect(
      (
        says: wordsIn(tester, find.byType(ThreadView)).contains('Allowed'),
        messages: built.where((part) => !part.startsWith('the ')).join(', '),
      ),
      (says: true, messages: ''),
    );
  });

  testWidgets('Given a chat whose agent waits on an Allow? of git push, '
      'when a line and a message of its agent come, '
      'then its card says what it said, and none of it builds.', (
    tester,
  ) async {
    final backend = await openOn(
      tester,
      [
        chatAtWork(
          1,
          name: 'Search',
          step: const StepWords('Reads the brief'),
        ).copyWith(
          approvals: [
            Approval(
              id: 'push',
              tool: 'Bash',
              summary: 'git push',
              requestedAt: largeTeamAt,
            ),
          ],
        ),
      ],
      open: search,
      threads: {
        search: [...exchange(1), callOf(1, 'dart test')],
      },
    );
    final before = wordsIn(tester, find.byType(AttentionPiece)).join(' · ');

    final built = await partsBuilt(() async {
      await tellLine(tester, backend, search, 'Runs the tests');
      await tellMessage(tester, backend, search, 'Half way: the field is in.');
      await letItCome(tester);
    });

    expect(
      (
        says: wordsIn(tester, find.byType(AttentionPiece)).join(' · '),
        built: built.contains('the card'),
      ),
      (says: before, built: false),
    );
  });
}
