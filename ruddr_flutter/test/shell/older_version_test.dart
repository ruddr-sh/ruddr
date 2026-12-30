import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/pause_all.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';

// Agents on an older Claude Code or Codex, in the window (A128; agents.md,
// *Onto a new Claude Code or Codex*): the panel Pause all opens lists them
// by program after the part it opened at, each with the version it runs
// and that it updates with its next message, with Update all now; the status bar
// says nothing of them, and Pause all pulls as it does without them.

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// [chats], each agent [versions] names on the version it gives.
List<Chat> withVersions(List<Chat> chats, Map<ChatId, AgentVersion> versions) =>
    [
      for (final chat in chats)
        if (versions[chat.id] case final version?)
          chat.copyWith(agentVersion: version)
        else
          chat,
    ];

/// [chat]'s agent at capacity since 14:30, its next try at [next].
void atCapacity(FakeBackend backend, ChatId chat, DateTime next) =>
    backend.endsShort(
      chat,
      Interruption(
        cause: InterruptionCause.capacity,
        since: at(14, 30),
        nextTryAt: next,
      ),
    );

/// Finds [text] on Pause all's panel.
Finder inPanel(String text) =>
    find.descendant(of: pausingSheet, matching: find.text(text));

/// The button of the open panel that reads [label].
Finder panelButton(String label) => find.descendant(
  of: pausingSheet,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// Shows the window at the drawing's size on [backend], and clicks the
/// status bar's count of the interrupted, [count], opening the panel.
Future<void> openAtInterrupted(
  WidgetTester tester,
  FakeBackend backend,
  String count,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await deliver(tester);
  await tester.tap(barSays(count), kind: PointerDeviceKind.mouse);
  await opens(tester);
}

void main() {
  group('Given Design pages at capacity, its next try at 14:36, Search on Claude Code 2.1.300 with 2.1.330 installed, '
      'and its implementer on Codex 0.168.0 with 0.169.0 installed,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: withVersions(TeamState.atRest, {
          ChatState.search.id: const AgentVersion(
            runs: '2.1.300',
            newer: '2.1.330',
          ),
          TeamState.implementer.id: const AgentVersion(
            runs: '0.168.0',
            newer: '0.169.0',
          ),
        }),
        projects: Projects.all,
      );
      atCapacity(backend, ChatState.designPages.id, at(14, 36));
    });

    testWidgets(
      "when the bar's count is clicked, "
      'then the panel lists Search and its implementer after the interrupted, each with its version, updating with its next message.',
      (tester) async {
        await openAtInterrupted(
          tester,
          backend,
          '1 interrupted · next try 14:36',
        );

        expect(sheetRows(tester), [
          'Design pages · kestrel | trying again at 14:36',
          'Search · Larch | 2.1.300 · updates with its next message',
          'implementer · Larch | 0.168.0 · updates with its next message',
        ]);
      },
    );

    testWidgets(
      "when the bar's count is clicked, "
      'then its part on an older version says how many, and that each moves to the version installed with its next message (the owner, 2026-12-25).',
      (tester) async {
        await openAtInterrupted(
          tester,
          backend,
          '1 interrupted · next try 14:36',
        );

        expect(
          inPanel(
            '2 agents in 1 chat. Each moves to the version installed with '
            'its next message.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when the bar's count is clicked, "
      'then Claude Code, with 2.1.330 installed, heads Search, and Codex, with 0.169.0 installed, the implementer under it.',
      (tester) async {
        await openAtInterrupted(
          tester,
          backend,
          '1 interrupted · next try 14:36',
        );

        double top(String text) => tester.getTopLeft(inPanel(text)).dy;
        // A note stands on its head's line, its middle within the head's.
        bool beside(String head, String note) {
          final line = tester.getRect(inPanel(head));
          final middle = tester.getCenter(inPanel(note)).dy;
          return middle > line.top && middle < line.bottom;
        }

        double rowTop(String name) => tester
            .getTopLeft(
              find.ancestor(
                of: inPanel(name),
                matching: find.byType(PausingRow),
              ),
            )
            .dy;
        expect(
          (
            claude: beside('Claude Code', '2.1.330 installed'),
            codex: beside('Codex', '0.169.0 installed'),
            order:
                top('Claude Code') <
                    rowTop('2.1.300 · updates with its next message') &&
                rowTop('2.1.300 · updates with its next message') <
                    top('Codex') &&
                top('Codex') <
                    rowTop('0.168.0 · updates with its next message'),
          ),
          (claude: true, codex: true, order: true),
        );
      },
    );

    testWidgets(
      "when the bar's count is clicked, "
      "then 2.1.330 installed, at Claude Code's end, is as large as what Search's row ends in (the owner, 2026-12-24).",
      (tester) async {
        await openAtInterrupted(
          tester,
          backend,
          '1 interrupted · next try 14:36',
        );

        double? sizeOf(String text) => tester
            .renderObject<RenderParagraph>(
              find.descendant(
                of: inPanel(text),
                matching: find.byType(RichText),
              ),
            )
            .text
            .style
            ?.fontSize;
        expect(
          sizeOf('2.1.330 installed'),
          sizeOf('2.1.300 · updates with its next message'),
        );
      },
    );

    testWidgets(
      "when the bar's count is clicked, and the panel's Update all now, "
      'then Ruddr updates them all now.',
      (tester) async {
        await openAtInterrupted(
          tester,
          backend,
          '1 interrupted · next try 14:36',
        );

        await tester.tap(
          panelButton('Update all now'),
          kind: PointerDeviceKind.mouse,
        );
        await deliver(tester);

        expect(backend.updateAlls, 1);
      },
    );

    testWidgets(
      "when the bar's count is clicked, and the panel's Update all now moves both, "
      'then the panel lists the interrupted alone.',
      (tester) async {
        await openAtInterrupted(
          tester,
          backend,
          '1 interrupted · next try 14:36',
        );

        await tester.tap(
          panelButton('Update all now'),
          kind: PointerDeviceKind.mouse,
        );
        await deliver(tester);

        expect(sheetRows(tester), [
          'Design pages · kestrel | trying again at 14:36',
        ]);
      },
    );
  });

  testWidgets(
    'Given Design pages at capacity, its next try at 14:36, and Search and Home on Claude Code 2.1.300 with 2.1.330 installed, '
    "when the bar's count is clicked, "
    "then Claude Code stands as far over Search's row as Search's stands over Home's (the owner, 2026-12-24).",
    (tester) async {
      const older = AgentVersion(runs: '2.1.300', newer: '2.1.330');
      final backend = FakeBackend(
        chats: withVersions(TeamState.atRest, {
          ChatState.search.id: older,
          ChatState.home.id: older,
        }),
        projects: Projects.all,
      );
      atCapacity(backend, ChatState.designPages.id, at(14, 36));

      await openAtInterrupted(
        tester,
        backend,
        '1 interrupted · next try 14:36',
      );

      final head = tester.getRect(inPanel('Claude Code'));
      final [search, home] = [
        for (final version
            in find
                .descendant(
                  of: pausingSheet,
                  matching: find.text(
                    '2.1.300 · updates with its next message',
                  ),
                )
                .evaluate())
          tester.getRect(
            find.ancestor(
              of: find.byElementPredicate((each) => each == version),
              matching: find.byType(PausingRow),
            ),
          ),
      ];
      expect(search.top - head.bottom, home.top - search.bottom);
    },
  );

  testWidgets(
    'Given Design pages at capacity, its next try at 14:36, '
    "and Search's move to Claude Code 2.1.330 failed, "
    "when the bar's count is clicked, "
    'then the panel lists Design pages alone, with no part on an older version.',
    (tester) async {
      final backend = FakeBackend(
        chats: withVersions(TeamState.atRest, {
          ChatState.search.id: const AgentVersion(
            runs: '2.1.300',
            newer: '2.1.330',
            moveFailure: "Claude Code didn't start",
          ),
        }),
        projects: Projects.all,
      );
      atCapacity(backend, ChatState.designPages.id, at(14, 36));

      await openAtInterrupted(
        tester,
        backend,
        '1 interrupted · next try 14:36',
      );

      expect(sheetRows(tester), [
        'Design pages · kestrel | trying again at 14:36',
      ]);
      expect(inPanel('On an older version'), findsNothing);
    },
  );

  testWidgets(
    'Given every agent running, five at work, the prototyper on Claude Code 2.1.300 with 2.1.330 installed, '
    'when Pause all is held its whole second, '
    'then its sheet lists the prototyper again after Pausing all, with its version, updating with its next message.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showPauseAll(
        tester,
        withVersions(PauseAllPage.running, {
          TeamState.prototyper.id: const AgentVersion(
            runs: '2.1.300',
            newer: '2.1.330',
          ),
        }),
      );

      await pullHold(tester, holdButton('Pause all'));

      expect(
        (
          last: sheetRows(tester).last,
          below:
              tester.getTopLeft(inPanel('Pausing all')).dy <
              tester.getTopLeft(inPanel('On an older version')).dy,
        ),
        (
          last: 'prototyper · Larch | 2.1.300 · updates with its next message',
          below: true,
        ),
      );
    },
  );

  group(
    'Given every agent at rest, Search on Claude Code 2.1.300 with 2.1.330 installed,',
    () {
      late List<Chat> chats;

      setUp(() {
        chats = withVersions(PauseAllPage.atRest, {
          ChatState.search.id: const AgentVersion(
            runs: '2.1.300',
            newer: '2.1.330',
          ),
        });
      });

      testWidgets('when the window shows, '
          'then the status bar says nothing of an older version.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);

        await showPauseAll(tester, chats);

        expect(
          find.descendant(
            of: find.byType(StatusBar),
            matching: find.textContaining(
              RegExp(r'older|update|2\.1\.', caseSensitive: false),
            ),
          ),
          findsNothing,
        );
      });

      testWidgets('when Pause all is held its whole second, '
          "then Pause all is pulled, each turn's end awaited.", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = await showPauseAll(tester, chats);

        await pullHold(tester, holdButton('Pause all'));

        expect(backend.pauseAlls, [false]);
      });

      testWidgets('when Pause all is held its whole second, '
          'then no panel opens, as no turn is waited for.', (tester) async {
        setDesktopDrawingSize(tester);
        await showPauseAll(tester, chats);

        await pullHold(tester, holdButton('Pause all'));

        expect(pausingSheet, findsNothing);
      });
    },
  );
}
