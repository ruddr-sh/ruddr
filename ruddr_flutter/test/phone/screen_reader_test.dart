import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentState;
import 'package:ruddr_flutter/src/model/decision.dart'
    show TitledOption, WaitsOn;
import 'package:ruddr_flutter/src/phone/chat_screen.dart' show ChatScreen;
import 'package:ruddr_flutter/src/phone/find_screen.dart' show FindScreen;
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../shell/projects_rail_test.dart' show viewLink;
import '../support/app.dart';
import '../support/calls.dart';
import '../support/chat_filter.dart' show openFilter;
import '../support/chat_find.dart' show chooseChatFind, lookInChat;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/edge_swipe.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show showPhoneDecision;
import '../support/phone_decision_fixtures.dart';
import '../support/phone_reader.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart' show openReviewOnPhone;
import '../support/semantics.dart';
import '../support/steps_heard.dart';
import '../support/thread_fixtures.dart' show Threaded;
import '../support/threads.dart' show startThreadedPhone;
import 'agent_sheet_test.dart' show openSheet;
import 'frame_change_test.dart' show desktopWindow;
import 'home_test.dart' show rowOf;
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone, pageBack;
import 'pair_with_pc_test.dart' show phoneKeepingNothing;
import 'projects_test.dart' show tapAndSettle;

/// What a screen reader names each field it reaches.
List<String> _fieldNames() => [
  for (final node in screenReaderNodes())
    if (node.flagsCollection.isTextField) node.label,
];

void main() {
  readsSemantics();

  testWidgets(
    'Given a phone that has never paired, '
    'when you open Type it instead from Scan the code, '
    'then Pair with your PC is a heading and its fields are named Address and Code.',
    (tester) async {
      await showPairingPhone(
        tester,
        phoneKeepingNothing(),
        scanner: StillScanner(),
      );
      await tapAndSlide(tester, find.text('Scan the code'));

      await tapAndSlide(tester, find.text('Type it instead'));
      final fields = [
        for (final node in screenReaderNodes())
          if (node.flagsCollection.isTextField)
            (
              node.label,
              node.getSemanticsData().hasAction(SemanticsAction.tap),
            ),
      ];

      expect(
        screenReaderNodes()
            .where((node) => node.headingLevel > 0)
            .map((node) => node.label),
        ['Pair with your PC'],
      );
      expect(fields, unorderedEquals([('Address', true), ('Code', true)]));
    },
  );

  testWidgets('Given Search in Larch on Home, '
      'when a screen reader activates its row, '
      'then the named button opens the Search chat.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    final row = screenReaderNodes().singleWhere(
      (node) => node.label.startsWith('Search, Larch'),
    );
    final role = row.flagsCollection.isButton;
    row.owner!.performAction(row.id, SemanticsAction.tap);
    await settle(tester);
    final chat = screenReaderLabels();

    expect(role, isTrue);
    expect(chat, readsScreen('Search', hiding: ['Chats']));
  });

  testWidgets('Given Search in Larch on Home, '
      'when a screen reader long presses its named row, '
      'then the chat menu offers Archive.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    final row = screenReaderNodes().singleWhere(
      (node) => node.label.startsWith('Search, Larch'),
    );
    row.owner!.performAction(row.id, SemanticsAction.longPress);
    await settle(tester);
    final labels = screenReaderLabels();

    expect(labels, containsOnce('Archive'));
  });

  testWidgets("Given Search's menu open from its row on Home, "
      'when a screen reader taps Delete… by its name, '
      'then the button asks whether to delete Search.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await tester.longPress(rowOf('Search · Larch'));
    await settle(tester);
    final button = screenReaderNodes()
        .singleWhere((node) => node.label == 'Delete…')
        .flagsCollection
        .isButton;

    await doByName(tester, 'Delete…');

    expect(
      (button: button, asks: screenReaderLabels().contains('Delete Search?')),
      (button: true, asks: true),
    );
  });

  testWidgets('Given a chat on the phone with nothing written in its box, '
      'when its first letter is written, '
      'then the box is the one that stood there, by the same name.', (
    tester,
  ) async {
    await startThreadedPhone(tester, Threaded.backend());
    final box = find.descendant(
      of: find.byType(ChatScreen),
      matching: find.byType(EditableText),
    );
    final stood = tester.state(box);
    final name = _fieldNames().single;

    await tester.enterText(box, 'a');
    await settle(tester);

    expect(
      (stands: tester.state(box) == stood, name: _fieldNames().single),
      (stands: true, name: name),
    );
  });

  testWidgets('Given Find in a chat on the phone with nothing written in it, '
      'when its first letter is written, '
      'then the field is the one that stood there, by the same name.', (
    tester,
  ) async {
    await startThreadedPhone(tester, Threaded.backend());
    await chooseChatFind(tester);
    final field = find.descendant(
      of: find.byType(FindScreen),
      matching: find.byType(EditableText),
    );
    final stood = tester.state(field);
    final name = _fieldNames().single;

    await lookInChat(tester, 'a');

    expect(
      (stands: tester.state(field) == stood, name: _fieldNames().single),
      (stands: true, name: name),
    );
  });

  testWidgets('Given Retry fix is waiting for permission, '
      'when you open its chat, '
      'then the screen reader finds the named Allow and Deny buttons.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: FailedState.atRest(FailedState.asking)),
    );

    await showChat(tester, ChatState.retryFix.id);
    final actions = [
      for (final node in screenReaderNodes())
        if (node.label == 'Allow' || node.label == 'Deny')
          (
            node.label,
            node.flagsCollection.isButton,
            node.getSemanticsData().hasAction(SemanticsAction.tap),
          ),
    ];

    expect(
      actions,
      unorderedEquals([('Allow', true, true), ('Deny', true, true)]),
    );
  });

  testWidgets('Given Retry fix is waiting for permission, '
      'when a screen reader reaches its row on Home, '
      'then the named row button says what needs you.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [FailedState.asking]));

    final row = screenReaderNodes()
        .singleWhere((node) => node.label.startsWith('Retry fix, pebble_sync'))
        .getSemanticsData();

    expect(row.flagsCollection.isButton, isTrue);
    expect(row.label, contains('1 needs you'));
  });

  testWidgets('Given Home with Group by project off, '
      'when a screen reader turns it on in the filter, '
      'then the same named switch reports that it is on.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await openFilter(tester);

    final control = screenReaderNodes().singleWhere(
      (node) => node.label == 'Group by project',
    );
    final before = control.flagsCollection.isToggled;
    control.owner!.performAction(control.id, SemanticsAction.tap);
    await settle(tester);
    final after = screenReaderNodes()
        .singleWhere((node) => node.label == 'Group by project')
        .flagsCollection
        .isToggled;

    expect((before, after), (Tristate.isFalse, Tristate.isTrue));
  });

  testWidgets('Given P13 open on its question, '
      'when a screen reader activates the Option B tab, '
      'then it reads B as the selected tab and one Answer B button.', (
    tester,
  ) async {
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );

    final option = screenReaderNodes().singleWhere(
      (node) => node.label == 'Option B',
    );
    option.owner!.performAction(option.id, SemanticsAction.tap);
    await settle(tester);
    final nodes = screenReaderNodes()
        .map((node) => node.getSemanticsData())
        .toList();

    expect(
      nodes
          .singleWhere((node) => node.label == 'Option B')
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    expect(
      nodes.where(
        (node) => node.label == 'Answer B' && node.flagsCollection.isButton,
      ),
      hasLength(1),
    );
  });

  testWidgets('Given the phone screens with their normal controls, '
      'when each screen is opened on its own, '
      'then each has readable content and its controls have names and roles.', (
    tester,
  ) async {
    final declared = phoneScreenTypes();
    final covered = <String>{};
    final issues = <String>[];

    for (final screen in phoneReaderScreens) {
      await tester.pumpWidget(const SizedBox.shrink());
      await screen.open(tester);
      final nodes = screenReaderNodes()
          .map((node) => node.getSemanticsData())
          .toList();
      final landmark = screen.landmark;
      final name = landmark == null
          ? '${screen.type}'
          : '${screen.type} ($landmark)';
      if (find.byType(screen.type).evaluate().isEmpty ||
          !nodes.any(
            (node) => landmark == null
                ? node.label.isNotEmpty
                : node.label == landmark,
          )) {
        issues.add('$name has no readable content');
      } else {
        covered.add('${screen.type}');
      }
      for (final node in unnamedScreenControls(nodes)) {
        issues.add('$name: $node');
      }
    }

    expect(covered, unorderedEquals(declared));
    expect(issues, isEmpty);
  });

  testWidgets(
    "Given six steps at the foot of Search's chat, folded into the last one, "
    'when a screen reader opens them, '
    'then it hears an open button that says 6 steps, one for the first two, and one for each step that opens something.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: searchAfter([
          readsFile('results.dart', minute: 11),
          readsFile('field.dart', minute: 12),
          readsFile('empty.dart', minute: 13),
          startsAgent(ChatState.retryFix.id, minute: 14),
          readsFile('history.dart', minute: 15),
          readsFile('rows.dart', minute: 16),
        ]),
      );
      await showChat(tester, ChatState.search.id);

      await pressHeard(tester, 'rows.dart\nlib/src/search');

      expect(
        heardAs([
          '6 steps',
          '2 more',
          'empty.dart',
          'Started Retry fix',
          'history.dart',
          'rows.dart',
        ]),
        [
          ('6 steps', button: true, open: true),
          ('2 more', button: true, open: null),
          ('empty.dart', button: true, open: null),
          ('Started Retry fix', button: true, open: null),
          ('history.dart', button: true, open: null),
          ('rows.dart', button: true, open: null),
        ],
      );
    },
  );

  testWidgets(
    "Given its agent's words on the reviewer's mail in Search's chat, a line among its steps, "
    'when a screen reader opens them, '
    'then it hears an open button by their first line, and the rest of them.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: searchAfter([
          saysThere('reply', 'B, at both widths.', minute: 11),
          reviewerSays('approved: B.', minute: 12),
          saysThere(
            'words',
            'Both widths hold B.\n\nThe three suggestions stay.',
            minute: 13,
          ),
        ]),
      );
      await showChat(tester, ChatState.search.id);
      await pressHeard(tester, 'Both widths hold B.');

      await pressHeard(tester, 'Both widths hold B.');

      expect(heardAs(['Both widths hold B.']), [
        ('Both widths hold B.', button: true, open: true),
      ]);
      expect(screenReaderLabels(), contains('The three suggestions stay.'));
    },
  );

  testWidgets(
    "Given its agent's words on the reviewer's mail open among the steps of Search's chat, "
    'when a screen reader folds them, '
    'then it hears a folded button by their first line, and none of the rest.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: searchAfter([
          saysThere('reply', 'B, at both widths.', minute: 11),
          reviewerSays('approved: B.', minute: 12),
          saysThere(
            'words',
            'Both widths hold B.\n\nThe three suggestions stay.',
            minute: 13,
          ),
        ]),
      );
      await showChat(tester, ChatState.search.id);
      await pressHeard(tester, 'Both widths hold B.');
      await pressHeard(tester, 'Both widths hold B.');

      await pressHeard(tester, 'Both widths hold B.');

      expect(heardAs(['Both widths hold B.']), [
        ('Both widths hold B.', button: true, open: false),
      ]);
      expect(
        screenReaderLabels(),
        isNot(contains('The three suggestions stay.')),
      );
    },
  );

  testWidgets('Given Design pages has the page Decisions page in its chat, '
      'when you open the page from its card, '
      'then the page heading is a named link that says where it goes.', (
    tester,
  ) async {
    await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
    await showChat(tester, PagesPage.chat.id);

    await tapAndSettle(tester, find.text('Open page'));
    final link = screenReaderNodes()
        .map((node) => node.getSemanticsData())
        .singleWhere((node) => node.hint == 'The message that brought it');

    expect(link.label, 'Decisions page');
    expect(link.headingLevel, greaterThan(0));
    expect(link.flagsCollection.isLink, isTrue);
    expect(link.hasAction(SemanticsAction.tap), isTrue);
  });

  testWidgets('Given P8 in Design pages, '
      'when you open the decision from its card, '
      'then the decision heading is a named link that says where it goes.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card],
        },
      ),
    );
    await showChat(tester, DecisionsPage.designPages.id);

    await tapAndSettle(tester, find.text('Open decision'));
    final link = screenReaderNodes()
        .map((node) => node.getSemanticsData())
        .singleWhere((node) => node.hint == 'Where it was asked');

    expect(link.label, 'P8 · Shell');
    expect(link.headingLevel, greaterThan(0));
    expect(link.flagsCollection.isLink, isTrue);
    expect(link.hasAction(SemanticsAction.tap), isTrue);
  });

  testWidgets('Given your answer A to P13 is waiting for Design pages, '
      'when its Decisions list opens, '
      'then P13 reads what you answered and who it waits on.', (tester) async {
    final decision = PhoneDecisionPage.p13.copyWith(
      waitsOn: () => WaitsOn.agent,
      answered: () => const [TitledOption('A', 'Home is the only root')],
    );
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: PhoneDecisionPage.backend(
        decisions: [decision],
        views: {decision.id: PhoneDecisionPage.p13Answered},
      ),
    );
    await readDecisions(tester);
    await showChat(tester, decision.chat);

    await goThrough(tester, PanelKind.decisions);
    final row = screenReaderNodes()
        .map((node) => node.getSemanticsData())
        .singleWhere((node) => node.label.startsWith('P13. '));

    expect(row.value, 'you answered A · waits on Design pages');
  });

  testWidgets('Given two changes left to review in picker.dart, '
      'when the review opens on its file list, '
      'then the file row names the file and the changes left.', (tester) async {
    final backend = ReviewPage.backend();

    await openReviewOnPhone(tester, backend);
    final row = screenReaderNodes()
        .map((node) => node.getSemanticsData())
        .singleWhere((node) => node.label == ReviewPage.picker);

    expect(row.value, '2 changes to review');
    expect(row.hasAction(SemanticsAction.tap), isTrue);
  });

  testWidgets('Given Pause beside the name folded in Threads, '
      'when a screen reader taps the thread row, '
      'then the named button opens its thread.', (tester) async {
    await startThreadedPhone(tester, Threaded.backend());
    await goThrough(tester, PanelKind.threads);

    final row = screenReaderNodes().singleWhere(
      (node) => node.label.startsWith('Thread Pause beside the name'),
    );
    final isButton = row.flagsCollection.isButton;
    row.owner!.performAction(row.id, SemanticsAction.tap);
    await settle(tester);
    final repliesTo = tester
        .widgetList<ThreadBox>(find.byType(ThreadBox))
        .map((box) => box.thread.topic);

    expect(isButton, isTrue);
    expect(repliesTo, containsOnce('Pause beside the name'));
  });

  testWidgets('Given Home lists Search, '
      'when you open Search and tap its Back arrow, '
      'then the screen reader follows Home, Search and Home again.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    final home = screenReaderLabels();
    await tapAndSettle(tester, rowOf('Search · Larch'));
    final chat = screenReaderLabels();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.pump(midMotion);
    final leaving = screenReaderLabels();
    await settle(tester);
    final returned = screenReaderLabels();

    expect(home, readsScreen('Chats', hiding: ['Back']));
    expect(chat, readsScreen('Search', hiding: ['Chats']));
    expect(leaving, readsScreen('Chats', hiding: ['Back']));
    expect(returned, readsScreen('Chats', hiding: ['Back']));
  });

  testWidgets('Given Search kept after going back to Home, '
      'when you reopen Search from its row, '
      'then the screen reader reads Search again.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await tapAndSettle(tester, rowOf('Search · Larch'));
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tapAndSettle(tester, rowOf('Search · Larch'));

    expect(screenReaderLabels(), readsScreen('Search', hiding: ['Chats']));
  });

  testWidgets('Given Search open from Home on an iPhone, '
      'when you swipe it back from the edge, '
      'then the screen reader reads Home again.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);

    final finger = await holdFromEdge(tester, from: 6, across: .7);
    await finger.up();
    await settle(tester);

    expect(screenReaderLabels(), readsScreen('Chats', hiding: ['Back']));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Given Search open from Home on Android, '
      'when you press Android Back, '
      'then the screen reader reads Home again.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);

    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(screenReaderLabels(), readsScreen('Chats', hiding: ['Back']));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Given Home with Search kept after Back, '
      'when you switch Home to Projects, '
      'then the screen reader reads the project views.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tapAndSettle(tester, viewLink('Projects'));

    expect(screenReaderLabels(), readsScreen('Overview', hiding: ['Back']));
  });

  testWidgets(
    "Given Retry fix open on the phone and Search's reviewer stopped while Search is paused, "
    "when you tap the reviewer's stop notification and go back twice, "
    'then the screen reader follows the reviewer, Search and Home.',
    (tester) async {
      final search = TeamState.search.copyWith(
        state: AgentState.idle,
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 14, 28),
      );
      final reviewer = ForwardState.stopped.copyWith(
        stopForward: 'Its coordinator is paused',
      );
      final push = FakePush(first: 'fcm-1');
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in TeamState.atRest)
              if (chat.id == search.id)
                search
              else if (chat.id == reviewer.id)
                reviewer
              else
                chat,
          ],
        ),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await showChat(tester, ChatState.retryFix.id);

      push.tap(CallItem(CallType.stopped, reviewer.id));
      await letPageSettle(tester);
      final member = screenReaderLabels();
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      final coordinator = screenReaderLabels();
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      final home = screenReaderLabels();

      expect(member, readsScreen('reviewer', hiding: ['Retry fix', 'Chats']));
      expect(coordinator, readsScreen('Search', hiding: ['reviewer', 'Chats']));
      expect(home, readsScreen('Chats', hiding: ['Back']));
    },
  );

  testWidgets('Given Design pages open with the decisions page in its chat, '
      'when you open the page from its card and go back, '
      'then the screen reader follows the page and returns to the chat.', (
    tester,
  ) async {
    await startPhoneWithPage(
      tester,
      twoNotesBackend(),
      webWith(n4: n4OnPhone, n1: n1OnPhone),
    );
    await showChat(tester, PagesPage.chat.id);

    await tester.tap(find.text('Open page'));
    await letPageSettle(tester);
    final page = screenReaderLabels();
    await tester.tap(pageBack);
    await letPageSettle(tester);
    final chat = screenReaderLabels();

    expect(page, readsScreen('The page', hiding: ['Open page']));
    expect(chat, readsScreen('Open page', hiding: ['The page']));
  });

  testWidgets("Given Search with its agent's sheet open, "
      'when you close the sheet with Back, '
      'then the screen reader returns to the chat.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);
    await openSheet(tester);
    final sheet = screenReaderLabels();

    await tester.binding.handlePopRoute();
    await settle(tester);
    final chat = screenReaderLabels();

    expect(sheet, readsScreen('Agent', hiding: ['Back']));
    expect(chat, readsScreen('Back', hiding: ['Agent']));
  });

  testWidgets("Given Search open in the phone's layout, "
      "when the window widens to a desktop's width, "
      'then the screen reader reads the chat in the desktop layout.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: [ChatState.search]),
      frame: FakeFrame(),
      onPhone: false,
    );
    await showChat(tester, ChatState.search.id);

    tester.view.physicalSize = desktopWindow;
    await settle(tester);

    expect(screenReaderLabels(), readsScreen('Search', hiding: ['Back']));
  });
}
