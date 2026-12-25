import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show Refused, issuePagesProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueBar;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/keys.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_presses_test.dart' show letServer, press, toastSays;

// What you press on an issue's page shows from the frame you press it
// (A519), as on every page (page_presses_test.dart): its row is in a list of
// its own, and this window's alone until the server lists it there (S591).

/// The switch of the notes in the issue's bar, saying they go together, or
/// at once.
Finder get togetherInBar => find.descendant(
  of: find.byType(IssueBar),
  matching: findTip('Notes go together, until Send notes'),
);
Finder get atOnceInBar => find.descendant(
  of: find.byType(IssueBar),
  matching: findTip('Notes go at once'),
);

/// Which way the issue's bar says its notes go, and whether Send notes
/// stands in it.
({int together, int atOnce, int sendNotes}) barSays(WidgetTester tester) => (
  together: togetherInBar.evaluate().length,
  atOnce: atOnceInBar.evaluate().length,
  sendNotes: sendNotes.evaluate().length,
);

/// Opens harbor's #6150, Release notes working on it, its notes going
/// together and one of yours, Ask for a log., waiting, with [overrides], and
/// holds the server's answers to what you press from then on.
Future<Completer<void>> openWithNoteWaiting(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  setReducedMotion(tester);
  final page = await backend.openIssue(MadeUp.harbor.id, number);
  await backend.setPageNotes(page.id, PageNotes.together);
  await openLocalDatabase(tester, backend, overrides: overrides);
  await sendNoteInBox(tester, 'Ask for a log.');
  return holdPageActs(backend);
}

void main() {
  readsSemantics();

  group(
    "Given harbor's #6150 open, Release notes working on it, its notes going together and one waiting, the server holding what you press, with reduced motion,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendOn(chat: HarborAsk.releaseNotes.id));

      testWidgets('when Send notes is clicked, '
          'then in the frame after, it is gone.', (tester) async {
        await openWithNoteWaiting(tester, backend);

        await press(tester, sendNotes);

        expect(barSays(tester), (together: 1, atOnce: 0, sendNotes: 0));
      });

      testWidgets('when Send notes is clicked and the server refuses it, '
          "then it is back, and the toast says why, in the server's words.", (
        tester,
      ) async {
        final held = await openWithNoteWaiting(tester, backend);
        backend.pageActFailure = const Refused('Its chat is archived.');
        await press(tester, sendNotes);

        await letServer(tester, held);

        expect(tester.takeException(), isA<Refused>());
        expect(barSays(tester), (together: 1, atOnce: 0, sendNotes: 1));
        expect(toastSays(tester), ['Send notes', 'Its chat is archived.']);
      });

      testWidgets(
        'when the switch is clicked, '
        'then in the frame after, it says its notes go at once, and Send notes is gone.',
        (tester) async {
          await openWithNoteWaiting(tester, backend);

          await press(tester, togetherInBar);

          expect(barSays(tester), (together: 0, atOnce: 1, sendNotes: 0));
        },
      );

      testWidgets(
        'when the switch is clicked and the server refuses it, '
        "then it says its notes go together again, Send notes back, and the toast says why, in the server's words.",
        (tester) async {
          final held = await openWithNoteWaiting(tester, backend);
          backend.pageActFailure = const Refused('The issue is closed.');
          await press(tester, togetherInBar);

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(barSays(tester), (together: 1, atOnce: 0, sendNotes: 1));
          expect(toastSays(tester), ['Notes at once', 'The issue is closed.']);
        },
      );
    },
  );

  group(
    "Given harbor's #6150 open, Release notes working on it, its notes going together and one waiting, its page not in the server's list yet, the server holding what you press, with reduced motion,",
    () {
      final unlisted = [
        issuePagesProvider.overrideWith((_) => Stream.value(const [])),
      ];
      late FakeBackend backend;

      setUp(() => backend = backendOn(chat: HarborAsk.releaseNotes.id));

      testWidgets('when Send notes is clicked, '
          'then in the frame after, it is gone.', (tester) async {
        await openWithNoteWaiting(tester, backend, overrides: unlisted);

        await press(tester, sendNotes);

        expect(barSays(tester), (together: 1, atOnce: 0, sendNotes: 0));
      });

      testWidgets('when Send notes is clicked and the server refuses it, '
          "then it is back, and the toast says why, in the server's words.", (
        tester,
      ) async {
        final held = await openWithNoteWaiting(
          tester,
          backend,
          overrides: unlisted,
        );
        backend.pageActFailure = const Refused('Its chat is archived.');
        await press(tester, sendNotes);

        await letServer(tester, held);

        expect(tester.takeException(), isA<Refused>());
        expect(barSays(tester), (together: 1, atOnce: 0, sendNotes: 1));
        expect(toastSays(tester), ['Send notes', 'Its chat is archived.']);
      });

      testWidgets(
        'when the switch is clicked, '
        'then in the frame after, it says its notes go at once, and Send notes is gone.',
        (tester) async {
          await openWithNoteWaiting(tester, backend, overrides: unlisted);

          await press(tester, togetherInBar);

          expect(barSays(tester), (together: 0, atOnce: 1, sendNotes: 0));
        },
      );

      testWidgets(
        'when the switch is clicked and the server refuses it, '
        "then it says its notes go together again, Send notes back, and the toast says why, in the server's words.",
        (tester) async {
          final held = await openWithNoteWaiting(
            tester,
            backend,
            overrides: unlisted,
          );
          backend.pageActFailure = const Refused('The issue is closed.');
          await press(tester, togetherInBar);

          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(barSays(tester), (together: 1, atOnce: 0, sendNotes: 1));
          expect(toastSays(tester), ['Notes at once', 'The issue is closed.']);
        },
      );
    },
  );
}
