import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/context_donut.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import 'chat_acts_test.dart' show letAnswer, loseAndWait;
import 'compaction_test.dart'
    show compactNow, inPopover, openAt, openDonut, withSearch;
import 'live_line_test.dart' show lineReads, lineStop, onLine, onLineSaying;

// Stop, Compact now and New terminal show from the frame you press them
// (A519), as every act on a chat does (chat_acts_test.dart): the live line
// says Stopping…, the donut that a compaction is asked, and the terminals'
// panel that one starts, until the server tells what came of it; its refusal
// takes them back, with why in the chat's toast.

/// What the donut beside Send draws beside its figure: its ring, the
/// compaction's glyph, or both as one takes the other's place; never what its
/// card draws over it.
({int ring, int glyph}) donutShows() {
  int drawn(bool Function(Widget widget) matching) => find
      .descendant(
        of: find.byType(ContextDonut),
        matching: find.byElementPredicate(
          (element) =>
              matching(element.widget) &&
              element.findAncestorWidgetOfExactType<ContextPanel>() == null,
        ),
      )
      .evaluate()
      .length;
  return (
    ring: drawn((widget) => widget is Donut),
    glyph: drawn((widget) => widget is Glyph && widget.data == Glyphs.compact),
  );
}

/// The words under the face in the side panel, where one shows.
List<String?> panelFaceSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.descendant(
        of: find.byType(SidePanelView),
        matching: find.byType(OnItsWayFace),
      ),
      matching: find.byType(Text),
    ),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

/// Clicks Compact now in the open donut's card, and draws the frame after.
Future<void> pressCompactNow(WidgetTester tester) async {
  await tester.tap(compactNow);
  await tester.pump();
}

/// Presses Ctrl+Shift+`, which starts a terminal, and draws the frame after.
Future<void> pressNewTerminal(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.backquote, ctrl: true, shift: true);
  await tester.pump();
}

void main() {
  readsSemantics();

  group(
    'Given Design pages open, its agent drawing the Projects view since 14:30:54, six seconds before the drawing, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() {
        backend = FakeBackend(
          chats: [
            for (final chat in ChatState.chats)
              chat.id == ChatState.designPages.id
                  ? chat.copyWith(
                      status: 'Drawing the Projects view',
                      since: DateTime(2026, 11, 6, 14, 30, 54),
                      turnSince: DateTime(2026, 11, 6, 14, 30, 54),
                    )
                  : chat,
          ],
          threads: {
            ChatState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 20),
                text: 'Draw the Projects view.',
              ),
            ],
          },
        );
      });

      Future<void> open(WidgetTester tester) async {
        held = holdChatActs(backend);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
      }

      testWidgets(
        'when Stop is clicked, '
        'then in the frame after, the live line says Stopping…, its time counting on.',
        (tester) async {
          await open(tester);

          await tester.tap(lineStop);
          await tester.pump();

          expect(lineReads(tester), ['Stopping…', '6 s']);
        },
      );

      testWidgets('when Stop is clicked and the server stops the turn, '
          'then its live line goes with it.', (tester) async {
        await open(tester);
        await tester.tap(lineStop);

        await letAnswer(tester, held);

        expect(
          (
            stopping: onLine('Stopping…').evaluate().length,
            stop: lineStop.evaluate().length,
          ),
          (stopping: 0, stop: 0),
        );
      });

      testWidgets(
        'when Stop is clicked and the server refuses it, '
        "then the live line says its step again, and the chat's toast says why.",
        (tester) async {
          backend.chatActRefusal = const Refused('A dialog is open.');
          await open(tester);
          await tester.tap(lineStop);

          held.complete();
          await deliver(tester);
          final failure = tester.takeException();
          await tester.pump(motionLimit);

          expect(
            (
              refused: failure is Refused,
              line: lineReads(tester).first,
              why: inMenuToast(
                find.text('A dialog is open.'),
              ).evaluate().length,
            ),
            (refused: true, line: 'Drawing the Projects view…', why: 1),
          );
        },
      );

      testWidgets('when Stop is clicked twice before the server answers, '
          'then its stop key is pressed once.', (tester) async {
        await open(tester);

        await tester.tap(lineStop);
        await tester.pump();
        await tester.tap(lineStop);
        await tester.pump();

        expect(backend.interrupted, [ChatState.designPages.id]);
      });

      testWidgets(
        'when Stop is clicked, the connection drops before the server answers, and the server, back, tells the turn goes on, '
        'then the live line says its step again, its stop key not pressed again.',
        (tester) async {
          await open(tester);
          await tester.tap(lineStop);
          await loseAndWait(tester, held);
          final lost = (tester.takeException(), lineReads(tester).first);

          backend.relist(backend.chats);
          await deliver(tester);

          expect(
            (
              lost: lost.$1 is StateError,
              meanwhile: lost.$2,
              now: lineReads(tester).first,
              pressed: backend.interrupted.length,
            ),
            (
              lost: true,
              meanwhile: 'Stopping…',
              now: 'Drawing the Projects view…',
              pressed: 1,
            ),
          );
        },
      );
    },
  );

  group(
    'Given Search at rest at 142k of its 600k window at 15:21, the server holding what you do to a chat,',
    () {
      final search = CompactionState.searchAtRest(
        tokens: 142000,
        window: 600000,
        ended: DateTime(2026, 11, 6, 15, 20),
        warmUntil: DateTime(2026, 11, 6, 16, 20),
        autoCompact: true,
      );
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() => backend = withSearch(search, TeamState.searchThread));

      Future<void> open(WidgetTester tester) async {
        held = holdChatActs(backend);
        await openAt(
          tester,
          backend,
          now: DateTime(2026, 11, 6, 15, 21),
          chat: search.id,
        );
        await openDonut(tester);
      }

      testWidgets(
        'when Compact now is clicked in its donut, '
        'then in the frame after, the live line says it compacts its 142k, and once it moves, the donut has the glyph in the place of its ring.',
        (tester) async {
          await open(tester);

          await pressCompactNow(tester);
          final line = onLineSaying('Compacting 142k').evaluate().length;
          await tester.pump(motionLimit);

          expect(
            (line: line, donut: donutShows()),
            (line: 1, donut: (ring: 0, glyph: 1)),
          );
        },
      );

      testWidgets(
        "when Compact now is clicked in its donut, "
        "then the glyph fades in as the ring fades out, within motion.md's limit.",
        (tester) async {
          await open(tester);

          await pressCompactNow(tester);
          final frames = await eachFrame(tester, motionLimit, donutShows);

          expect(frames.first, (ring: 1, glyph: 1));
          expect(frames.last, (ring: 0, glyph: 1));
        },
      );

      testWidgets(
        'when Compact now is clicked in its donut, and the server takes it, compacts Search to 31k, and says so, '
        'then the live line says nothing of it, and the donut has its ring again, at 31k.',
        (tester) async {
          await open(tester);
          await pressCompactNow(tester);
          await letAnswer(tester, held);
          backend.chats = CompactionState.withChat(
            search.copyWith(compactingSince: DateTime(2026, 11, 6, 15, 21)),
          );
          await deliver(tester);

          backend.chats = CompactionState.withChat(CompactionState.search);
          await deliver(tester);
          await settle(tester);

          expect(
            (
              line: find.textContaining('Compacting').evaluate().length,
              donut: donutShows(),
              tokens: find
                  .descendant(
                    of: find.byType(ContextDonut),
                    matching: find.text('31k'),
                  )
                  .evaluate()
                  .length,
            ),
            (line: 0, donut: (ring: 1, glyph: 0), tokens: 1),
          );
        },
      );

      testWidgets(
        'when Compact now is clicked in its donut and the server refuses it, '
        "then the donut has its ring again, and the chat's toast says why.",
        (tester) async {
          backend.chatActRefusal = const Refused('Its terminal is gone.');
          await open(tester);
          await pressCompactNow(tester);

          held.complete();
          await deliver(tester);
          final failure = tester.takeException();
          await tester.pump(motionLimit);

          expect(
            (
              refused: failure is Refused,
              donut: donutShows(),
              line: find.textContaining('Compacting').evaluate().length,
              why: inMenuToast(
                find.text('Its terminal is gone.'),
              ).evaluate().length,
            ),
            (refused: true, donut: (ring: 1, glyph: 0), line: 0, why: 1),
          );
        },
      );

      testWidgets(
        'when Compact now is clicked in its donut, the connection drops before the server answers, and the server, back, tells no compaction, '
        'then the donut has its ring again, nothing asked again.',
        (tester) async {
          await open(tester);
          await pressCompactNow(tester);
          await loseAndWait(tester, held);
          final lost = (tester.takeException() is StateError, donutShows());

          backend.relist(backend.chats);
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            (lost: lost, donut: donutShows(), asked: backend.compacted.length),
            (
              lost: (true, (ring: 0, glyph: 1)),
              donut: (ring: 1, glyph: 0),
              asked: 1,
            ),
          );
        },
      );
    },
  );

  group(
    'Given Search at work at 142k of its 600k window, the server holding what you do to a chat,',
    () {
      final search =
          CompactionState.searchAtRest(
            tokens: 142000,
            window: 600000,
            ended: DateTime(2026, 11, 6, 15, 20),
            warmUntil: DateTime(2026, 11, 6, 16, 20),
            autoCompact: true,
          ).copyWith(
            state: AgentState.working,
            word: 'working',
            status: 'Reading the schema',
            turnSince: DateTime(2026, 11, 6, 15, 20, 30),
          );
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() => backend = withSearch(search, TeamState.searchThread));

      Future<void> open(WidgetTester tester) async {
        held = holdChatActs(backend);
        await openAt(
          tester,
          backend,
          now: DateTime(2026, 11, 6, 15, 21),
          chat: search.id,
        );
        await openDonut(tester);
      }

      testWidgets(
        'when Compact now is clicked in its donut, and its donut opened again, '
        'then its live line keeps its step, and its card says Compacts at its next rest where Compact now was.',
        (tester) async {
          await open(tester);

          await pressCompactNow(tester);
          await tester.pump(motionLimit);
          await openDonut(tester);

          expect(
            (
              line: lineReads(tester).first,
              donut: donutShows(),
              says: inPopover('Compacts at its next rest').evaluate().length,
              compactNow: compactNow.evaluate().length,
            ),
            (
              line: 'Reading the schema…',
              donut: (ring: 0, glyph: 1),
              says: 1,
              compactNow: 0,
            ),
          );
        },
      );

      testWidgets(
        "when Compact now is clicked in its donut, the server takes it, its agent's program exits before its next rest, and it is resumed, "
        'then the donut has its ring again, and its card offers Compact now.',
        (tester) async {
          await open(tester);
          await pressCompactNow(tester);
          await letAnswer(tester, held);
          backend.chats = CompactionState.withChat(
            search.copyWith(
              state: AgentState.stopped,
              agentId: null,
              turnSince: null,
            ),
          );
          await deliver(tester);

          backend.chats = CompactionState.withChat(search);
          await deliver(tester);
          await settle(tester);
          await openDonut(tester);

          expect(
            (
              donut: donutShows(),
              says: inPopover('Compacts at its next rest').evaluate().length,
              compactNow: compactNow.evaluate().length,
            ),
            (donut: (ring: 1, glyph: 0), says: 0, compactNow: 1),
          );
        },
      );

      testWidgets(
        'when Compact now is clicked in its donut, and its donut opened again, '
        'then Compact when idle and Compacts at its next rest each stand whole, neither over the other.',
        (tester) async {
          await open(tester);

          await pressCompactNow(tester);
          await tester.pump(motionLimit);
          await openDonut(tester);

          final [idle, asked] = [
            for (final words in [
              'Compact when idle',
              'Compacts at its next rest',
            ])
              inPopover(words),
          ];
          expect(
            (
              cut: [
                for (final words in [idle, asked])
                  tester.renderObject<RenderParagraph>(words).didExceedMaxLines,
              ],
              overlap: tester.getRect(idle).overlaps(tester.getRect(asked)),
            ).toString(),
            (cut: [false, false], overlap: false).toString(),
          );
        },
      );

      testWidgets(
        'when Compact now is clicked in its donut, the server takes it, and its compaction starts at its next rest, '
        'then its live line says it compacts its 142k, and its card has Compact now again.',
        (tester) async {
          await open(tester);
          await pressCompactNow(tester);
          await letAnswer(tester, held);

          backend.chats = CompactionState.withChat(
            search.copyWith(compactingSince: DateTime(2026, 11, 6, 15, 21)),
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await openDonut(tester);

          expect(
            (
              line: lineReads(tester).first,
              donut: donutShows(),
              compactNow: compactNow.evaluate().length,
            ),
            (
              line: 'Compacting 142k…',
              donut: (ring: 0, glyph: 1),
              compactNow: 1,
            ),
          );
        },
      );
    },
  );

  group(
    'Given Search with one terminal of yours, dev server, its panel closed, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(
        () => backend = FakeBackend(chats: ChatState.chats)
          ..addChatTerminal(
            ChatTerminal(
              address: 't-dev',
              chat: ChatState.search.id,
              name: 'dev server',
              startedAt: DateTime(2026, 12, 7, 14, 2),
            ),
          ),
      );

      Future<void> open(WidgetTester tester) async {
        held = holdChatActs(backend);
        await startOnTerminals(tester, backend, chat: ChatState.search.id);
      }

      testWidgets(
        'when New terminal is pressed, '
        'then in the frame after, its panel stands on the face, Starting a terminal, dev server\'s tab staying.',
        (tester) async {
          await open(tester);

          await pressNewTerminal(tester);

          expect(
            (says: panelFaceSays(tester).join(), tabs: tabsRead(tester).join()),
            (says: 'Starting a terminal…', tabs: 'dev server'),
          );
        },
      );

      testWidgets(
        'when New terminal is pressed and the server starts bash, '
        'then the panel shows bash in the place of the face, its tab after dev server\'s.',
        (tester) async {
          await open(tester);
          await pressNewTerminal(tester);

          await letAnswer(tester, held);

          expect(
            (
              face: panelFaceSays(tester).join(),
              tabs: tabsRead(tester).join(', '),
              bash: backend.watchingYours[backend.chatTerminals.last.address],
            ),
            (face: '', tabs: 'dev server, bash', bash: 1),
          );
        },
      );

      testWidgets('when New terminal is pressed and the server refuses it, '
          "then the panel closes again, and the chat's toast says why.", (
        tester,
      ) async {
        backend.chatActRefusal = const Refused('hc is unavailable.');
        await open(tester);
        await pressNewTerminal(tester);

        await letAnswer(tester, held);

        expect(
          (
            refused: tester.takeException() is Refused,
            panel: find.byType(SidePanelView).evaluate().length,
            why: inMenuToast(find.text('hc is unavailable.')).evaluate().length,
          ),
          (refused: true, panel: 0, why: 1),
        );
      });

      testWidgets(
        'when New terminal is pressed twice before the server answers, '
        'then the server starts one.',
        (tester) async {
          await open(tester);

          await pressNewTerminal(tester);
          await pressNewTerminal(tester);

          expect(backend.startedTerminals, [ChatState.search.id]);
        },
      );

      testWidgets(
        'when New terminal is pressed, and the connection drops before the server answers, '
        'then the panel stays on the face, dev server a click away, and no other is asked for.',
        (tester) async {
          await open(tester);
          await pressNewTerminal(tester);

          await loseAndWait(tester, held);
          final lost = tester.takeException();
          final says = panelFaceSays(tester).join();
          await tester.tap(tabOf('dev server'));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            (
              lost: lost is StateError,
              says: says,
              dev: backend.watchingYours['t-dev'],
              asked: backend.startedTerminals.length,
            ),
            (lost: true, says: 'Starting a terminal…', dev: 1, asked: 1),
          );
        },
      );
    },
  );
}
