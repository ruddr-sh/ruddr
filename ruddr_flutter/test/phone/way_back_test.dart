import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart'
    show DecisionBlock, DecisionView;
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionChip;
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/team.dart' show StripRow;
import 'package:ruddr_flutter/src/widgets/head_link.dart';

import '../support/app.dart';
import '../support/chat_menu.dart' show overviewRowOf;
import '../support/decision_fixtures.dart';
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/fixtures.dart';
import '../support/named_files.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/semantics.dart';
import '../support/way_back.dart';
import '../support/work_fixtures.dart';
import '../shell/project_code_test.dart' show workName;
import 'decision_passing_test.dart' show openFromNotification;
import 'team_test.dart' show openTeamSheet;

// Every way to open something on the phone, a test each, and where Android's
// Back takes you from it, pressed until Home (navigation.md, *One history
// holds where you came from*; A520). The desktop's are in
// test/shell/way_back_test.dart.

/// Shows Design pages' chat over Home on [backend], and taps Open decision
/// on P13's card in it.
Future<void> openP13FromItsCard(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await showHome(tester, backend);
  await showChat(tester, DecisionsPage.designPages.id);
  await tapAndSettle(tester, find.text('Open decision'));
}

/// Swipes to A on the decision that shows and taps its Answer, and waits out
/// what that moves.
Future<void> answerA(WidgetTester tester) async {
  await swipeToOption(tester, pages: 1);
  await tapAndSettle(tester, answerButton);
}

/// Shows Design pages' chat over Home on [backend], taps its Decisions, and
/// then [code]'s row in them.
Future<void> pickFromDecisions(
  WidgetTester tester,
  FakeBackend backend,
  String code,
) async {
  await showHome(tester, backend);
  await showChat(tester, DecisionsPage.designPages.id);
  await goThrough(tester, PanelKind.decisions);
  await tapAndSettle(
    tester,
    find.descendant(of: find.byType(ChatDecisions), matching: find.text(code)),
  );
}

/// Shows kestrel's Decisions over Home on [backend], and taps [code]'s row.
Future<void> pickInKestrel(
  WidgetTester tester,
  FakeBackend backend,
  String code,
) async {
  await showHome(tester, backend);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);
  await tapAndSettle(
    tester,
    find.descendant(
      of: find.byType(ProjectDecisions),
      matching: find.text(code),
    ),
  );
}

void main() {
  readsSemantics();

  testWidgets("Given P13's card in Design pages' chat, "
      'when its Open decision is tapped and Back pressed until Home, '
      'then you go back to the chat first.', (tester) async {
    await openP13FromItsCard(
      tester,
      PhoneDecisionPage.backend(
        threads: {
          DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
        },
      ),
    );

    final way = await backToHome(tester);

    expect(way, ['P13', 'Design pages', 'Home']);
  });

  testWidgets("Given Design pages' Decisions listed over its chat, "
      'when P13 is picked there and Back pressed until Home, '
      'then you go back to the list, then the chat.', (tester) async {
    await pickFromDecisions(tester, PhoneDecisionPage.backend(), 'P13');

    final way = await backToHome(tester);

    expect(way, ['P13', "Design pages' Decisions", 'Design pages', 'Home']);
  });

  testWidgets("Given kestrel's Decisions, "
      'when P13 is picked there and Back pressed until Home, '
      'then you go back to the view first.', (tester) async {
    await pickInKestrel(tester, PhoneDecisionPage.backend(), 'P13');

    final way = await backToHome(tester);

    expect(way, ['P13', "kestrel's Decisions", 'Home']);
  });

  testWidgets("Given Home, "
      "when P13's notification is tapped and Back pressed until Home, "
      "then you go back to P13's chat first.", (tester) async {
    await openFromNotification(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );

    final way = await backToHome(tester);

    expect(way, ['P13', 'Design pages', 'Home']);
  });

  testWidgets("Given P8 open from kestrel's Decisions, "
      'when its title is tapped, where it was asked, and Back pressed until Home, '
      'then you go back to P8 first, then the view.', (tester) async {
    await pickInKestrel(tester, DecisionsPage.backend(), 'P8');
    await tapAndSettle(
      tester,
      find.byWidgetPredicate(
        (widget) => widget is HeadLink && widget.label == 'Where it was asked',
      ),
    );

    final way = await backToHome(tester);

    expect(way, ['Design pages', 'P8', "kestrel's Decisions", 'Home']);
  });

  testWidgets(
    "Given kestrel's Decisions, P9 there a question of Design pages' page, "
    'when P9 is picked and Back pressed until Home, '
    "then you go back to the page's threads, the page, then the view.",
    (tester) async {
      await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ProjectDecisions),
          matching: find.text(PagesPage.p9Question),
        ),
      );
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, [
        'P9 on Decisions page',
        "Decisions page's threads",
        'Decisions page',
        "kestrel's Decisions",
        'Home',
      ]);
    },
  );

  testWidgets(
    "Given the decisions page's card in Design pages' chat, P9 waiting on you on it, "
    'when its Open page is tapped and Back pressed until Home, '
    "then you go back to the page's threads, the page, then the chat.",
    (tester) async {
      await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, [
        'P9 on Decisions page',
        "Decisions page's threads",
        'Decisions page',
        'Design pages',
        'Home',
      ]);
    },
  );

  testWidgets("Given Design pages' Pages listed over its chat, "
      'when Where things stand is picked there and Back pressed until Home, '
      'then you go back to the list, then the chat.', (tester) async {
    await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
    await showChat(tester, PagesPage.chat.id);
    await openPages(tester);
    await tester.tap(
      find.descendant(
        of: pagesList,
        matching: find.textContaining('Where things stand · '),
      ),
    );
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, [
      'Where things stand',
      "Design pages' Pages",
      'Design pages',
      'Home',
    ]);
  });

  testWidgets("Given kestrel's Pages, "
      'when Where things stand is picked there and Back pressed until Home, '
      'then you go back to the view first.', (tester) async {
    await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
    await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
    await letPageSettle(tester);
    await tester.tap(
      find.descendant(
        of: pagesList,
        matching: find.textContaining('Where things stand · '),
      ),
    );
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, ['Where things stand', "kestrel's Pages", 'Home']);
  });

  testWidgets("Given kestrel's Code, "
      "when Design pages' work is tapped and Back pressed until Home, "
      'then you go back to Code first.', (tester) async {
    await startOnKestrelPhone(tester, CodeWork.backend());
    await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
    await letPageSettle(tester);
    await tester.tap(workName('Design pages'));
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, ['a review', "kestrel's Code", 'Home']);
  });

  testWidgets("Given an answer of Design pages' that names gateway.dart, "
      'when gateway.dart is tapped and Back pressed until Home, '
      'then you go back to the chat, with no Code under the file.', (
    tester,
  ) async {
    await startOnKestrelPhone(tester, NamedFilesPage.backend());
    await showChat(tester, NamedFilesPage.chat);
    await letPageSettle(tester);
    await clickFileChip(tester, 'gateway.dart');
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, [CodeFiles.gateway, 'Design pages', 'Home']);
  });

  testWidgets(
    "Given P8 picked from Design pages' Decisions, its words naming gateway.dart, "
    'when gateway.dart is tapped and Back pressed until Home, '
    'then you go back to P8 first, then the list, then the chat.',
    (tester) async {
      await pickFromDecisions(
        tester,
        NamedFilesPage.backend(
          items: const [],
          decisions: [DecisionsPage.p8],
          views: {
            DecisionsPage.p8.id: DecisionView(
              version: 1,
              blocks: const [
                DecisionBlock(id: 'q', text: 'Where do captures open?'),
                DecisionBlock(id: 'ctx', text: 'See `gateway.dart`.'),
                DecisionBlock(id: 'A', title: 'Docked', text: 'In the panel.'),
              ],
            ),
          },
        ),
        'P8',
      );
      await clickFileChip(tester, 'gateway.dart');
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, [
        CodeFiles.gateway,
        'P8',
        "Design pages' Decisions",
        'Design pages',
        'Home',
      ]);
    },
  );

  testWidgets("Given Larch's Overview, The week's posts among its routines, "
      'when that routine is tapped and Back pressed until Home, '
      'then you go back to its chat, then the Overview.', (tester) async {
    await startPhoneOnOverview(
      tester,
      RoutinesPage.backend(),
      project: Projects.larch.id,
      at: RoutinesPage.drawnAt,
    );
    await tester.tap(overviewRoutine("The week's posts"));
    await letRoutines(tester);

    final way = await backToHome(tester);

    expect(way, ["The week's posts", 'Marketing', "Larch's Overview", 'Home']);
  });

  testWidgets("Given a link in Design pages' chat, "
      'when it is tapped and Back pressed until Home, '
      'then you go back to the chat first.', (tester) async {
    await startPhoneWithPage(tester, KestrelPages.backend(), siteWeb());
    await showChat(tester, PagesPage.chat.id);
    await openLink(tester, Uri.parse('https://example.com/a'));

    final way = await backToHome(tester);

    expect(way, ['https://example.com/a', 'Design pages', 'Home']);
  });

  testWidgets("Given a review's card in Design pages' chat, "
      'when its Open review is tapped and Back pressed until Home, '
      'then you go back to the chat first.', (tester) async {
    await startPhoneWithPage(tester, ReviewPage.backend(), FakePageWeb());
    await showChat(tester, ReviewPage.chat.id);
    await tapAndSettle(tester, find.text('Open review'));

    final way = await backToHome(tester);

    expect(way, ['a review', 'Design pages', 'Home']);
  });

  testWidgets("Given Marketing's routines listed over its chat, "
      "when The week's posts is picked there and Back pressed until Home, "
      'then you go back to the list, then the chat.', (tester) async {
    await startPhoneOnRoutines(
      tester,
      RoutinesPage.backend(),
      chat: RoutinesPage.marketing.id,
      at: RoutinesPage.drawnAt,
    );
    await openRoutines(tester);
    await clickRoutines(
      tester,
      find.descendant(
        of: routinesList,
        matching: find.text("The week's posts"),
      ),
    );

    final way = await backToHome(tester);

    expect(way, [
      "The week's posts",
      "Marketing's routines",
      'Marketing',
      'Home',
    ]);
  });

  testWidgets(
    "Given The week's posts open in its sheet over Marketing's chat, its instructions naming tide.dart, "
    'when tide.dart is tapped and Back pressed until Home, '
    'then you go back to the routine first, then the chat.',
    (tester) async {
      final chat = RoutinesPage.marketing.id;
      final backend =
          FakeBackend(
              chats: [RoutinesPage.marketing],
              projects: Projects.all,
              routines: [
                Routine(
                  id: RoutinesPage.posts.id,
                  chat: chat,
                  name: RoutinesPage.posts.name,
                  instructions: 'Read `tide.dart`, then write the posts.',
                  runs: RoutinesPage.posts.runs,
                ),
              ],
            )
            ..filesNamedIn[chat] = {
              'tide.dart': NamedFile([NamedFilesPage.file('lib/tide.dart')]),
            };
      await startPhoneOnRoutines(tester, backend, chat: chat);
      await openRoutines(tester);
      await clickFileChip(tester, 'tide.dart');
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['lib/tide.dart', "The week's posts", 'Marketing', 'Home']);
    },
  );

  testWidgets("Given Larch's Overview, "
      "when Search's row is tapped and Back pressed until Home, "
      'then you go back to the Overview first.', (tester) async {
    await startPhoneOnOverview(
      tester,
      FakeBackend(chats: ChatState.chats),
      project: Projects.larch.id,
    );
    await tester.tap(overviewRowOf('Search'));
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, ['Search', "Larch's Overview", 'Home']);
  });

  testWidgets("Given Search's chat, its agent's reply naming @Retry fix, "
      "when Retry fix's chip is tapped and Back pressed until Home, "
      'then you go back to Search first.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.search.id: [
            AgentMessage(
              id: 'names-retry-fix',
              at: DateTime(2026, 11, 6, 14, 30),
              text: '@Retry fix has one waiting for your OK.',
            ),
          ],
        },
      ),
    );
    await showChat(tester, ChatState.search.id);
    await tester.tap(find.byType(MentionChip));
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, ['Retry fix', 'Search', 'Home']);
  });

  testWidgets("Given Search's team sheet open over its chat, "
      "when the reviewer's row is tapped and Back pressed until Home, "
      'then you go back to Search first.', (tester) async {
    setPhoneDrawingSize(tester);
    await openTeamSheet(tester, row: 'Search · Larch', chats: TeamState.atRest);
    await tester.tap(find.widgetWithText(StripRow, 'reviewer'));
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, ['reviewer', 'Search', 'Home']);
  });

  group(
    "Given P13, then P10 and then P8 waiting on you in Design pages, P13's card in its chat,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            ...PhoneDecisionPage.p13Alone,
            DecisionsPage.p10.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
            DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 14, 45)),
          ],
          threads: {
            DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
          },
        ),
      );

      testWidgets(
        'when P13 is opened from its card, A answered and Back pressed until Home, '
        'then you go back from P8 to the chat.',
        (tester) async {
          await openP13FromItsCard(tester, backend);
          await answerA(tester);

          final way = await backToHome(tester);

          expect(way, ['P8', 'Design pages', 'Home']);
        },
      );

      testWidgets(
        'when P13 is picked from Decisions, A answered and Back pressed until Home, '
        'then you go back from P8 to the list, then the chat.',
        (tester) async {
          await pickFromDecisions(tester, backend, 'P13');
          await answerA(tester);

          final way = await backToHome(tester);

          expect(way, [
            'P8',
            "Design pages' Decisions",
            'Design pages',
            'Home',
          ]);
        },
      );

      testWidgets(
        'when P13 is picked from Decisions and A answered three times, the last with none left, '
        'then you are back in the list.',
        (tester) async {
          await pickFromDecisions(tester, backend, 'P13');

          await answerA(tester);
          await answerA(tester);
          await answerA(tester);

          expect(phoneShows(tester), "Design pages' Decisions");
        },
      );

      testWidgets(
        'when P8 is picked from Decisions and A answered, the others having come before it, '
        'then you are back in the list (L151).',
        (tester) async {
          await pickFromDecisions(tester, backend, 'P8');

          await answerA(tester);

          expect(phoneShows(tester), "Design pages' Decisions");
        },
      );

      testWidgets("when P8 is picked in kestrel's Decisions and A answered, "
          'then P10 shows, though it came before (L151).', (tester) async {
        await pickInKestrel(tester, backend, 'P8');

        await answerA(tester);

        expect(phoneShows(tester), 'P10');
      });
    },
  );
}
