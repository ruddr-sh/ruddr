import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;
import 'package:ruddr_flutter/src/phone/decision_screen.dart'
    show DecisionScreen;
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart'
    show DecisionsScreen, PageScreen;
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ChatMenuPanel;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/theme/text_size.dart';

import '../shell/projects_rail_test.dart' show projectView;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart' show headerMenu;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/large_text.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show doorTo, goThrough, letPageSettle;
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_head_fixtures.dart';
import '../support/phone_send_notes.dart' show openPageOnPhone, pageWithNotes;
import '../support/review_fixtures.dart';
import '../support/reviews.dart' show openReviewOnPhone;
import '../support/routines.dart' show startPhoneOnOverview;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'decision_head_test.dart' show builtBy;

const _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});
const _iphoneWidth = 393.0;
const _sizes = [narrowPhone, Size(_iphoneWidth, 852), phoneDrawing];
const _scales = [1.0, largestBefore14, TextSize.most];

Finder _barIn(Type screen) => find.descendant(
  of: find.byType(screen),
  matching: find.byType(PhoneAppBar),
);

Future<Map<String, List<String>>> _readHead(
  WidgetTester tester,
  Finder head, {
  required List<Size> sizes,
  required List<double> scales,
  List<String> labels = const [],
  String? capture,
}) async {
  final problems = <String, List<String>>{};
  for (final size in sizes) {
    setWindowSize(tester, size);
    for (final scale in scales) {
      setTextScale(tester, scale);
      await settle(tester);
      final crowded = [
        ...crowdedHead(tester, head),
        for (final label in labels)
          if (find
                  .descendant(of: head, matching: find.text(label))
                  .hitTestable()
                  .evaluate()
                  .length !=
              1)
            '$label is out of reach',
      ];
      if (capture != null &&
          size.width == _iphoneWidth &&
          scale == TextSize.most) {
        await captureWindow(tester, '$capture.${defaultTargetPlatform.name}');
      }
      if (crowded.isNotEmpty) {
        problems['${size.width} points at ${scale * 100}%'] = crowded;
      }
    }
  }
  return problems;
}

void main() {
  readsSemantics();

  testWidgets('Given Home with chats on a phone at 360, 393 and 412 points, '
      'when its text grows from 100 % through 130 % to the cap, '
      'then both view labels and the controls fit apart in the head (A596).', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      asItsPlatform: true,
    );

    final problems = await _readHead(
      tester,
      _barIn(Home),
      sizes: _sizes,
      scales: _scales,
      labels: const ['Chats', 'Projects'],
      capture: 'head-text-home',
    );

    expect(problems, isEmpty);
  }, variant: _platforms);

  testWidgets('Given Projects on a phone at 360, 393 and 412 points, '
      'when its text grows from 100 % through 130 % to the cap, '
      'then both view labels and the controls fit apart in the head (A596).', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      asItsPlatform: true,
    );
    await settle(tester);
    await tester.tap(find.text('Projects'));
    await settle(tester);

    final problems = await _readHead(
      tester,
      _barIn(Home),
      sizes: _sizes,
      scales: _scales,
      labels: const ['Chats', 'Projects'],
      capture: 'head-text-projects',
    );

    expect(problems, isEmpty);
  }, variant: _platforms);

  testWidgets(
    "Given a project's Overview on a phone at 360, 393 and 412 points, "
    'when its text grows from 100 % through 130 % to the cap, '
    'then the heading, Find and More fit apart in the head (A596).',
    (tester) async {
      await startPhoneOnOverview(
        tester,
        FakeBackend(chats: TeamState.atRest),
        project: Projects.larch.id,
      );

      final problems = await _readHead(
        tester,
        _barIn(ProjectScreen),
        sizes: _sizes,
        scales: _scales,
      );

      expect(problems, isEmpty);
    },
    variant: _platforms,
  );

  testWidgets(
    'Given a chat with three team members and every door on a phone at 360, 393 and 412 points, '
    'when its text grows from 100 % through 130 % to the cap, '
    'then its name, project and controls fit apart in both rows of the head (A596).',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
        asItsPlatform: true,
      );
      await showChat(tester, PhoneHead.alone.id);

      final problems = await _readHead(
        tester,
        find.descendant(
          of: find.byType(ChatScreen),
          matching: find.byType(ScreenHead),
        ),
        sizes: _sizes,
        scales: _scales,
      );

      expect(problems, isEmpty);
    },
    variant: _platforms,
  );

  testWidgets('Given a chat with three doors and a name too long for its head, '
      'when the phone turns sideways at the text cap, '
      'then its name ends before the first door in the app bar (A596).', (
    tester,
  ) async {
    const name =
        'Check tide tables for every harbor before release and write down how far ahead each reading reaches on the west pier';
    setPhoneDrawingSize(tester);
    setTextScale(tester, TextSize.most);
    final backend = PhoneHead.backend(team: 0, doors: PhoneHead.allDoors);
    backend.chats = [PhoneHead.alone.copyWith(name: name)];
    await pumpApp(tester, backend: backend, asItsPlatform: true);
    await showChat(tester, PhoneHead.alone.id);
    final head = _barIn(ChatScreen);
    final nameInHead = find.descendant(of: head, matching: find.text(name));
    final pagesInHead = find.descendant(
      of: head,
      matching: doorTo(PanelKind.pages),
    );

    setWindowSize(tester, phoneSideways);
    await settle(tester);

    expect(pagesInHead.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(nameInHead).right,
      lessThanOrEqualTo(tester.getRect(pagesInHead).left),
    );
  }, variant: _platforms);

  testWidgets(
    'Given a chat name that fits in the Decisions head at 100 %, '
    'when the phone text grows to 130 %, '
    'then the head still draws the whole chat name beside Find (A496, A596).',
    (tester) async {
      const name = 'Refining retries and tide data';
      setPhoneDrawingSize(tester);
      setTextScale(tester, 1);
      final backend = PhoneHead.backend(team: 0, doors: {PanelKind.decisions});
      backend.chats = [PhoneHead.alone.copyWith(name: name)];
      await pumpApp(tester, backend: backend, asItsPlatform: true);
      await showChat(tester, PhoneHead.alone.id);
      await goThrough(tester, PanelKind.decisions);
      final words = find.descendant(
        of: find.descendant(
          of: _barIn(DecisionsScreen),
          matching: find.text(name),
        ),
        matching: find.byType(RichText),
      );
      final cutAt100 = tester
          .renderObject<RenderParagraph>(words)
          .didExceedMaxLines;

      setTextScale(tester, largestBefore14);
      await settle(tester);
      final larger = tester.renderObject<RenderParagraph>(words);

      expect(cutAt100, isFalse);
      expect(larger.didExceedMaxLines, isFalse);
      expect(crowdedHead(tester, _barIn(DecisionsScreen)), isEmpty);
    },
    variant: _platforms,
  );

  testWidgets(
    'Given a page with two notes to send on a phone at 360, 393 and 412 points, '
    'when its text grows from 100 % through 130 % to the cap, '
    'then the page title and actions fit apart in the head (A596).',
    (tester) async {
      await openPageOnPhone(
        tester,
        PagesPage.backend(row: PagesPage.together, view: pageWithNotes(2)),
      );

      final problems = await _readHead(
        tester,
        _barIn(PageScreen),
        sizes: _sizes,
        scales: _scales,
      );

      expect(problems, isEmpty);
    },
    variant: _platforms,
  );

  testWidgets(
    'Given a review on its file list on a phone at 360, 393 and 412 points, '
    'when its text grows from 100 % through 130 % to the cap, '
    'then the review title and actions fit apart in the head (A596).',
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());

      final problems = await _readHead(
        tester,
        _barIn(ReviewScreen),
        sizes: _sizes,
        scales: _scales,
      );

      expect(problems, isEmpty);
    },
    variant: _platforms,
  );

  testWidgets(
    'Given a decision built by two commits on a phone at 360, 393 and 412 points, '
    'when its text grows from 100 % through 130 % to the cap, '
    'then its title and controls fit apart in the head (A596).',
    (tester) async {
      await showPhoneDecision(
        tester,
        builtBy(DecisionsPage.rowsCommits.sublist(0, 2)),
        DecisionsPage.p8.id,
      );

      final problems = await _readHead(
        tester,
        _barIn(DecisionScreen),
        sizes: _sizes,
        scales: _scales,
      );

      expect(problems, isEmpty);
    },
    variant: _platforms,
  );

  testWidgets(
    "Given a project's Code view on a phone at 360, 393 and 412 points, "
    'when its text grows from 100 % through 130 % to the cap, '
    'then Code, its project and Back fit apart in the head (A596).',
    (tester) async {
      await startOnKestrelPhone(tester, CodeWork.backend());
      await tester.tap(projectView('Code'));
      await letPageSettle(tester);

      final problems = await _readHead(
        tester,
        _barIn(ProjectScreen),
        sizes: _sizes,
        scales: _scales,
      );

      expect(problems, isEmpty);
    },
    variant: _platforms,
  );

  testWidgets("Given a chat's More menu on a phone at 360, 393 and 412 points, "
      'when its text grows from 100 % through 130 % to the cap, '
      'then the menu words and controls fit apart (A596).', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: [ChatState.search]),
      asItsPlatform: true,
    );
    await showChat(tester, ChatState.search.id);
    await tester.tap(headerMenu);
    await settle(tester);

    final problems = await _readHead(
      tester,
      find.byType(ChatMenuPanel),
      sizes: _sizes,
      scales: _scales,
    );

    expect(problems, isEmpty);
  }, variant: _platforms);
}
