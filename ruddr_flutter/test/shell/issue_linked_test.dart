import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance;
import 'package:ruddr_flutter/src/model/thread.dart'
    show AgentMessage, YourMessage;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show LinkWay, SiteLink, pageWebProvider;

import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/glances.dart' show glanced;
import '../support/issue_beside.dart';
import '../support/issue_linked.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/semantics.dart' show readsSemantics;
import '../support/way_back.dart' show desktopShows;
import 'new_page_test.dart' show livePagesIn, livePagesOf;
import 'up_one_level_test.dart' show pressEscape;

// A link to an issue of the chat's own project opens the issue beside the chat
// on the desktop (A753; live.md, *A link on a page*), as it opens the issue's
// screen on the phone: from its agent's words, a thread, a decision and a page.
// Any other link is a live page's, and so is one middle-clicked; with Shift, it
// opens at a glance, as the issue it is (A808). A review's files are read in
// review_markdown_links_test.dart.

/// harbor's #6150 on GitHub, and atlas's #12.
final _berths = Uri.parse('https://github.com/harbor-dev/harbor/issues/6150');
final _other = Uri.parse('https://github.com/atlas-dev/atlas/issues/12');

/// Design pages' page beside it, as [view] has it, kestrel on GitHub, where its
/// issue #12 is.
FakeBackend _onKestrel({AgentPageView? view}) =>
    PagesPage.backend(projects: [kestrelOnGitHub], view: view)
      ..tellIssue(kestrelOnGitHub.id, kestrelsTwelve);

/// Clicks the link [words] in what shows, and waits out what it moves.
Future<void> _clickLink(WidgetTester tester, String words) async {
  await tester.tapOnText(find.textRange.ofSubstring(words));
  await letPageOpen(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Release notes open on the desktop, its agent's message linking its project harbor's #6150 and atlas's #12,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend(
          threads: {
            HarborAsk.releaseNotes.id: [
              AgentMessage(
                id: 'm1',
                at: HarborIssues.ago(const Duration(hours: 1)),
                text:
                    'It is [the berth path]($_berths), '
                    'as in [the other repository]($_other).',
              ),
            ],
          },
        ),
      );

      Future<void> start(WidgetTester tester) => startOnReleaseNotes(
        tester,
        backend,
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );

      testWidgets(
        "when #6150's link is clicked, "
        'then the issue stands beside the chat, and no web page opens (A753).',
        (tester) async {
          await start(tester);

          await _clickLink(tester, 'the berth path');

          expect(
            (
              shows: desktopShows(tester),
              pages: livePagesIn(tester, HarborAsk.releaseNotes.id).join(', '),
            ),
            (shows: '#6150 beside Release notes', pages: ''),
          );
        },
      );

      testWidgets("when #6150's link is clicked and ‹ in the issue's bar, "
          'then the chat stands alone again (A753).', (tester) async {
        await start(tester);
        await _clickLink(tester, 'the berth path');

        await clickInIssueBar(tester, 'Back to Release notes');

        expect(desktopShows(tester), 'Release notes');
      });

      testWidgets("when the link to atlas's #12 is clicked, "
          'then it opens as a web page beside the chat (A753).', (
        tester,
      ) async {
        await start(tester);

        await _clickLink(tester, 'the other repository');

        expect(desktopShows(tester), '$_other beside Release notes');
      });
    },
  );

  testWidgets(
    "Given Release notes open on the desktop, your message linking its project harbor's #6150, "
    'when the link is clicked, '
    'then the issue stands beside the chat, as from its agent (A753).',
    (tester) async {
      final backend = HarborIssues.backend(
        threads: {
          HarborAsk.releaseNotes.id: [
            YourMessage(
              id: 'm1',
              at: HarborIssues.ago(const Duration(hours: 1)),
              text: 'Look at [the berth path]($_berths) first.',
            ),
          ],
        },
      );
      await startOnReleaseNotes(
        tester,
        backend,
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );

      await _clickLink(tester, 'the berth path');

      expect(desktopShows(tester), '#6150 beside Release notes');
    },
  );

  testWidgets(
    "Given Release notes' thread The berth path open on the desktop, its agent's reply linking harbor's #6150, "
    'when the link is clicked, '
    'then the issue stands beside the chat (A753).',
    (tester) async {
      final thread = ChatThread(
        id: const ChatThreadId(1),
        chat: HarborAsk.releaseNotes.id,
        number: 1,
        topic: 'The berth path',
        openedAt: HarborIssues.ago(const Duration(hours: 2)),
        replies: 1,
        lastAt: HarborIssues.ago(const Duration(hours: 1)),
        lastByAgent: true,
      );
      final backend = HarborIssues.backend(
        chatThreads: {
          HarborAsk.releaseNotes.id: [thread],
        },
        threadItems: {
          thread.id: [
            AgentMessage(
              id: 'r1',
              at: HarborIssues.ago(const Duration(hours: 1)),
              text: 'It is [the berth issue]($_berths).',
            ),
          ],
        },
      );
      await startOnReleaseNotes(
        tester,
        backend,
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );
      containerOf(tester)
          .read(sidePanelProvider.notifier)
          .openThread(HarborAsk.releaseNotes.id, thread.id, panel: true);
      await settle(tester);
      // Its reply comes as the panel reads it, and rises in.
      await settle(tester);

      await _clickLink(tester, 'the berth issue');

      expect(desktopShows(tester), '#6150 beside Release notes');
    },
  );

  testWidgets(
    "Given Shell P8 open beside Design pages, its context linking its project kestrel's #12, "
    'when the link is clicked, '
    'then the issue stands beside the chat (A753).',
    (tester) async {
      final backend = _onKestrel()
        ..tellView(
          DecisionsPage.p8.id,
          DecisionView(
            version: 1,
            blocks: [
              const DecisionBlock(id: 'q', text: DecisionsPage.p8Question),
              DecisionBlock(
                id: 'ctx',
                text: 'See [the berth issue]($kestrelsIssue).',
              ),
              const DecisionBlock(id: 'A', title: 'Docked'),
              const DecisionBlock(id: 'B', title: 'Its own window'),
            ],
          ),
        );
      await startWithPage(tester, backend, siteWeb());
      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).open(DecisionsPage.p8.id);
      await letPageOpen(tester);

      await _clickLink(tester, 'the berth issue');

      expect(desktopShows(tester), '#12 beside Design pages');
    },
  );

  group(
    'Given the decisions page docked beside Design pages, its project kestrel on GitHub at tide-dev/kestrel,',
    () {
      late FakePageWeb web;

      Future<void> open(WidgetTester tester) async {
        web = siteWeb();
        await startWithPage(tester, _onKestrel(), web);
        await openPageIn(tester);
      }

      testWidgets(
        "when its link to kestrel's #12 is clicked, "
        'then the issue stands beside the chat, and no web page opens (A753).',
        (tester) async {
          await open(tester);

          web.shown.asks(SiteLink(kestrelsIssue, LinkWay.front));
          await letPageSettle(tester);

          expect(
            (
              shows: desktopShows(tester),
              pages: livePagesOf(tester).join(', '),
            ),
            (shows: '#12 beside Design pages', pages: ''),
          );
        },
      );

      testWidgets(
        "when its link to kestrel's #12 is clicked and Escape pressed, "
        'then the page is back where it stood (A753).',
        (tester) async {
          await open(tester);
          web.shown.asks(SiteLink(kestrelsIssue, LinkWay.front));
          await letPageSettle(tester);

          await pressEscape(tester);

          expect(desktopShows(tester), 'Decisions page beside Design pages');
        },
      );

      testWidgets("when its link to atlas's #12 is clicked, "
          'then it opens as a web page beside the chat (A753).', (
        tester,
      ) async {
        await open(tester);

        web.shown.asks(SiteLink(_other, LinkWay.front));
        await letPageSettle(tester);

        expect(desktopShows(tester), '$_other beside Design pages');
      });

      testWidgets(
        "when its link to kestrel's #12 is middle-clicked, "
        'then its web page opens in a tab behind, the page still on screen (A753).',
        (tester) async {
          await open(tester);

          web.shown.asks(SiteLink(kestrelsIssue, LinkWay.behind));
          await letPageSettle(tester);

          expect(
            (
              shows: desktopShows(tester),
              pages: livePagesOf(tester).join(', '),
            ),
            (
              shows: 'Decisions page beside Design pages',
              pages: '$kestrelsIssue',
            ),
          );
        },
      );

      testWidgets(
        "when its link to kestrel's #12 is clicked with Shift, "
        'then the issue itself stands at a glance over the side panel, the page under it (A808).',
        (tester) async {
          await open(tester);

          web.shown.asks(SiteLink(kestrelsIssue, LinkWay.glance));
          await letPageOpen(tester);

          expect(
            (glanced: glanced(tester), shows: desktopShows(tester)),
            (
              glanced: '#12 over the side panel',
              shows: 'Decisions page beside Design pages',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given your note's thread open on the decisions page beside Design pages, its agent's reply linking its project kestrel's #12, "
    'when the link is clicked, '
    'then the issue stands beside the chat (A753).',
    (tester) async {
      final backend = _onKestrel(
        view: AgentPageView(
          page: PagesPage.id,
          version: 1,
          file: PagesPage.file,
          thread: [
            PagesPage.note,
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 6, 14, 3),
              id: 'n2',
              note: 'n1',
              words: 'It is [the berth issue]($kestrelsIssue).',
            ),
          ],
        ),
      );
      await startWithPage(tester, backend, siteWeb());
      await openPageIn(tester, shows: const PageNoteShows('n1'));

      await _clickLink(tester, 'the berth issue');

      expect(desktopShows(tester), '#12 beside Design pages');
    },
  );

  testWidgets(
    "Given harbor's #6021 beside Release notes, its post by quayside linking harbor's #6150, "
    'when the link is clicked and ‹ in the bar of the issue it opens, '
    'then #6021 stands there again (A770).',
    (tester) async {
      final backend =
          backendGiven(HarborIssues.cliFlag, worksOn: HarborAsk.releaseNotes.id)
            ..tellIssue(
              MadeUp.harbor.id,
              IssueGlance(
                number: HarborIssues.cliFlag.number,
                title: HarborIssues.cliFlag.title,
                url: 'https://github.com/harbor-dev/harbor/issues/6021',
                post: IssueComment(
                  id: 6021,
                  login: 'quayside',
                  at: HarborIssues.ago(const Duration(hours: 5)),
                  body: 'See [the berth issue]($_berths) first.',
                ),
                login: 'quayside',
                chat: HarborAsk.releaseNotes.id,
              ),
            );
      await startOnReleaseNotes(
        tester,
        backend,
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );
      await clickOpenIssue(tester);

      await _clickLink(tester, 'the berth issue');

      final opened = desktopShows(tester);
      await clickInIssueBar(tester, 'Back to #6021');

      expect(
        (opened: opened, back: desktopShows(tester)),
        (
          opened: '#6150 beside Release notes',
          back: '#6021 beside Release notes',
        ),
      );
    },
  );
}
