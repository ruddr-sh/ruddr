import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/context_donut.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart' show livePagesProvider;
import 'package:ruddr_flutter/src/shell/project_menu.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart' show UnitCard;
import 'package:ruddr_flutter/src/shell/team.dart' show StripRow, TeamButton;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LivePageRow;

import '../shell/projects_rail_test.dart' show footRow, viewLink;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/ask_once.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart' show ClaudeArtifact;
import '../support/pages.dart' show letPageSettle, pagesButton, siteWeb;
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/phone_head_fixtures.dart';
import '../support/project_terminals.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/semantics.dart';
import '../support/standing_sheets.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/unposted.dart';
import 'compaction_test.dart' show openOnPhone;
import 'live_page_test.dart' show liveUp, openArtifact, showDesignPages;
import 'menus_test.dart' show chooseInSheet, homeRowOf;
import 'projects_test.dart' show tapAndSettle;
import 'state_today_test.dart' show openTodayOnPhone, pressBack;

// What a row or a head of the phone's screens opened, as that row or head goes
// (A570; loading.md, *Out of reach*): a menu, a sheet and a question stand
// until you close them, and still do what they say.

/// [chats], the chat [id] among them archived at 21:45 on another device.
List<Chat> archivedIn(List<Chat> chats, ChatId id) => [
  for (final chat in chats)
    chat.id == id ? chat.copyWith(archivedAt: PhoneHead.at(21, 45)) : chat,
];

void main() {
  readsSemantics();

  group('Given the menu of Conflict resolution v2 open from its row on Home,', () {
    late FakeBackend backend;

    setUp(() => backend = PhoneHead.backend(team: 0, doors: const {}));

    Future<void> open(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        clock: drawingClock(PhoneHead.drawnAt),
      );
      await tester.longPress(homeRowOf(PhoneHead.alone.name));
      await settle(tester);
    }

    /// It's archived on another device, and its row leaves Home's list.
    Future<void> archive(WidgetTester tester) async {
      backend.chats = archivedIn(backend.chats, PhoneHead.alone.id);
      await deliver(tester);
      await settle(tester);
    }

    /// It's deleted on another device.
    Future<void> delete(WidgetTester tester) async {
      backend.chats = [
        for (final chat in backend.chats)
          if (chat.id != PhoneHead.alone.id) chat,
      ];
      await deliver(tester);
      await settle(tester);
    }

    testWidgets(
      'when the chat is archived on another device, '
      'then its row goes, and the menu stands, offering what an archived chat has.',
      (tester) async {
        await open(tester);

        await archive(tester);

        expect(
          (
            rows: homeRowOf(PhoneHead.alone.name).evaluate().length,
            menu: menuOf(tester),
          ),
          (rows: 0, menu: 'Reopen, —, Delete…'),
        );
      },
    );

    testWidgets(
      "when the chat is archived on another device and you press Android's Back, "
      'then the menu goes and leaves Home.',
      (tester) async {
        await open(tester);
        await archive(tester);

        await pressBack(tester);

        expect(
          (menu: chatMenu.evaluate().length, home: homeAlone()),
          (menu: 0, home: true),
        );
      },
    );

    testWidgets(
      'when the chat is archived on another device, and Delete… is chosen, then Delete, '
      'then it is asked, and the server is asked to delete it.',
      (tester) async {
        await open(tester);
        await archive(tester);
        await chooseInSheet(tester, 'Delete…');
        final asked = questionWords(tester).first;

        await tester.tap(inQuestion(find.text('Delete')));
        await settle(tester);

        expect(
          {
            'asked': asked,
            'deletes': backend.deletes,
            'asks': question.evaluate().length,
          },
          {
            'asked': 'Delete Conflict resolution v2?',
            'deletes': [PhoneHead.alone.id],
            'asks': 0,
          },
        );
      },
    );

    testWidgets('when the chat is deleted on another device, '
        'then the menu stands as it was.', (tester) async {
      await open(tester);
      final menu = menuOf(tester);

      await delete(tester);

      expect(menuOf(tester), menu);
    });

    testWidgets(
      'when Delete… is chosen and the chat is deleted on another device, '
      'then the question goes, as there is nothing left to delete.',
      (tester) async {
        await open(tester);
        await chooseInSheet(tester, 'Delete…');

        await delete(tester);

        expect(
          (asks: question.evaluate().length, home: homeAlone()),
          (asks: 0, home: true),
        );
      },
    );

    testWidgets("when it's closed and another chat's row is held, "
        "then that one's menu opens in its place, titled by its name.", (
      tester,
    ) async {
      backend.chats = [...backend.chats, MadeUp.docsPass];
      await open(tester);
      await pressBack(tester);

      await tester.longPress(homeRowOf(MadeUp.docsPass.name));
      await settle(tester);

      expect(
        (
          menus: chatMenu.evaluate().length,
          titled: find
              .descendant(
                of: chatMenu,
                matching: find.text(MadeUp.docsPass.name),
              )
              .evaluate()
              .length,
        ),
        (menus: 1, titled: 1),
      );
    });
  });

  group("Given the menu of #5602 open from its row in harbor's PRs,", () {
    late FakeBackend backend;
    late OpenedLinks links;

    setUp(() {
      backend = HarborAsk.backend();
      links = OpenedLinks();
    });

    /// Opens it, and has #5602 merged on GitHub, its row leaving the lane.
    Future<void> openThenMerged(WidgetTester tester) async {
      await startOnHarborPhone(tester, backend, overrides: [links.override]);
      await pressRowLong(tester, 5602);
      backend.tellPullRequests(MadeUp.harbor.id, [
        for (final row in HarborPulls.all)
          if (row.number != 5602) row,
      ]);
      await deliver(tester);
      await waitOutMotion(tester);
    }

    testWidgets(
      'when #5602 is merged on GitHub and Open on GitHub is tapped, '
      'then the menu had stood without its row, and its page opens in the browser.',
      (tester) async {
        await openThenMerged(tester);
        final rows = prRow(5602).evaluate().length;

        await tapInRowMenu(tester, 'Open on GitHub');

        expect(
          {
            'rows': rows,
            'opened': [for (final (link, _) in links.opened) '$link'],
          },
          {
            'rows': 0,
            'opened': ['https://github.com/harbor-dev/harbor/pull/5602'],
          },
        );
      },
    );

    testWidgets('when #5602 is merged on GitHub and Ask an agent is tapped, '
        "then Ask an agent's sheet opens for it.", (tester) async {
      await openThenMerged(tester);

      await tapInRowMenu(tester, 'Ask an agent');

      expect(askSheet, findsOneWidget);
    });
  });

  testWidgets(
    "Given your review of #5007 the only one that waits for Post, its row's menu open in harbor's Unposted on the phone, "
    'when another device deletes it, and Delete is tapped, '
    'then the menu had stood though the whole list went, and the toast says nothing waits there.',
    (tester) async {
      final backend = HarborUnposted.backend(waits: [HarborUnposted.review]);
      await startOnHarborPhone(tester, backend);
      await chooseTab(tester, 'Unposted');
      await tester.longPress(unpostedRow(HarborUnposted.review.number));
      await waitOutMotion(tester);

      backend.tellUnposted(MadeUp.harbor.id, const []);
      await deliver(tester);
      await waitOutMotion(tester);
      final lists = unpostedList.evaluate().length;
      await tapInRowMenu(tester, 'Delete');

      expect(
        {
          'lists': lists,
          'failed': tester.takeException(),
          'says': toastWords(tester),
        },
        {
          'lists': 0,
          'failed': isA<Refused>(),
          'says': ['nothing waits there'],
        },
      );
    },
  );

  testWidgets(
    "Given Contagens's menu open from its row in field_notebook's Terminals on the phone, "
    'when the last terminal there ends, and Archive is tapped, '
    'then the menu had stood without its row, and the server is asked to archive Contagens.',
    (tester) async {
      final backend = FieldNotebookTerminals.backend([
        FieldNotebookTerminals.dartTest,
      ]);
      await startPhoneOnFieldNotebook(tester, backend);
      await tester.tap(projectViewNamed('Terminals'));
      await settle(tester);
      await tester.longPress(chatRowOf('Contagens'));
      await settle(tester);

      await backend.endChatTerminal(FieldNotebookTerminals.dartTest.address);
      await deliver(tester);
      await settle(tester);
      final rows = chatRowOf('Contagens').evaluate().length;
      await chooseInSheet(tester, 'Archive');

      expect(
        {'rows': rows, 'archived': backend.archives},
        {
          'rows': 0,
          'archived': [ChatState.contagens.id],
        },
      );
    },
  );

  testWidgets(
    "Given the artifact's menu open from its row in Design pages' Pages on the phone, "
    'when the page is closed, and Copy the address is tapped, '
    'then the menu had stood without its row, and its address is copied.',
    (tester) async {
      await showDesignPages(
        tester,
        siteWeb()..siteTitles[ClaudeArtifact.url] = 'Search flow map',
      );
      await openArtifact(tester);
      await tester.tap(liveUp);
      await letPageSettle(tester);
      await tester.tap(pagesButton);
      await letPageSettle(tester);
      final row = find.byType(LivePageRow);
      final page = tester.widget<LivePageRow>(row).page;
      final live = ProviderScope.containerOf(
        tester.element(row),
      ).read(livePagesProvider.notifier);
      await tester.longPress(row);
      await settle(tester);

      live.close(page.id);
      await deliver(tester);
      await settle(tester);
      final rows = row.evaluate().length;
      final copied = clipboardOf(tester);
      await chooseInSheet(tester, 'Copy the address');

      expect(
        {'rows': rows, 'copied': copied},
        {
          'rows': 0,
          'copied': ['${page.url}'],
        },
      );
    },
  );

  testWidgets("Given harbor's menu open from its row in Projects on the phone, "
      'when harbor is taken out of Ruddr on another device, '
      'then the menu stands, titled harbor, with what it held.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: MadeUp.chats,
      projects: [MadeUp.atlas, MadeUp.harbor, MadeUp.tide],
    );
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: backend);
    await tapAndSettle(tester, viewLink('Projects'));
    await tapAndSettle(tester, footRow('atlas'));
    await tester.longPress(footRow('harbor'));
    await settle(tester);

    backend.projects = [MadeUp.atlas, MadeUp.tide];
    await deliver(tester);
    await settle(tester);

    final menu = find.byType(ProjectMenuPanel);
    int inMenu(String words) =>
        find.descendant(of: menu, matching: find.text(words)).evaluate().length;
    expect(
      (
        rows: footRow('harbor').evaluate().length,
        titled: inMenu('harbor'),
        rename: inMenu('Rename…'),
        colour: inMenu('Colour…'),
      ),
      (rows: 0, titled: 1, rename: 1, colour: 1),
    );
  });

  testWidgets(
    "Given Conflict resolution v2's team of three open from its faces on the phone, "
    'when all three leave its team, '
    'then the sheet still lists the three.',
    (tester) async {
      final backend = PhoneHead.backend(team: 3, doors: const {});
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        clock: drawingClock(PhoneHead.drawnAt),
      );
      openChat(tester, PhoneHead.alone.id);
      await settle(tester);
      await tester.tap(find.byType(TeamButton));
      await settle(tester);

      backend.chats = [PhoneHead.withTeam(0), ...PhoneHead.members.take(3)];
      await deliver(tester);
      await settle(tester);

      expect(
        (
          faces: find.byType(TeamButton).evaluate().length,
          rows: find.byType(StripRow).evaluate().length,
        ),
        (faces: 0, rows: 3),
      );
    },
  );

  group(
    "Given Search's context open from its donut on the phone, at 31k of 600k,",
    () {
      late FakeBackend backend;

      setUp(() {
        final search = CompactionState.searchAtRest(
          tokens: 31200,
          window: 600000,
          ended: DateTime(2026, 11, 6, 15, 20),
          warmUntil: DateTime(2026, 11, 6, 16, 20),
          autoCompact: true,
        );
        backend = FakeBackend(chats: CompactionState.withChat(search));
      });

      Future<void> open(WidgetTester tester) async {
        await openOnPhone(
          tester,
          backend,
          now: DateTime(2026, 11, 6, 15, 21),
          row: 'Search · Larch',
        );
        await tester.tap(find.byType(ContextDonut));
        await settle(tester);
      }

      /// Its agent starts a fresh session, which has no context yet: its donut
      /// goes.
      Future<void> startFresh(WidgetTester tester) async {
        backend.chats = CompactionState.withChat(ChatState.search);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets('when its agent starts a fresh session, which has none yet, '
          'then the sheet stands, still at 31k.', (tester) async {
        await open(tester);

        await startFresh(tester);

        expect(
          (
            donuts: find.byType(ContextDonut).evaluate().length,
            reads: find
                .descendant(
                  of: find.byType(ContextPanel),
                  matching: find.textContaining('31k'),
                )
                .evaluate()
                .isNotEmpty,
          ),
          (donuts: 0, reads: true),
        );
      });

      testWidgets(
        'when its agent starts a fresh session, Retry fix opens over Search, and you go Back, '
        'then the sheet had gone out of sight with Search, and stands over it again.',
        (tester) async {
          await open(tester);

          await startFresh(tester);
          openChat(tester, ChatState.retryFix.id);
          await settle(tester);
          final overIt = find.byType(ContextPanel).evaluate().length;
          await pressBack(tester);
          await settle(tester);

          expect(
            (
              overIt: overIt,
              back: find.byType(ContextPanel).hitTestable().evaluate().length,
            ),
            (overIt: 0, back: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given S318's card open from its block in Sync v2's Next on the phone, "
    'when its coordinator takes S318 out of the order, '
    'then the card stands, still titled by S318.',
    (tester) async {
      final backend = StatePage.backend(state: StatePage.grokItem);
      final title = StatePage.grokAccountUnit.title;
      await openTodayOnPhone(tester, backend);
      await tapAndLetEnd(tester, nextBlockOf(title));

      backend.tellState(StatePage.syncV2.id, StatePage.jitterLanded);
      await deliver(tester);
      await letMotionEnd(tester);

      expect(
        (
          blocks: nextBlockOf(title).evaluate().length,
          card: find
              .descendant(of: find.byType(UnitCard), matching: find.text(title))
              .evaluate()
              .length,
        ),
        (blocks: 0, card: 1),
      );
    },
  );
}
