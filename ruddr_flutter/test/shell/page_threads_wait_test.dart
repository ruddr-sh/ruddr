import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageMargin;

import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'waits_for_test.dart' show faceSays;

// A page's Threads says how many there are, or that there are none, only
// once the page's view has come (L258; loading.md, *No empty state before
// the view knows*): until then, its agent's face stands where they will,
// in the margin on the desktop and in the sheet on the phone, once the
// wait has held 500 ms.

/// Kestrel's Projects page, whose chat, Brief, is archived, so that no
/// chat's model holds its view.
FakeBackend projectsPageUnheld() => KestrelPages.backend()
  ..chats = [
    for (final chat in DecisionsPage.chats)
      chat.id == DecisionsPage.brief.id
          ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 9))
          : chat,
  ];

/// Holds each page's view [backend] sends on its way, for as long as the
/// test runs or until it completes, made in the test's own zone, where its
/// frames run.
Completer<void> holdPageViews(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.pageViewHeld = held.future;
  return held;
}

/// Opens kestrel's Projects page, then its Threads once it stands, and lets
/// [time] pass.
Future<void> openProjectsThreads(WidgetTester tester, Duration time) async {
  containerOf(
    tester,
  ).read(sidePanelProvider.notifier).openPage(KestrelPages.projects.id);
  await letPageSettle(tester);
  await tester.tap(threadsButton);
  await tester.pump();
  await tester.pump(time);
}

/// How many times [finder] finds something in the page's margin.
int inMargin(Finder finder) => find
    .descendant(of: find.byType(PageMargin), matching: finder)
    .evaluate()
    .length;

/// How many times [finder] finds something in the page's sheet.
int inSheet(Finder finder) =>
    find.descendant(of: theSheet, matching: finder).evaluate().length;

/// Whose face stands in what [finder] finds, by its chat's name.
String facesIn(WidgetTester tester, Finder finder) => tester
    .widgetList<ChatAvatar>(
      find.descendant(
        of: find.descendant(of: finder, matching: find.byType(OnItsWayFace)),
        matching: find.byType(ChatAvatar),
      ),
    )
    .map((avatar) => avatar.chat.name)
    .join('; ');

/// What the margin says with no threads.
const marginNone =
    'Turn Note on and click anything on the page to pin a note to it, or '
    'Ctrl+click it.';

/// What the sheet says with no threads.
const sheetNone = 'Long-press anything on the page to pin a note to it.';

void main() {
  readsSemantics();

  group(
    "Given Design pages on the desktop, kestrel's Projects page, which no chat's model holds,",
    () {
      late FakeBackend backend;

      setUp(() => backend = projectsPageUnheld());

      testWidgets(
        'when the server holds its view, the page and its Threads open and 600 ms pass, '
        "then its margin shows Brief's face over \"Reading the threads…\", with no count and no words for none.",
        (tester) async {
          holdPageViews(backend);
          await startWithPage(tester, backend, FakePageWeb());

          await openProjectsThreads(tester, const Duration(milliseconds: 600));

          expect(
            (
              face: inMargin(faceSays('Reading the threads…')),
              whose: facesIn(tester, find.byType(PageMargin)),
              count: inMargin(find.text('0')),
              none: inMargin(find.text(marginNone)),
            ),
            (face: 1, whose: 'Brief', count: 0, none: 0),
          );
        },
      );

      testWidgets(
        'when the server holds its view, the page and its Threads open, 600 ms pass and its view comes with no notes, '
        'then its margin counts 0 and says how to pin a note, with no face.',
        (tester) async {
          final held = holdPageViews(backend);
          await startWithPage(tester, backend, FakePageWeb());
          await openProjectsThreads(tester, const Duration(milliseconds: 600));

          held.complete();
          await letPageSettle(tester);

          expect(
            (
              face: inMargin(faceSays('Reading the threads…')),
              count: inMargin(find.text('0')),
              none: inMargin(find.text(marginNone)),
            ),
            (face: 0, count: 1, none: 1),
          );
        },
      );
    },
  );

  group("Given the phone, kestrel's Projects page, which no chat's model holds,", () {
    late FakeBackend backend;

    setUp(() => backend = projectsPageUnheld());

    testWidgets(
      'when the server holds its view, the page and its Threads open and 600 ms pass, '
      "then its sheet shows Brief's face over \"Reading the threads…\" under Threads, with no count and no words for none.",
      (tester) async {
        holdPageViews(backend);
        await startPhoneWithPage(tester, backend, FakePageWeb());

        await openProjectsThreads(tester, const Duration(milliseconds: 600));

        expect(
          (
            face: inSheet(faceSays('Reading the threads…')),
            whose: facesIn(tester, theSheet),
            title: inSheet(find.text('Threads', findRichText: true)),
            none: inSheet(find.text(sheetNone)),
          ),
          (face: 1, whose: 'Brief', title: 1, none: 0),
        );
      },
    );

    testWidgets(
      'when the server holds its view, the page and its Threads open, 600 ms pass and its view comes with no notes, '
      'then its sheet counts 0 by Threads and says how to pin a note, with no face.',
      (tester) async {
        final held = holdPageViews(backend);
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await openProjectsThreads(tester, const Duration(milliseconds: 600));

        held.complete();
        await letPageSettle(tester);

        expect(
          (
            face: inSheet(faceSays('Reading the threads…')),
            title: inSheet(find.text('Threads  0', findRichText: true)),
            none: inSheet(find.text(sheetNone)),
          ),
          (face: 0, title: 1, none: 1),
        );
      },
    );
  });
}
