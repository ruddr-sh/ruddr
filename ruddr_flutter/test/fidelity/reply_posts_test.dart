import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart' show IssueReply;

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart' show settle;
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/reply_posts.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Post reply posts at once (A804), for the coordinator to hold to the pages an
// issue is drawn on (106 and 120): your reply on its card, written in the box,
// on its way to GitHub, refused by it, and the box while one waits; harbor's
// #6150, on the desktop and on the phone.

const _words = "Thanks! I'll look at the socket path this week.";
const _more = 'It only fails where the user name is long.';
const _refused =
    "GitHub didn't take it: the issue is locked. Your reply stays a draft.";

/// #6150 with Release notes' draft of your reply waiting.
FakeBackend _drafted() => HarborIssues.backend()
  ..tellIssue(
    MadeUp.harbor.id,
    HarborIssues.localDatabaseGlance.replied(
      IssueReply(
        words: 'A shorter berth path is on its way.',
        at: HarborIssues.drawnAt,
        byChat: HarborAsk.releaseNotes.id,
      ),
    ),
  );

/// #6150 opened on the desktop on [backend], or on the phone, in [theme].
Future<void> _shows(
  WidgetTester tester,
  FakeBackend backend,
  Brightness theme, {
  required bool phone,
}) async {
  setSystemBrightness(tester, theme);
  await (phone
      ? openLocalDatabaseOnPhone(tester, backend)
      : openLocalDatabase(tester, backend));
}

/// Your [words] written in its box there, the phone's in its sheet.
Future<void> _writes(
  WidgetTester tester,
  String words, {
  required bool phone,
}) async {
  if (!phone) return writeInBox(tester, words);
  await openBox(tester);
  await tester.enterText(
    find.descendant(of: boxSheet, matching: find.byType(EditableText)),
    words,
  );
  await waitOutMotion(tester);
}

/// Post reply clicked, or tapped, in the box.
Future<void> _posts(WidgetTester tester) async {
  await tester.tap(postInBox);
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given harbor's #6150 opened on the desktop, Release notes' draft of your reply waiting on its card, in the light theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, _drafted(), Brightness.light, phone: false);

      final size = await captureWindow(tester, 'reply-posts-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, Release notes' draft of your reply waiting on its card, in the dark theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, _drafted(), Brightness.dark, phone: false);

      final size = await captureWindow(tester, 'reply-posts-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, no reply on it, in the light theme, "
    'when your reply is written in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, backendOn(), Brightness.light, phone: false);

      await _writes(tester, _words, phone: false);

      final size = await captureWindow(tester, 'reply-posts-box.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, no reply on it, in the dark theme, "
    'when your reply is written in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, backendOn(), Brightness.dark, phone: false);

      await _writes(tester, _words, phone: false);

      final size = await captureWindow(tester, 'reply-posts-box.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, your reply written in its box, GitHub slow to answer, in the light theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = backendOn();
      holdPost(backend);
      await _shows(tester, backend, Brightness.light, phone: false);
      await _writes(tester, _words, phone: false);

      await _posts(tester);

      final size = await captureWindow(tester, 'reply-posts-going.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, your reply written in its box, GitHub slow to answer, in the dark theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = backendOn();
      holdPost(backend);
      await _shows(tester, backend, Brightness.dark, phone: false);
      await _writes(tester, _words, phone: false);

      await _posts(tester);

      final size = await captureWindow(tester, 'reply-posts-going.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, your reply written in its box, GitHub refusing it, in the light theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = backendOn()..issuePostRefusal = _refused;
      await _shows(tester, backend, Brightness.light, phone: false);
      await _writes(tester, _words, phone: false);

      await _posts(tester);

      final size = await captureWindow(tester, 'reply-posts-refused.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, your reply written in its box, GitHub refusing it, in the dark theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = backendOn()..issuePostRefusal = _refused;
      await _shows(tester, backend, Brightness.dark, phone: false);
      await _writes(tester, _words, phone: false);

      await _posts(tester);

      final size = await captureWindow(tester, 'reply-posts-refused.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, your reply waiting on its card, in the light theme, "
    'when more is written in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(
        tester,
        backendReplied(_words),
        Brightness.light,
        phone: false,
      );

      await _writes(tester, _more, phone: false);

      final size = await captureWindow(tester, 'reply-posts-adds.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the desktop, your reply waiting on its card, in the dark theme, "
    'when more is written in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(
        tester,
        backendReplied(_words),
        Brightness.dark,
        phone: false,
      );

      await _writes(tester, _more, phone: false);

      final size = await captureWindow(tester, 'reply-posts-adds.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes' draft of your reply waiting on its card, in the light theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _shows(tester, _drafted(), Brightness.light, phone: true);

      final size = await captureWindow(tester, 'phone-reply-posts-card.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes' draft of your reply waiting on its card, in the dark theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _shows(tester, _drafted(), Brightness.dark, phone: true);

      final size = await captureWindow(tester, 'phone-reply-posts-card.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, no reply on it, in the light theme, "
    'when your reply is written in its box and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _shows(tester, backendOn(), Brightness.light, phone: true);

      await _writes(tester, _words, phone: true);

      final size = await captureWindow(tester, 'phone-reply-posts-box.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, no reply on it, in the dark theme, "
    'when your reply is written in its box and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _shows(tester, backendOn(), Brightness.dark, phone: true);

      await _writes(tester, _words, phone: true);

      final size = await captureWindow(tester, 'phone-reply-posts-box.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, your reply written in its box, GitHub slow to answer, in the light theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      final backend = backendOn();
      holdPost(backend);
      await _shows(tester, backend, Brightness.light, phone: true);
      await _writes(tester, _words, phone: true);

      await _posts(tester);

      final size = await captureWindow(tester, 'phone-reply-posts-going.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, your reply written in its box, GitHub slow to answer, in the dark theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      final backend = backendOn();
      holdPost(backend);
      await _shows(tester, backend, Brightness.dark, phone: true);
      await _writes(tester, _words, phone: true);

      await _posts(tester);

      final size = await captureWindow(tester, 'phone-reply-posts-going.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, your reply written in its box, GitHub refusing it, in the light theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      final backend = backendOn()..issuePostRefusal = _refused;
      await _shows(tester, backend, Brightness.light, phone: true);
      await _writes(tester, _words, phone: true);

      await _posts(tester);

      final size = await captureWindow(
        tester,
        'phone-reply-posts-refused.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, your reply written in its box, GitHub refusing it, in the dark theme, "
    'when Post reply is pressed and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      final backend = backendOn()..issuePostRefusal = _refused;
      await _shows(tester, backend, Brightness.dark, phone: true);
      await _writes(tester, _words, phone: true);

      await _posts(tester);

      final size = await captureWindow(
        tester,
        'phone-reply-posts-refused.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, your reply waiting on its card, in the light theme, "
    'when more is written in its box and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _shows(
        tester,
        backendReplied(_words),
        Brightness.light,
        phone: true,
      );

      await _writes(tester, _more, phone: true);

      final size = await captureWindow(tester, 'phone-reply-posts-adds.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, your reply waiting on its card, in the dark theme, "
    'when more is written in its box and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _shows(
        tester,
        backendReplied(_words),
        Brightness.dark,
        phone: true,
      );

      await _writes(tester, _more, phone: true);

      final size = await captureWindow(tester, 'phone-reply-posts-adds.dark');

      expect(size, phoneDrawing);
    },
  );
}
