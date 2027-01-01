import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueGlanceOver;
import 'package:ruddr_flutter/src/shell/live_glance.dart' show LiveGlanceOver;
import 'package:ruddr_flutter/src/shell/news.dart' show chatsOnScreenProvider;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart' show showChat, turnWheel;
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart';
import '../support/glances.dart';
import '../support/issue_beside.dart' show startOnReleaseNotes;
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pages.dart' show FakePageWeb, letPageSettle, siteWeb;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show buttonIn, issueGlance;
import '../support/semantics.dart' show readsSemantics;
import '../support/steps_history.dart' show threadScrollIn;
import '../support/way_back.dart' show desktopShows;
import 'new_page_test.dart' show livePagesIn;
import 'site_clicks_test.dart'
    show glanceBox, glanceButton, offAbout, restOnGlanceEdge;
import 'up_one_level_test.dart' show pressEscape;

// A link in a chat, Shift+clicked, opens at a glance over the chat, which
// stays as you left it under it (live.md, *A Glance*; A808). Every other place
// a link or a door stands in is in glance_places_test.dart.

/// A tide table on the web, harbor's issue #6150 on GitHub, and its PR #212 by
/// the address of an issue, as GitHub numbers the two as one.
final _tables = Uri.parse('https://tides.example/tables');
final _berths = Uri.parse('https://github.com/harbor-dev/harbor/issues/6150');
final _pull = Uri.parse('https://github.com/harbor-dev/harbor/issues/212');

/// The words in Release notes' box.
String _boxSays(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;

void main() {
  readsSemantics();

  group(
    "Given Release notes open on the desktop, its agent's last message linking a tide table, harbor's #6150 and harbor's PR #212 by an issue's address,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = HarborIssues.backend(
          threads: {
            HarborAsk.releaseNotes.id: [
              for (var line = 1; line <= 30; line++)
                AgentMessage(
                  id: 'line$line',
                  at: HarborIssues.ago(Duration(hours: 40 - line)),
                  text: 'Berth $line has its tide.',
                ),
              AgentMessage(
                id: 'links',
                at: HarborIssues.ago(const Duration(hours: 1)),
                text:
                    'See [the tables]($_tables), [the berth path]($_berths) '
                    'and [the pull request]($_pull).',
              ),
            ],
          },
        );
        web = siteWeb();
      });

      Future<void> start(WidgetTester tester) => startOnReleaseNotes(
        tester,
        backend,
        overrides: [pageWebProvider.overrideWithValue(web)],
      );

      testWidgets(
        'when the link to the table is clicked with Shift, '
        'then the table stands at a glance over the chat, and nothing opens beside it (A808).',
        (tester) async {
          await start(tester);

          await shiftClickLink(tester, 'the tables');

          expect(
            (
              glanced: glanced(tester),
              shows: desktopShows(tester),
              tabs: livePagesIn(tester, HarborAsk.releaseNotes.id).join(', '),
            ),
            (
              glanced: '$_tables over the chat area',
              shows: 'Release notes',
              tabs: '',
            ),
          );
        },
      );

      testWidgets(
        'when the link to the table is clicked with Shift, '
        "then the Glance grows from the link, and stands whole inside the chat, under its head (A808).",
        (tester) async {
          await start(tester);
          final link = find.textRange.ofSubstring('the tables');
          final from = tester.getCenter(find.byType(ThreadView));
          final area = tester.getRect(find.byType(ChatArea));

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          final pressed = <Offset>[];
          void heard(PointerEvent event) => pressed.add(event.position);
          tester.binding.pointerRouter.addGlobalRoute(heard);
          await tester.tapOnText(link);
          tester.binding.pointerRouter.removeGlobalRoute(heard);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(glanceBox);
          await letPageSettle(tester);
          final whole = tester.getRect(glanceBox);

          expect(
            (
              fromElsewhere: (pressed.first - from).distance > 1,
              smaller: midway.width < whole.width,
              aboutTheLink: offAbout(midway, whole, pressed.first) < 1,
              inside:
                  area.expandToInclude(whole) == area &&
                  whole.top > area.top + ChatArea.header,
            ),
            (
              fromElsewhere: true,
              smaller: true,
              aboutTheLink: true,
              inside: true,
            ),
          );
        },
      );

      testWidgets("when #6150's link is clicked with Shift, "
          'then the issue itself stands at a glance over the chat (A808).', (
        tester,
      ) async {
        await start(tester);

        await shiftClickLink(tester, 'the berth path');

        expect(
          (glanced: glanced(tester), shows: desktopShows(tester)),
          (glanced: '#6150 over the chat area', shows: 'Release notes'),
        );
      });

      testWidgets("when PR #212's link is clicked with Shift, "
          "then GitHub's page of it stands at a glance over the chat (A808).", (
        tester,
      ) async {
        await start(tester);

        await shiftClickLink(tester, 'the pull request');

        expect(
          (glanced: glanced(tester), shows: desktopShows(tester)),
          (glanced: '$_pull over the chat area', shows: 'Release notes'),
        );
      });
    },
  );

  group(
    'Given Release notes open on the desktop, scrolled up, words in its box, and a tide table its agent linked at a glance over it,',
    () {
      late FakePageWeb web;
      late double stood;

      Future<void> glanceTables(WidgetTester tester) async {
        web = siteWeb();
        await startOnReleaseNotes(
          tester,
          HarborIssues.backend(
            threads: {
              HarborAsk.releaseNotes.id: [
                for (var line = 1; line <= 60; line++)
                  AgentMessage(
                    id: 'line$line',
                    at: HarborIssues.ago(Duration(hours: 80 - line)),
                    text: line == 40
                        ? 'See [the tables]($_tables).'
                        : 'Berth $line has its tide.',
                  ),
              ],
            },
          ),
          overrides: [pageWebProvider.overrideWithValue(web)],
        );
        await tester.enterText(
          find.descendant(
            of: find.byType(Composer),
            matching: find.byType(EditableText),
          ),
          'Half an answer',
        );
        final middle = tester.getCenter(find.byType(ThreadView));
        final link = find.textContaining('the tables', findRichText: true);
        while (link.evaluate().isEmpty ||
            tester.getCenter(link).dy < middle.dy) {
          await turnWheel(tester, middle, -120);
          await settle(tester);
        }
        stood = threadScrollIn(tester).pixels;
        await shiftClickLink(tester, 'the tables');
      }

      testWidgets(
        'when Escape is pressed, '
        'then it closes, its view let go, the chat where it was with the words in its box (A808).',
        (tester) async {
          await glanceTables(tester);
          final glance = web.sites.last;

          await pressEscape(tester);

          expect(
            (
              glanced: glanced(tester),
              letGo: glance.disposed,
              stands: threadScrollIn(tester).pixels == stood,
              box: _boxSays(tester),
            ),
            (glanced: '', letGo: true, stands: true, box: 'Half an answer'),
          );
        },
      );

      testWidgets(
        'when the pointer rests on its edge and its ✕ is clicked, '
        'then it closes, the chat where it was with the words in its box (A808).',
        (tester) async {
          await glanceTables(tester);

          await restOnGlanceEdge(tester);
          await tester.tap(glanceButton(LiveGlanceOver.closeLabel));
          await letPageSettle(tester);

          expect(
            (
              glanced: glanced(tester),
              stands: threadScrollIn(tester).pixels == stood,
              box: _boxSays(tester),
            ),
            (glanced: '', stands: true, box: 'Half an answer'),
          );
        },
      );

      testWidgets(
        'when the dimmed chat is clicked outside it, '
        'then it closes, the chat where it was with the words in its box (A808).',
        (tester) async {
          await glanceTables(tester);

          await tester.tapAt(
            tester.getRect(glanceBox).centerLeft - const Offset(10, 0),
          );
          await letPageSettle(tester);

          expect(
            (
              glanced: glanced(tester),
              stands: threadScrollIn(tester).pixels == stood,
              box: _boxSays(tester),
            ),
            (glanced: '', stands: true, box: 'Half an answer'),
          );
        },
      );

      testWidgets(
        'when the pointer rests on its edge and its Open as a tab is clicked, '
        "then the table is a tab beside the chat, as a click opens it, in the Glance's own view, never loaded again (A808).",
        (tester) async {
          await glanceTables(tester);
          final glance = web.sites.last;

          await restOnGlanceEdge(tester);
          await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
          await letPageSettle(tester);

          expect(
            (
              glanced: glanced(tester),
              shows: desktopShows(tester),
              views: web.sites.length,
              loads: glance.loads.join(', '),
              letGo: glance.disposed,
            ),
            (
              glanced: '',
              shows: '$_tables beside Release notes',
              views: 1,
              loads: '$_tables',
              letGo: false,
            ),
          );
        },
      );

      testWidgets('when its Open as a tab is clicked and Escape is pressed, '
          'then the chat stands alone again (A808).', (tester) async {
        await glanceTables(tester);
        await restOnGlanceEdge(tester);
        await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
        await letPageSettle(tester);

        await pressEscape(tester);

        expect(desktopShows(tester), 'Release notes');
      });

      testWidgets('when Docs pass is turned to and Release notes again, '
          'then neither has it over it, its view let go (A808).', (
        tester,
      ) async {
        await glanceTables(tester);
        final glance = web.sites.last;

        await showChat(tester, MadeUp.docsPass.id);
        await settle(tester);
        final there = glanced(tester);
        await showChat(tester, HarborAsk.releaseNotes.id);
        await settle(tester);

        expect(
          (there: there, back: glanced(tester), letGo: glance.disposed),
          (there: '', back: '', letGo: true),
        );
      });
    },
  );

  group(
    "Given harbor's #6150 at a glance over Release notes, whose agent linked it,",
    () {
      Future<void> glanceBerths(WidgetTester tester) async {
        await startOnReleaseNotes(
          tester,
          HarborIssues.backend(
            threads: {
              HarborAsk.releaseNotes.id: [
                AgentMessage(
                  id: 'links',
                  at: HarborIssues.ago(const Duration(hours: 1)),
                  text: 'It is [the berth path]($_berths).',
                ),
              ],
            },
          ),
          overrides: [pageWebProvider.overrideWithValue(siteWeb())],
        );
        await shiftClickLink(tester, 'the berth path');
      }

      testWidgets('when Escape is pressed, '
          'then it closes, the chat alone (A808).', (tester) async {
        await glanceBerths(tester);

        await pressEscape(tester);

        expect(
          (glanced: glanced(tester), shows: desktopShows(tester)),
          (glanced: '', shows: 'Release notes'),
        );
      });

      testWidgets(
        'when its Open the issue is clicked, '
        'then the issue stands beside the chat, as a click on its link opens it (A808).',
        (tester) async {
          await glanceBerths(tester);

          await tester.tap(buttonIn(issueGlance, IssueGlanceOver.placeLabel));
          await settle(tester);

          expect(
            (glanced: glanced(tester), shows: desktopShows(tester)),
            (glanced: '', shows: '#6150 beside Release notes'),
          );
        },
      );

      testWidgets('when its Open on GitHub is clicked with Shift, '
          "then GitHub's page of it stands at a glance over it (A808).", (
        tester,
      ) async {
        await glanceBerths(tester);

        await shiftClick(
          tester,
          buttonIn(issueGlance, IssueGlanceOver.gitHubLabel),
        );

        expect(glanced(tester), contains('$_berths over the chat area'));
      });

      testWidgets('when Docs pass is turned to, '
          'then it goes with the chat (A808).', (tester) async {
        await glanceBerths(tester);

        await showChat(tester, MadeUp.docsPass.id);
        await settle(tester);

        expect(glanced(tester), '');
      });
    },
  );

  testWidgets(
    'Given Release notes on screen, a tide table its agent linked, '
    'when the link is clicked with Shift, and Escape pressed, '
    "then the chat isn't on screen to be read while the table stands over it, and is again after (A808).",
    (tester) async {
      await startOnReleaseNotes(
        tester,
        HarborIssues.backend(
          threads: {
            HarborAsk.releaseNotes.id: [
              AgentMessage(
                id: 'links',
                at: HarborIssues.ago(const Duration(hours: 1)),
                text: 'See [the tables]($_tables).',
              ),
            ],
          },
        ),
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );
      bool onScreen() => containerOf(
        tester,
      ).read(chatsOnScreenProvider).contains(HarborAsk.releaseNotes.id);

      final before = onScreen();
      await shiftClickLink(tester, 'the tables');
      final under = onScreen();
      await pressEscape(tester);

      expect(
        (before: before, under: under, after: onScreen()),
        (before: true, under: false, after: true),
      );
    },
  );
}
