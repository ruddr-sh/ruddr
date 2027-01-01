import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'from_agents_test.dart' show faceOf, lineOf, tapLine;
import 'new_chat_test.dart' as fresh;
import 'queue_test.dart' as queue;

/// Your message that starts each thread here, before the line it ends in.
final asked = YourMessage(
  id: 'asked',
  at: DateTime(2026, 11, 6, 14, 10),
  text: 'Next: the empty state for Search.',
);

/// Opens [chat] among [chats], its thread [thread].
Future<void> openThread(
  WidgetTester tester,
  ChatId chat,
  List<ThreadItem> thread, {
  required List<Chat> chats,
}) async {
  await pumpApp(
    tester,
    backend: FakeBackend(chats: chats, threads: {chat: thread}),
  );
  await queue.showChat(tester, chat);
}

/// The words of the line that says [what], after it.
List<String?> wordsOf(WidgetTester tester, String what) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: lineOf(what), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

/// The ground under the thread's line with [words], which a line that copies
/// has on the desktop.
Finder groundOf(String words) => find
    .descendant(
      of: find.ancestor(
        of: queue.inThread(words),
        matching: find.byType(InfoLineGround),
      ),
      matching: find.byType(DecoratedBox),
    )
    .first;

/// How much the ground under the thread's line with [words] shows, from 0 to
/// the theme's whole hover, 1.
double groundUnder(WidgetTester tester, String words) {
  final ground = groundOf(words);
  final drawn = tester.widget<DecoratedBox>(ground).decoration as BoxDecoration;
  return drawn.color!.a / Palette.of(tester.element(ground)).hover.a;
}

/// The clipboard's text, as the app sets it.
List<String> clipboardOf(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

/// Search's start of its reviewer, with the task it piped in.
final startedReviewer = TeamCall(
  id: 'start-reviewer',
  at: DateTime(2026, 11, 6, 14, 13),
  kind: TeamCallKind.started,
  text: TeamState.reviewerTask,
  toName: 'reviewer',
  toChat: TeamState.reviewer.id,
);

/// Search's message to its reviewer, which says more than its first line.
final toReviewer = TeamCall(
  id: 'to-reviewer',
  at: DateTime(2026, 11, 6, 14, 13),
  kind: TeamCallKind.sent,
  text:
      'Compare A and B for one-handed use.\n'
      'Say which you would ship.',
  toName: 'reviewer',
  toChat: TeamState.reviewer.id,
);

/// Search's start of a designer, which the CLI refused for want of its role.
final refusedDesigner = TeamCall(
  id: 'start-designer',
  at: DateTime(2026, 11, 6, 14, 14),
  kind: TeamCallKind.started,
  text: 'Draw the empty state.',
  toName: 'designer',
  refusal: 'refused: no role designer',
);

/// Search's fresh start of its reviewer, which the CLI did, in its chat.
final freshReviewer = TeamCall(
  id: 'fresh-reviewer',
  at: DateTime(2026, 11, 6, 14, 13),
  kind: TeamCallKind.fresh,
  text: '',
  toName: 'reviewer',
  toChat: TeamState.reviewer.id,
);

/// Search's worktree for the empty state, and where the CLI made it.
final worktree = TeamCall(
  id: 'worktree',
  at: DateTime(2026, 11, 6, 14, 11),
  kind: TeamCallKind.worktree,
  text: 'search-empty-state',
  path: '/home/you/code/Larch-search-empty-state',
);

void main() {
  testWidgets(
    "Given Search's thread ending in its start of the reviewer, "
    'when the chat opens, '
    "then the line reads Started reviewer, Codex and its task's first line.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        startedReviewer,
      ], chats: TeamState.atRest);

      expect(wordsOf(tester, 'Started reviewer'), [
        'Started reviewer',
        'Codex · second opinion on both layouts',
      ]);
    },
  );

  testWidgets("Given Search's thread ending in its start of a second reviewer, "
      'which the team names reviewer-2 as its role was taken, '
      'when the chat opens, '
      'then the line reads Started reviewer-2, its name in the team.', (
    tester,
  ) async {
    final secondReviewer = TeamState.member(
      id: 24,
      name: 'reviewer-2',
      of: ChatState.search,
      kind: AgentKind.codex,
      seed: 'aakp',
    );
    await openThread(
      tester,
      TeamState.search.id,
      [
        asked,
        TeamCall(
          id: 'start-second-reviewer',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.started,
          text: 'A third opinion on both layouts.',
          toName: 'reviewer',
          toChat: secondReviewer.id,
        ),
      ],
      chats: [...TeamState.atRest, secondReviewer],
    );

    expect(queue.inThread('Started reviewer-2'), findsOneWidget);
  });

  testWidgets(
    "Given Search's thread ending in its fresh start of the reviewer, "
    'when the chat opens, '
    'then the line reads Started reviewer fresh, with nothing after it.',
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        freshReviewer,
      ], chats: TeamState.atRest);

      expect(wordsOf(tester, 'Started reviewer fresh'), [
        'Started reviewer fresh',
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending in its fresh start of the reviewer, "
    'when its line is tapped, '
    "then the reviewer's chat opens in place, with Back to Search.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        freshReviewer,
      ], chats: TeamState.atRest);

      await tester.tap(queue.inThread('Started reviewer fresh'));
      await settle(tester);

      expect(find.widgetWithText(Button, 'Search'), findsOneWidget);
      expect(fresh.inChatArea('reviewer'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's thread ending in a fresh start of a designer the CLI refused, "
    'when the chat opens, '
    "then the line reads Not started fresh: designer and the CLI's reason.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        TeamCall(
          id: 'fresh-designer',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.fresh,
          text: '',
          toName: 'designer',
          refusal: 'refused: no designer in your team',
        ),
      ], chats: TeamState.atRest);

      expect(wordsOf(tester, 'Not started fresh: designer'), [
        'Not started fresh: designer',
        'no designer in your team',
      ]);
    },
  );

  testWidgets("Given Search's thread ending in its start of the reviewer, "
      'when its line is tapped, '
      "then the reviewer's chat opens in place, with Back to Search.", (
    tester,
  ) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      startedReviewer,
    ], chats: TeamState.atRest);

    await tester.tap(queue.inThread('Started reviewer'));
    await settle(tester);

    expect(find.widgetWithText(Button, 'Search'), findsOneWidget);
    expect(fresh.inChatArea('reviewer'), findsOneWidget);
  });

  testWidgets("Given Search's thread ending in its message to the reviewer, "
      'when the chat opens, '
      "then the line reads To reviewer and quotes the message's first line.", (
    tester,
  ) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      toReviewer,
    ], chats: TeamState.atRest);

    expect(wordsOf(tester, 'To reviewer'), [
      'To reviewer',
      'Compare A and B for one-handed use.',
    ]);
  });

  testWidgets("Given Search's thread ending in its message to the reviewer, "
      'when the chat opens, '
      "then the line leads with the reviewer's face, with the way out on it.", (
    tester,
  ) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      toReviewer,
    ], chats: TeamState.atRest);

    expect(faceOf(tester, 'To reviewer').seed, TeamState.reviewer.avatarSeed);
    expect(
      find.descendant(
        of: lineOf('To reviewer'),
        matching: findGlyph(Glyphs.messageOut),
      ),
      findsOneWidget,
    );
  });

  testWidgets("Given Search's thread ending in its message to the reviewer, "
      'when its line is tapped, '
      'then the whole message opens under it.', (tester) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      toReviewer,
    ], chats: TeamState.atRest);

    await tapLine(tester, 'To reviewer');

    expect(
      queue.inThread(
        'Compare A and B for one-handed use.\n'
        'Say which you would ship.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    "Given Search's thread ending in a start of a designer the CLI refused, "
    'when the chat opens, '
    "then the line reads Not started: designer and the CLI's reason.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        refusedDesigner,
      ], chats: TeamState.atRest);

      expect(wordsOf(tester, 'Not started: designer'), [
        'Not started: designer',
        'no role designer',
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending in a start of a designer the CLI refused, "
    'when its line is tapped, '
    'then the task it carried opens under it.',
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        refusedDesigner,
      ], chats: TeamState.atRest);

      await tapLine(tester, 'Not started: designer');

      expect(queue.inThread('Draw the empty state.'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's thread ending in a message the CLI didn't send to the reviewer, "
    'when the chat opens, '
    "then the line reads Not sent: reviewer and the CLI's reason.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        TeamCall(
          id: 'unsent',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.sent,
          text: 'Compare A and B for one-handed use.',
          toName: 'reviewer',
          toChat: TeamState.reviewer.id,
          refusal: 'not sent: reviewer is blocked',
        ),
      ], chats: TeamState.atRest);

      expect(wordsOf(tester, 'Not sent: reviewer'), [
        'Not sent: reviewer',
        'reviewer is blocked',
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending in its message to Design pages' session, which the server names kestrel-k3, "
    'when the chat opens, '
    'then the line reads To Design pages, as the rail names that chat.',
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        TeamCall(
          id: 'to-design-pages',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.sent,
          text: 'Is the Projects view drawn yet?',
          toName: 'kestrel-k3',
          toChat: ChatState.designPages.id,
        ),
      ], chats: TeamState.atRest);

      expect(wordsOf(tester, 'To Design pages'), [
        'To Design pages',
        'Is the Projects view drawn yet?',
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending in its message to a session no chat of the app's runs, which the server names kestrel-k3, "
    'when the chat opens, '
    'then the line reads To kestrel-k3 and draws its face from that name.',
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        TeamCall(
          id: 'to-session',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.sent,
          text: 'Is the Projects view drawn yet?',
          toName: 'kestrel-k3',
        ),
      ], chats: TeamState.atRest);

      expect(queue.inThread('To kestrel-k3'), findsOneWidget);
      expect(faceOf(tester, 'To kestrel-k3').seed, 'kestrel-k3');
    },
  );

  testWidgets(
    "Given the reviewer's thread ending in its message to Search's coordinator, "
    'when its chat opens, '
    "then the line reads To Search, its coordinator by its chat's name (L539).",
    (tester) async {
      await openThread(tester, TeamState.reviewer.id, [
        asked,
        TeamCall(
          id: 'to-coordinator',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.sent,
          text: 'B: recent searches sit under the thumb.',
          toName: 'coordinator',
          toChat: TeamState.search.id,
        ),
      ], chats: TeamState.atRest);

      expect(queue.inThread('To Search'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's thread ending in its message to the reviewer's session, which the server names kestrel-k3, "
    'when the chat opens, '
    'then the line reads To reviewer, its name in the team.',
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        TeamCall(
          id: 'to-reviewer-session',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.sent,
          text: 'Compare A and B for one-handed use.',
          toName: 'kestrel-k3',
          toChat: TeamState.reviewer.id,
        ),
      ], chats: TeamState.atRest);

      expect(queue.inThread('To reviewer'), findsOneWidget);
    },
  );

  testWidgets(
    "Given the reviewer's thread ending in its message to its coordinator's session, which the server names kestrel-k3, "
    'when its chat opens, '
    "then the line reads To Search, its coordinator by its chat's name (L539).",
    (tester) async {
      await openThread(tester, TeamState.reviewer.id, [
        asked,
        TeamCall(
          id: 'to-coordinator-session',
          at: DateTime(2026, 11, 6, 14, 14),
          kind: TeamCallKind.sent,
          text: 'B: recent searches sit under the thumb.',
          toName: 'kestrel-k3',
          toChat: TeamState.search.id,
        ),
      ], chats: TeamState.atRest);

      expect(queue.inThread('To Search'), findsOneWidget);
    },
  );

  testWidgets("Given Search's thread ending in its worktree, "
      'when the chat opens, '
      'then the line reads Made worktree and its branch.', (tester) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      worktree,
    ], chats: TeamState.atRest);

    expect(wordsOf(tester, 'Made worktree'), [
      'Made worktree',
      'search-empty-state',
    ]);
  });

  testWidgets("Given Search's thread ending in its worktree, "
      'when its line is tapped, '
      "then the worktree's path is copied, and nothing opens.", (tester) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      worktree,
    ], chats: TeamState.atRest);
    final copied = clipboardOf(tester);

    await tester.tap(queue.inThread('Made worktree'));
    await settle(tester);

    expect(copied, ['/home/you/code/Larch-search-empty-state']);
    expect(queue.inThread('search-empty-state'), findsOneWidget);
  });

  testWidgets("Given Search's thread ending in its worktree on the desktop, "
      'when the pointer rests on its line, '
      'then its tip says Copy the path.', (tester) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      worktree,
    ], chats: TeamState.atRest);

    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: Offset.zero);
    await pointer.moveTo(tester.getCenter(queue.inThread('Made worktree')));
    await settle(tester);

    expect(find.text('Copy the path'), findsOneWidget);
  });

  testWidgets("Given Search's thread ending in its worktree on the desktop, "
      'when the pointer rests on its line, '
      "then its ground is in full within motion.md's limit.", (tester) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      worktree,
    ], chats: TeamState.atRest);

    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: Offset.zero);
    await pointer.moveTo(tester.getCenter(queue.inThread('Made worktree')));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(groundUnder(tester, 'Made worktree'), 1);
  });

  testWidgets("Given Search's thread ending in its worktree on the phone, "
      'when the chat opens, '
      'then its line has no tip.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.atRest,
        threads: {
          TeamState.search.id: [asked, worktree],
        },
      ),
    );
    await tester.tap(find.text('Search · Larch'));
    await settle(tester);

    expect(queue.inThread('Made worktree'), findsOneWidget);
    expect(
      find.ancestor(
        of: queue.inThread('Made worktree'),
        matching: find.byType(Tip),
      ),
      findsNothing,
    );
  });

  testWidgets(
    "Given the reviewer's thread ending in a message from Search's coordinator, "
    'when its chat opens, '
    "then the line reads From Search, its coordinator by its chat's name (L539).",
    (tester) async {
      await openThread(tester, TeamState.reviewer.id, [
        asked,
        FromAgent(
          id: 'from-coordinator',
          at: DateTime(2026, 11, 6, 14, 13),
          text: 'Compare A and B for one-handed use.',
          terminal: 't8',
          chat: TeamState.search.id,
        ),
      ], chats: TeamState.atRest);

      expect(queue.inThread('From Search'), findsOneWidget);
    },
  );

  testWidgets("Given Search's thread ending in a report from its reviewer, "
      'when the chat opens, '
      'then the line reads From reviewer, its name in the team.', (
    tester,
  ) async {
    await openThread(tester, TeamState.search.id, [
      asked,
      FromAgent(
        id: 'from-reviewer',
        at: DateTime(2026, 11, 6, 14, 13),
        text: 'B: recent searches sit under the thumb.',
        terminal: 't12',
        chat: TeamState.reviewer.id,
      ),
    ], chats: TeamState.atRest);

    expect(queue.inThread('From reviewer'), findsOneWidget);
  });
}
