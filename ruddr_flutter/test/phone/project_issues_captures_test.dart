import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show PostReplyButton;

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue, tapInRowMenu;
import '../support/repository_door.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A project's issues on the phone, captured (A473; design page 120), light
// and dark: harbor's views in Projects, its Community and its
// Collaborators, a row's long press, Start's sheet, #6150 at its top and at
// its end, words held in quayside's comment, a thread on them, the box
// open, Post's sheet and Release notes' draft.

/// Release notes' draft of your reply to #6150, waiting.
final _draft = IssueReply(
  words: 'Thanks! A shorter berth path is on its way in the next release.',
  at: HarborIssues.drawnAt,
  byChat: HarborAsk.releaseNotes.id,
);

/// The words noted in quayside's comment.
const _words = 'socket path is too long';

/// harbor's issues, #6150 worked on by Release notes, its agent there to
/// take a note, with ten comments more.
FakeBackend _worked() {
  final backend = HarborIssues.backend();
  backend.chats = [
    for (final chat in backend.chats)
      chat.id == HarborAsk.releaseNotes.id
          ? chat.copyWith(agentId: 't74')
          : chat,
  ];
  return backend..tellIssue(
    MadeUp.harbor.id,
    longLocalDatabase(10).answeredBy(HarborAsk.releaseNotes.id),
  );
}

/// harbor's Issues, read from the source of your fork, its door's sheet open.
Future<void> _door(WidgetTester tester) async {
  await startOnIssuesPhone(
    tester,
    HarborIssues.backend(
      harbor: harborForked(
        source: 'harbor-dev/harbor',
        fork: 'harbor-owner/harbor',
        ghDefault: 'harbor-owner/harbor',
        reads: 'harbor-dev/harbor',
      ),
      others: {'harbor-owner/harbor': HarborForkIssues.all},
    ),
    size: phoneScreen,
  );
  await openRepositories(tester);
  await waitOutMotion(tester);
}

Future<void> _projects(WidgetTester tester) => startOnIssuesPhone(
  tester,
  HarborIssues.backend(),
  page: null,
  size: phoneScreen,
);

Future<void> _tab(WidgetTester tester, IssueTab tab) async {
  await startOnIssuesPhone(tester, HarborIssues.backend(), size: phoneScreen);
  await showIssueTab(tester, tab);
}

Future<void> _held(WidgetTester tester) async {
  await _tab(tester, IssueTab.community);
  await tester.longPress(issueRow(HarborIssues.grpc.number));
  await waitOutMotion(tester);
}

Future<void> _start(WidgetTester tester) async {
  await _held(tester);
  await tapInRowMenu(tester, StartIssueSheet.head);
}

Future<void> _opened(WidgetTester tester, {FakeBackend? on}) =>
    openLocalDatabaseOnPhone(tester, on ?? _worked(), size: phoneScreen);

Future<void> _atEnd(WidgetTester tester) async {
  await _opened(tester);
  await tester.fling(
    inIssue(find.byType(Scrollable)).first,
    const Offset(0, -2000),
    4000,
  );
  await waitOutMotion(tester);
}

Future<void> _wordsHeld(WidgetTester tester) async {
  await _opened(tester);
  await holdWords(tester, _words);
}

Future<void> _thread(WidgetTester tester) async {
  final backend = _worked();
  await _opened(tester, on: backend);
  await noteOnPhone(tester, _words);
  await sendInSheet(tester, 'Which berth hits it?');
  backend.replyInPageNote(
    FakeBackend.issuePageOf(number),
    'n1',
    'The one under a long user name: its socket path runs past what Windows takes.',
  );
  // The answer opens, and the sheet grows after it.
  await settle(tester);
}

Future<void> _box(WidgetTester tester) async {
  await _opened(tester, on: backendOn());
  await openBox(tester);
  await tester.enterText(
    find.descendant(of: boxSheet, matching: find.byType(EditableText)),
    "Thanks! I'll look at the socket path this week.",
  );
  await waitOutMotion(tester);
}

Future<void> _post(WidgetTester tester) async {
  await _box(tester);
  await tapInBox(tester, PostReplyButton.label);
  await waitOutMotion(tester);
}

Future<void> _drafted(WidgetTester tester) async {
  await _opened(
    tester,
    on: HarborIssues.backend()
      ..tellIssue(
        MadeUp.harbor.id,
        HarborIssues.localDatabaseGlance
            .answeredBy(HarborAsk.releaseNotes.id)
            .replied(_draft),
      ),
  );
}

void main() {
  readsSemantics();

  testWidgets("Given harbor on GitHub on the phone, in the light theme, "
      "when its views show in Projects and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await _projects(tester);

    final size = await captureWindow(tester, 'phone-issues-projects.light');

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor on GitHub on the phone, in the dark theme, "
      "when its views show in Projects and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await _projects(tester);

    final size = await captureWindow(tester, 'phone-issues-projects.dark');

    expect(size, phoneScreen);
  });

  testWidgets(
    "Given harbor's Issues on a phone newer than its PC's Ruddr, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnIssuesPhone(
        tester,
        HarborIssues.backend()..lacks.add('issues.watchOpen'),
        size: phoneScreen,
      );

      final size = await captureWindow(tester, 'phone-issues-older.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's Issues on a phone newer than its PC's Ruddr, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnIssuesPhone(
        tester,
        HarborIssues.backend()..lacks.add('issues.watchOpen'),
        size: phoneScreen,
      );

      final size = await captureWindow(tester, 'phone-issues-older.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets("Given harbor's issues on the phone, in the light theme, "
      "when its Community shows and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await _tab(tester, IssueTab.community);

    final size = await captureWindow(tester, 'phone-issues-community.light');

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor's issues on the phone, in the dark theme, "
      "when its Community shows and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await _tab(tester, IssueTab.community);

    final size = await captureWindow(tester, 'phone-issues-community.dark');

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor's issues on the phone, in the light theme, "
      "when its Collaborators shows and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await _tab(tester, IssueTab.collaborators);

    final size = await captureWindow(
      tester,
      'phone-issues-collaborators.light',
    );

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor's issues on the phone, in the dark theme, "
      "when its Collaborators shows and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await _tab(tester, IssueTab.collaborators);

    final size = await captureWindow(tester, 'phone-issues-collaborators.dark');

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor's issues on the phone, in the light theme, "
      "when you press #6158's row long and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await _held(tester);

    final size = await captureWindow(tester, 'phone-issues-press.light');

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor's issues on the phone, in the dark theme, "
      "when you press #6158's row long and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await _held(tester);

    final size = await captureWindow(tester, 'phone-issues-press.dark');

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor's issues on the phone, in the light theme, "
      "when you tap Start in #6158's menu and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await _start(tester);

    final size = await captureWindow(tester, 'phone-issues-start.light');

    expect(size, phoneScreen);
  });

  testWidgets("Given harbor's issues on the phone, in the dark theme, "
      "when you tap Start in #6158's menu and the screen is captured, "
      "then the capture is the size of the phone's screen (A473).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await _start(tester);

    final size = await captureWindow(tester, 'phone-issues-start.dark');

    expect(size, phoneScreen);
  });

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the light theme, "
    "when it opens and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _opened(tester);

      final size = await captureWindow(tester, 'phone-issues-open.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the dark theme, "
    "when it opens and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _opened(tester);

      final size = await captureWindow(tester, 'phone-issues-open.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the light theme, "
    "when you scroll to its end and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _atEnd(tester);

      final size = await captureWindow(tester, 'phone-issues-end.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the dark theme, "
    "when you scroll to its end and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _atEnd(tester);

      final size = await captureWindow(tester, 'phone-issues-end.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the light theme, "
    "when you hold words in quayside's comment and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _wordsHeld(tester);

      final size = await captureWindow(tester, 'phone-issues-held.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the dark theme, "
    "when you hold words in quayside's comment and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _wordsHeld(tester);

      final size = await captureWindow(tester, 'phone-issues-held.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the light theme, "
    "when Release notes answers your note on quayside's words and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _thread(tester);

      final size = await captureWindow(tester, 'phone-issues-thread.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes on it, in the dark theme, "
    "when Release notes answers your note on quayside's words and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _thread(tester);

      final size = await captureWindow(tester, 'phone-issues-thread.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, no chat on it, in the light theme, "
    "when you write in its box and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _box(tester);

      final size = await captureWindow(tester, 'phone-issues-box.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, no chat on it, in the dark theme, "
    "when you write in its box and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _box(tester);

      final size = await captureWindow(tester, 'phone-issues-box.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, no chat on it, in the light theme, "
    "when you tap Post reply on your words and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _post(tester);

      final size = await captureWindow(tester, 'phone-issues-post.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, no chat on it, in the dark theme, "
    "when you tap Post reply on your words and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _post(tester);

      final size = await captureWindow(tester, 'phone-issues-post.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes' draft on it, in the light theme, "
    "when it opens and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _drafted(tester);

      final size = await captureWindow(tester, 'phone-issues-draft.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes' draft on it, in the dark theme, "
    "when it opens and the screen is captured, "
    "then the capture is the size of the phone's screen (A473).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _drafted(tester);

      final size = await captureWindow(tester, 'phone-issues-draft.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's Issues on the phone, reading the source of your fork, in the light theme, "
    'when the door in its app bar is tapped and the screen is captured, '
    "then the capture is the size of the phone's screen (A493).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _door(tester);

      final size = await captureWindow(tester, 'phone-issues-door-sheet.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given harbor's Issues on the phone, reading the source of your fork, in the dark theme, "
    'when the door in its app bar is tapped and the screen is captured, '
    "then the capture is the size of the phone's screen (A493).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _door(tester);

      final size = await captureWindow(tester, 'phone-issues-door-sheet.dark');

      expect(size, phoneScreen);
    },
  );
}
