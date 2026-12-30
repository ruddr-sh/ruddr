import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show ThreadBox, ThreadWhole;
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadCardBody;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/decision_panel.dart' show foldShown;
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/fixtures.dart';
import '../support/motion.dart' show midMotion, motionLimit, settle;
import '../support/pages.dart' show goThrough, letPageSettle;
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/thread_lines.dart' show standsIn;
import '../support/threads.dart';
import 'live_line_test.dart' show chatsWith;
import 'one_card_test.dart' show latestDotShown, latestIn;
import 'thread_foot_test.dart' show endsIn, talkIn;
import 'thread_long_test.dart' show scrollToFootOf, theThreads;

// The live line drawn from the step the server's one machine decides (S336,
// A227; chat.md, *One machine decides it*; design page 60): what the row's
// step names, the line says, the items read for it only from a server that
// sends none. A turn run in a side thread draws its line in the thread's
// view, and the chat's line says Working meanwhile.

/// What the line in [of] reads, text by text: what names its step, then
/// its time.
List<String?> lineIn(WidgetTester tester, Finder of) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.descendant(of: of, matching: find.byType(LiveLine)),
      matching: find.byType(Text),
    ),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

/// Design pages' Codex agent at work on your ask since [since], its row's
/// step [step].
Chat codexAtWork({required DateTime since, LiveStep? step}) => Chat(
  id: ChatState.designPages.id,
  name: ChatState.designPages.name,
  project: ChatState.designPages.project,
  projectId: ChatState.designPages.projectId,
  palette: ChatState.designPages.palette,
  folder: ChatState.designPages.folder,
  seed: ChatState.designPages.seed,
  kind: AgentKind.codex,
  state: AgentState.working,
  running: true,
  since: since,
  step: step,
);

/// Your ask, which started the turn at 14:30:54.
final ask = YourMessage(
  id: 'ask',
  at: DateTime(2026, 11, 6, 14, 30, 54),
  text: 'Run the tests.',
);

/// Its call of dart test at 14:30:58, running.
final dartTestRuns = ToolCall(
  id: 'call-dart-test',
  at: DateTime(2026, 11, 6, 14, 30, 58),
  name: 'exec_command',
  summary: 'dart test',
  callId: 'call-dart-test',
  running: true,
);

/// That call, ended at its output.
final dartTestEnded = ToolCall(
  id: 'call-dart-test',
  at: DateTime(2026, 11, 6, 14, 30, 58),
  name: 'exec_command',
  summary: 'dart test',
  callId: 'call-dart-test',
  running: false,
);

/// Design pages, of design page 11's threads, at work since [since], its
/// row's step [step].
Chat designPagesAtWork({required DateTime since, required LiveStep step}) =>
    Threaded.chat.copyWith(state: AgentState.working, since: since, step: step);

/// Sixteen more replies of Design pages' agent in A context with no window,
/// after its reply at 15:21, so that its card in the Threads list, and its
/// thread given the whole panel, stand taller than the view they scroll in.
final sixteenReplies = [
  for (var reply = 1; reply <= 16; reply++)
    AgentMessage(
      id: 'reply-$reply',
      at: Threaded.at(15, 24).add(Duration(seconds: reply)),
      text: 'Revision $reply of the composer is in.',
    ),
];

/// Design pages' agent's call of [command] in A context with no window,
/// at 15:45 and [second] seconds.
ToolCall callAt(int second, String command) => ToolCall(
  id: 'call-$second',
  at: Threaded.at(15, 45).add(Duration(seconds: second)),
  name: 'exec_command',
  summary: command,
);

/// Reads up from the foot of the talk in [what], a thread given the whole
/// panel, as turns of the mouse's wheel over it do, down to its foot, then up:
/// a drag there selects its words.
Future<void> readUp(WidgetTester tester, Finder what) async {
  final talk = tester.getCenter(talkIn(what));
  await turnWheel(tester, talk, 4000);
  await letPageSettle(tester);
  // A second later, so that it's a scroll of its own, which the talk takes
  // (A694).
  await tester.pump(const Duration(seconds: 1));
  await turnWheel(tester, talk, -240);
  await letPageSettle(tester);
}

/// Writes [text] in [thread]'s card's box, and sends it with Ctrl+Enter.
Future<void> sendInCard(
  WidgetTester tester,
  ChatThread thread,
  String text,
) async {
  await tester.enterText(
    find.descendant(
      of: find.descendant(of: cardOf(thread), matching: find.byType(ThreadBox)),
      matching: find.byType(EditableText),
    ),
    text,
  );
  await ctrlEnter(tester);
  await letPageSettle(tester);
}

/// Reads up from the foot of [thread]'s card in the Threads list, which scrolls
/// it, a card standing as tall as what it holds (L748): from that foot at the
/// view's, up by a turn of the mouse's wheel over it, so that the first of the
/// [sixteenReplies] stands whole in the view and the last ends under it.
Future<void> readUpInList(WidgetTester tester, ChatThread thread) async {
  await scrollToFootOf(tester, thread);
  await turnWheel(tester, tester.getCenter(threadsList), -280);
  await letPageSettle(tester);
  final view = tester.getRect(threadsList);
  final first = tester.getRect(replySaying(thread, sixteenReplies.first.text));
  final last = tester.getRect(replySaying(thread, sixteenReplies.last.text));
  if (first.top < view.top ||
      first.bottom > view.bottom ||
      last.bottom <= view.bottom) {
    throw StateError('Its replies stood from $first to $last in $view.');
  }
}

/// The words [text] of a reply in [thread]'s card.
Finder replySaying(ChatThread thread, String text) => find.descendant(
  of: cardOf(thread),
  matching: find.text(text, findRichText: true),
);

void main() {
  testWidgets(
    'Given Design pages open, its Codex agent at work on your ask since 14:30:54, six seconds before the drawing, its note "Checking the tests" in its thread, '
    'when its row brings the step of its poll of dart test, which it left running, before its thread has the poll, '
    "then the line reads dart test and the turn's 6 s.",
    (tester) async {
      final since = DateTime(2026, 11, 6, 14, 30, 54);
      final backend = FakeBackend(
        chats: chatsWith(codexAtWork(since: since)),
        threads: {
          ChatState.designPages.id: [
            ask,
            AgentMessage(
              id: 'note',
              at: DateTime(2026, 11, 6, 14, 30, 56),
              text: 'Checking the tests',
              progress: true,
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        codexAtWork(since: since, step: const StepWaits('dart test')),
      );
      await deliver(tester);

      expect(lineIn(tester, find.byType(ThreadView)), ['dart test', '6 s']);
    },
  );

  testWidgets(
    'Given Design pages open, its Codex agent at work on your ask since 14:30:54, six seconds before the drawing, its call of dart test running in its thread, its row naming that call, '
    "when the call ends at its output, its row's step still naming it, "
    "then the line reads dart test and the turn's 6 s.",
    (tester) async {
      final since = DateTime(2026, 11, 6, 14, 30, 54);
      final backend = FakeBackend(
        chats: chatsWith(
          codexAtWork(since: since, step: StepCall(dartTestRuns)),
        ),
        threads: {
          ChatState.designPages.id: [ask, dartTestRuns],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [dartTestEnded]);
      backend.chats = chatsWith(
        codexAtWork(since: since, step: StepCall(dartTestEnded)),
      );
      await deliver(tester);

      expect(lineIn(tester, find.byType(ThreadView)), ['dart test', '6 s']);
    },
  );

  testWidgets(
    'Given Design pages open, its Codex agent at work on your ask since 14:30:54, six seconds before the drawing, its row naming its call of dart test, ended at its output, '
    'when its thread brings a thinking after the call, '
    "then the line still reads dart test and the turn's 6 s, with no Thinking….",
    (tester) async {
      final since = DateTime(2026, 11, 6, 14, 30, 54);
      final backend = FakeBackend(
        chats: chatsWith(
          codexAtWork(since: since, step: StepCall(dartTestEnded)),
        ),
        threads: {
          ChatState.designPages.id: [ask, dartTestEnded],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        Thinking(id: 'thinking', at: DateTime(2026, 11, 6, 14, 30, 59)),
      ]);
      await deliver(tester);

      expect(lineIn(tester, find.byType(ThreadView)), ['dart test', '6 s']);
    },
  );

  testWidgets(
    'Given Design pages open, its Codex agent at work on your ask since 14:28:00, its row naming its call of dart test, which runs, waiting on your Allow? since 14:30:20, '
    "when it goes back to work at 14:30:57, its row's step naming the call it allowed, "
    "then the line reads dart test and 3 s, counted again from its return.",
    (tester) async {
      final dartTest = ToolCall(
        id: 'call-dart-test',
        at: DateTime(2026, 11, 6, 14, 28, 30),
        name: 'exec_command',
        summary: 'dart test',
        callId: 'call-dart-test',
        running: true,
      );
      final backend = FakeBackend(
        chats: chatsWith(
          codexAtWork(
            since: DateTime(2026, 11, 6, 14, 30, 20),
          ).copyWith(state: AgentState.idle, word: 'blocked'),
        ),
        threads: {
          ChatState.designPages.id: [ask, dartTest],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        codexAtWork(
          since: DateTime(2026, 11, 6, 14, 30, 57),
          step: StepCall(dartTest),
        ),
      );
      await letPageSettle(tester);

      expect(lineIn(tester, find.byType(ThreadView)), ['dart test', '3 s']);
    },
  );

  testWidgets(
    'Given Design pages open, from a server that sends no step, its Codex agent at work on your ask since 14:30:54, six seconds before the drawing, '
    'when its thread brings its call of dart test, which runs, '
    "then the line reads dart test and the turn's 6 s, from the thread.",
    (tester) async {
      final backend = FakeBackend(
        chats: chatsWith(codexAtWork(since: DateTime(2026, 11, 6, 14, 30, 54))),
        threads: {
          ChatState.designPages.id: [ask],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        ToolCall(
          id: 'call-dart-test',
          at: DateTime(2026, 11, 6, 14, 30, 58),
          name: 'exec_command',
          summary: 'dart test',
          callId: 'call-dart-test',
          running: true,
        ),
      ]);
      await deliver(tester);

      expect(lineIn(tester, find.byType(ThreadView)), ['dart test', '6 s']);
    },
  );

  group(
    "Given Design pages with its Threads open, its agent at work since 15:45:54, six seconds before the drawing, on a turn run in A context with no window, its row's words and step saying Renaming the files in that thread,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend();
        backend.chats = [
          Threaded.chat.copyWith(
            state: AgentState.working,
            since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
            status: 'Renaming the files',
            step: StepWords('Renaming the files', thread: Threaded.context.id),
          ),
          Threaded.syncV2,
        ];
      });

      testWidgets(
        "when the thread's card shows, "
        "then the card ends on a line that reads Renaming the files… and the turn's 6 s.",
        (tester) async {
          await startThreaded(tester, backend);

          await goThrough(tester, PanelKind.threads);

          expect(lineIn(tester, cardOf(Threaded.context)), [
            'Renaming the files…',
            '6 s',
          ]);
        },
      );

      testWidgets(
        "when the thread's card shows and its row says pausing, its turn open since 15:45:54 as its machine tells it, at rest though, hc reporting it idle since 15:45:59, "
        "then the card's line counts that turn, 6 s, not from hc's idle report (S404).",
        (tester) async {
          await startThreaded(tester, backend);
          await goThrough(tester, PanelKind.threads);

          backend.chats = [
            Threaded.chat.copyWith(
              state: AgentState.idle,
              since: Threaded.at(15, 45).add(const Duration(seconds: 59)),
              status: 'Renaming the files',
              step: StepWords(
                'Renaming the files',
                thread: Threaded.context.id,
              ),
              pausing: true,
              machineAtWork: false,
              machineTurnOpen: true,
              turnSince: Threaded.at(15, 45).add(const Duration(seconds: 54)),
            ),
            Threaded.syncV2,
          ];
          await deliver(tester);

          expect(lineIn(tester, cardOf(Threaded.context)), [
            'Renaming the files…',
            '6 s',
          ]);
        },
      );

      testWidgets("when the thread's card shows, "
          'then it reads its first message, the next two as a line each, your last question and its answer, then the line, top to bottom (A722).', (
        tester,
      ) async {
        await startThreaded(tester, backend);

        await goThrough(tester, PanelKind.threads);

        final card = cardOf(Threaded.context);
        final answer = find.descendant(
          of: card,
          matching: find.textContaining('212k', findRichText: true),
        );
        final line = find.descendant(of: card, matching: find.byType(LiveLine));
        expect(
          (
            reads: standsIn(tester, card).join('\n'),
            lineUnder:
                tester.getTopLeft(line).dy > tester.getTopLeft(answer).dy,
          ),
          (
            reads: [
              'Before L67, can the composer show the context when a model sets no window?',
              'line Does the tip still say how full it is?',
              "line No: without a window there's nothing to be full of. The tip says the count, and that Claude's settings set no window for this model.",
              'Good. And the phone?',
              'The same: 212k beside Send, and its sheet says it.',
            ].join('\n'),
            lineUnder: true,
          ),
        );
      });

      testWidgets("when the thread's card shows, "
          "then the chat's line reads Working… and the turn's 6 s.", (
        tester,
      ) async {
        await startThreaded(tester, backend);

        await goThrough(tester, PanelKind.threads);

        expect(lineIn(tester, find.byType(ThreadView)), ['Working…', '6 s']);
      });
    },
  );

  group(
    "Given Design pages with A context with no window open from its line in the chat, its agent at work since 15:45:54 on a turn run there, its row's step saying Renaming the files in that thread, what you write there held on its way,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()..holdWrites();
        backend.chats = [
          designPagesAtWork(
            since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
            step: StepWords('Renaming the files', thread: Threaded.context.id),
          ),
          Threaded.syncV2,
        ];
      });

      testWidgets('when you send Include the tests too. from its card, '
          'then its line still reads Renaming the files….', (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await sendInCard(tester, Threaded.context, 'Include the tests too.');

        expect(
          lineIn(tester, cardOf(Threaded.context)).first,
          'Renaming the files…',
        );
      });

      testWidgets('when you send Include the tests too. from its card, '
          'then your message waits under its line.', (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await sendInCard(tester, Threaded.context, 'Include the tests too.');

        final card = cardOf(Threaded.context);
        expect(
          tester
              .getTopLeft(
                find.descendant(
                  of: card,
                  matching: find.text(
                    'Include the tests too.',
                    findRichText: true,
                  ),
                ),
              )
              .dy,
          greaterThan(
            tester
                .getTopLeft(
                  find.descendant(of: card, matching: find.byType(LiveLine)),
                )
                .dy,
          ),
        );
      });
    },
  );

  group(
    "Given Design pages with A context with no window open from its line in the chat, its agent at work since 15:45:50 on a turn run there, its calls of ls -la at 15:45:52 and dart test at 15:45:56 in it, its row's step naming dart test in that thread,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        final dartTest = ToolCall(
          id: 'run-tests',
          at: Threaded.at(15, 45).add(const Duration(seconds: 56)),
          name: 'exec_command',
          summary: 'dart test',
        );
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [
            ToolCall(
              id: 'list-files',
              at: Threaded.at(15, 45).add(const Duration(seconds: 52)),
              name: 'exec_command',
              summary: 'ls -la',
            ),
            dartTest,
          ]);
        backend.chats = [
          designPagesAtWork(
            since: Threaded.at(15, 45).add(const Duration(seconds: 50)),
            step: StepCall(dartTest, thread: Threaded.context.id),
          ),
          Threaded.syncV2,
        ];
      });

      testWidgets(
        'when its card shows, '
        'then no line of its run shows over its line, which alone reads dart test.',
        (tester) async {
          await startThreaded(tester, backend);

          await tapThenSettle(tester, lineOf(Threaded.context));

          final card = cardOf(Threaded.context);
          expect(
            (
              run: find
                  .descendant(
                    of: find.descendant(
                      of: card,
                      matching: find.byType(InfoRun),
                    ),
                    matching: find.byType(InfoLine),
                  )
                  .evaluate()
                  .length,
              line: lineIn(tester, card).first,
            ),
            (run: 0, line: 'dart test'),
          );
        },
      );

      testWidgets(
        'when its card shows, '
        "then its line stands a card's gap under its latest reply, its run folded into it taking no room.",
        (tester) async {
          await startThreaded(tester, backend);

          await tapThenSettle(tester, lineOf(Threaded.context));

          final card = cardOf(Threaded.context);
          final reply = find.ancestor(
            of: find.descendant(
              of: card,
              matching: find.textContaining('212k', findRichText: true),
            ),
            matching: find.byType(ThreadNote),
          );
          expect(
            tester
                    .getTopLeft(
                      find.descendant(
                        of: card,
                        matching: find.byType(LiveLine),
                      ),
                    )
                    .dy -
                tester.getBottomLeft(reply).dy,
            moreOrLessEquals(ThreadCardBody.gap),
          );
        },
      );

      testWidgets('when its line is clicked, '
          'then its run opens over the line, its ls -la above it.', (
        tester,
      ) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));
        final card = cardOf(Threaded.context);
        final line = find.descendant(of: card, matching: find.byType(LiveLine));

        await tester.ensureVisible(line);
        await tester.tap(line);
        await letPageSettle(tester);

        expect(
          tester
              .getTopLeft(
                find.descendant(
                  of: find.descendant(of: card, matching: find.byType(InfoRun)),
                  matching: find.text('ls -la', findRichText: true),
                ),
              )
              .dy,
          lessThan(tester.getTopLeft(line).dy),
        );
      });
    },
  );

  group(
    "Given Design pages with A context with no window open from its line in the chat, its agent's call of ls -la at 15:45:52 run there after its latest reply, its agent at rest,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [
            ToolCall(
              id: 'list-files',
              at: Threaded.at(15, 45).add(const Duration(seconds: 52)),
              name: 'exec_command',
              summary: 'ls -la',
            ),
          ]);
      });

      testWidgets('when its card shows, '
          "then its run stands a card's gap under its latest reply.", (
        tester,
      ) async {
        await startThreaded(tester, backend);

        await tapThenSettle(tester, lineOf(Threaded.context));

        final card = cardOf(Threaded.context);
        final reply = find.ancestor(
          of: find.descendant(
            of: card,
            matching: find.textContaining('212k', findRichText: true),
          ),
          matching: find.byType(ThreadNote),
        );
        // The run's frame, under the room it keeps over itself.
        final run = find
            .descendant(
              of: find.descendant(of: card, matching: find.byType(InfoRun)),
              matching: find.byType(CustomPaint),
            )
            .first;
        expect(
          tester.getTopLeft(run).dy - tester.getBottomLeft(reply).dy,
          moreOrLessEquals(ThreadCardBody.gap),
        );
      });
    },
  );

  group(
    "Given Design pages with A context with no window given the whole panel, sixteen more replies of its agent in it, its agent at work since 15:45:54 on a turn run there, its call of dart test at 15:45:56 in it, its row's step naming that call in that thread, scrolled from the panel's foot to its top,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        final dartTest = ToolCall(
          id: 'run-tests',
          at: Threaded.at(15, 45).add(const Duration(seconds: 56)),
          name: 'exec_command',
          summary: 'dart test',
        );
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [
            for (var reply = 1; reply <= 16; reply++)
              AgentMessage(
                id: 'reply-$reply',
                at: Threaded.at(15, 24).add(Duration(seconds: reply)),
                text: 'Revision $reply of the composer is in.',
              ),
            dartTest,
          ]);
        backend.chats = [
          designPagesAtWork(
            since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
            step: StepCall(dartTest, thread: Threaded.context.id),
          ),
          Threaded.syncV2,
        ];
      });

      /// Opens the thread in the whole panel, scrolls it to its foot and then
      /// to its top, and gives its scroll.
      Future<ScrollPosition> openAtTop(WidgetTester tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));
        await tapThenSettle(tester, iconNamed('Open in the panel'));
        final scroll = tester
            .state<ScrollableState>(talkIn(find.byType(ThreadWhole)))
            .position;
        scroll.jumpTo(scroll.maxScrollExtent);
        await letPageSettle(tester);
        scroll.jumpTo(scroll.minScrollExtent);
        await letPageSettle(tester);
        return scroll;
      }

      testWidgets(
        'when its agent writes The tests passed. there and goes to rest, '
        'then its run stays folded into its line, the view where you read.',
        (tester) async {
          final scroll = await openAtTop(tester);
          final reading = scroll.pixels;

          backend.writeToThread(Threaded.context.id, [
            AgentMessage(
              id: 'tests-passed',
              at: Threaded.at(15, 45).add(const Duration(seconds: 59)),
              text: 'The tests passed.',
            ),
          ]);
          backend.chats = [
            Threaded.chat.copyWith(state: AgentState.idle),
            Threaded.syncV2,
          ];
          await letPageSettle(tester);

          expect(
            (
              runLines: find
                  .descendant(
                    of: find.descendant(
                      of: find.byType(ThreadWhole),
                      matching: find.byType(InfoRun),
                    ),
                    matching: find.byType(InfoLine),
                  )
                  .evaluate()
                  .length,
              at: scroll.pixels,
            ),
            (runLines: 0, at: reading),
          );
        },
      );

      testWidgets(
        'when its agent goes to rest, '
        'then its line keeps its place with no words, the thread reaching as far down as it did.',
        (tester) async {
          final scroll = await openAtTop(tester);
          final reach = scroll.maxScrollExtent;

          backend.chats = [
            Threaded.chat.copyWith(state: AgentState.idle),
            Threaded.syncV2,
          ];
          await letPageSettle(tester);

          final panel = find.byType(ThreadWhole);
          expect(
            (
              lines: find
                  .descendant(of: panel, matching: find.byType(LiveLine))
                  .evaluate()
                  .length,
              words: lineIn(tester, panel).join(),
              reach: scroll.maxScrollExtent,
            ),
            (lines: 1, words: '', reach: reach),
          );
        },
      );

      testWidgets(
        'when its agent goes to rest and the thread is scrolled back to its foot, '
        'then its line folds away.',
        (tester) async {
          final scroll = await openAtTop(tester);

          backend.chats = [
            Threaded.chat.copyWith(state: AgentState.idle),
            Threaded.syncV2,
          ];
          await letPageSettle(tester);
          scroll.jumpTo(scroll.maxScrollExtent);
          await letPageSettle(tester);

          expect(
            find.descendant(
              of: find.byType(ThreadWhole),
              matching: find.byType(LiveLine),
            ),
            findsNothing,
          );
        },
      );
    },
  );

  group(
    "Given Design pages with A context with no window open from its line in the chat, sixteen more replies of its agent in it, its agent at work since 15:45:54 on a turn run there, its row's step saying Checking the composer in that thread, the Threads list read up from its card's foot,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, sixteenReplies);
        backend.chats = [
          designPagesAtWork(
            since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
            step: StepWords(
              'Checking the composer',
              thread: Threaded.context.id,
            ),
          ),
          Threaded.syncV2,
        ];
      });

      testWidgets(
        'when its agent writes The composer is done. there, '
        "then the reply stands under the list's view, what you read where it stood, and To the latest wears its dot (L748).",
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await readUpInList(tester, Threaded.context);
          final reading = replySaying(
            Threaded.context,
            sixteenReplies.first.text,
          );
          final stood = tester.getTopLeft(reading).dy;

          backend.writeToThread(Threaded.context.id, [
            AgentMessage(
              id: 'composer-done',
              at: Threaded.at(15, 45).add(const Duration(seconds: 58)),
              text: 'The composer is done.',
            ),
          ]);
          await letPageSettle(tester);

          expect(
            (
              under:
                  tester
                      .getRect(
                        replySaying(Threaded.context, 'The composer is done.'),
                      )
                      .top >=
                  tester.getRect(threadsList).bottom,
              reading: tester.getTopLeft(reading).dy,
              dot: latestDotShown(tester, theThreads),
            ),
            (under: true, reading: stood, dot: 1.0),
          );
        },
      );

      testWidgets(
        'when its agent writes The composer is done. there and you press To the latest, '
        "then the reply ends in the list's view (L748).",
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await readUpInList(tester, Threaded.context);

          backend.writeToThread(Threaded.context.id, [
            AgentMessage(
              id: 'composer-done',
              at: Threaded.at(15, 45).add(const Duration(seconds: 58)),
              text: 'The composer is done.',
            ),
          ]);
          await letPageSettle(tester);
          await tester.tap(latestIn(theThreads));
          await settle(tester);

          expect(
            tester.getRect(
              replySaying(Threaded.context, 'The composer is done.'),
            ),
            endsIn(tester.getRect(threadsList)),
          );
        },
      );

      testWidgets(
        'when its call of dart test arrives there, its row naming it, '
        "then its run stands folded into the line, which reads dart test, under the list's view, what you read staying where it stands, frame by frame (L748).",
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await readUpInList(tester, Threaded.context);
          final reading = replySaying(
            Threaded.context,
            sixteenReplies.first.text,
          );
          final stood = tester.getTopLeft(reading).dy;

          final dartTest = callAt(58, 'dart test');
          backend.writeToThread(Threaded.context.id, [dartTest]);
          backend.chats = [
            designPagesAtWork(
              since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
              step: StepCall(dartTest, thread: Threaded.context.id),
            ),
            Threaded.syncV2,
          ];
          await deliver(tester);
          final tops = await topsOf(tester, reading);

          final card = cardOf(Threaded.context);
          final run = find.descendant(of: card, matching: find.byType(InfoRun));
          expect(tops, allAt(stood));
          expect(
            (
              runs: run.evaluate().length,
              lines: find
                  .descendant(of: run, matching: find.byType(InfoLine))
                  .evaluate()
                  .length,
              reads: lineIn(tester, card).first,
              under:
                  tester.getTopLeft(run).dy >=
                  tester.getRect(threadsList).bottom,
            ),
            (runs: 1, lines: 0, reads: 'dart test', under: true),
          );
        },
      );

      testWidgets(
        'when its agent goes to rest, '
        "then its line folds away at its card's foot, what you read staying where it stands, frame by frame (L748).",
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await readUpInList(tester, Threaded.context);
          final reading = replySaying(
            Threaded.context,
            sixteenReplies.first.text,
          );
          final stood = tester.getTopLeft(reading).dy;

          backend.chats = [
            Threaded.chat.copyWith(state: AgentState.idle),
            Threaded.syncV2,
          ];
          await deliver(tester);
          final tops = await topsOf(tester, reading);

          expect(tops, allAt(stood));
          expect(
            find.descendant(
              of: cardOf(Threaded.context),
              matching: find.byType(LiveLine),
            ),
            findsNothing,
          );
        },
      );
    },
  );

  group(
    "Given Design pages with A context with no window given the whole panel, sixteen more replies of its agent in it, its agent at work since 15:45:54 on a turn run there, its calls of git status, git diff, dart format and dart test at 15:45:55 to 58 in it, its row's step naming dart test in that thread, its run opened from its line, read up from the panel's foot,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        final dartTest = callAt(58, 'dart test');
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [
            ...sixteenReplies,
            callAt(55, 'git status'),
            callAt(56, 'git diff'),
            callAt(57, 'dart format'),
            dartTest,
          ]);
        backend.chats = [
          designPagesAtWork(
            since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
            step: StepCall(dartTest, thread: Threaded.context.id),
          ),
          Threaded.syncV2,
        ];
      });

      /// Opens the run from its line in [panel], then reads up from its foot.
      Future<void> openRunAndReadUp(WidgetTester tester, Finder panel) async {
        final line = find.descendant(
          of: panel,
          matching: find.byType(LiveLine),
        );
        await tester.ensureVisible(line);
        await letPageSettle(tester);
        await tapThenSettle(tester, line);
        await readUp(tester, panel);
      }

      testWidgets(
        'when its call of dart analyze arrives there, its row naming it, '
        'then its run still shows git status, its first, and To the latest wears its dot.',
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));
          final panel = find.byType(ThreadWhole);
          await openRunAndReadUp(tester, panel);

          final dartAnalyze = callAt(59, 'dart analyze');
          backend.writeToThread(Threaded.context.id, [dartAnalyze]);
          backend.chats = [
            designPagesAtWork(
              since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
              step: StepCall(dartAnalyze, thread: Threaded.context.id),
            ),
            Threaded.syncV2,
          ];
          await letPageSettle(tester);

          expect(
            (
              first: find
                  .descendant(
                    of: find.descendant(
                      of: panel,
                      matching: find.byType(InfoRun),
                    ),
                    matching: find.text('git status', findRichText: true),
                  )
                  .evaluate()
                  .length,
              dot: latestDotShown(tester, panel),
            ),
            (first: 1, dot: 1.0),
          );
        },
      );

      testWidgets(
        'when its call of dart analyze arrives there, its row naming it, and you press To the latest, '
        'then its run shows dart analyze, its fifth.',
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));
          final panel = find.byType(ThreadWhole);
          await openRunAndReadUp(tester, panel);

          final dartAnalyze = callAt(59, 'dart analyze');
          backend.writeToThread(Threaded.context.id, [dartAnalyze]);
          backend.chats = [
            designPagesAtWork(
              since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
              step: StepCall(dartAnalyze, thread: Threaded.context.id),
            ),
            Threaded.syncV2,
          ];
          await letPageSettle(tester);
          await tester.tap(latestIn(panel));
          await letPageSettle(tester);

          expect(
            find.descendant(
              of: find.descendant(of: panel, matching: find.byType(InfoRun)),
              matching: find.text('dart analyze', findRichText: true),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages with A context with no window given the whole panel, sixteen more replies of its agent in it, its agent at work since 15:45:54 on a turn run there, its row's step saying Checking the composer in that thread, read up from the panel's foot,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, sixteenReplies);
        backend.chats = [
          designPagesAtWork(
            since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
            step: StepWords(
              'Checking the composer',
              thread: Threaded.context.id,
            ),
          ),
          Threaded.syncV2,
        ];
      });

      testWidgets(
        'when its agent writes The composer is done. there, '
        'then the reply waits undrawn under what you read, and To the latest wears its dot.',
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));
          final panel = find.byType(ThreadWhole);
          await readUp(tester, panel);

          backend.writeToThread(Threaded.context.id, [
            AgentMessage(
              id: 'composer-done',
              at: Threaded.at(15, 45).add(const Duration(seconds: 58)),
              text: 'The composer is done.',
            ),
          ]);
          await letPageSettle(tester);

          expect(
            (
              reply: find
                  .descendant(
                    of: panel,
                    matching: find.text(
                      'The composer is done.',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
              read: find
                  .descendant(
                    of: panel,
                    matching: find.text(
                      sixteenReplies.last.text,
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
              dot: latestDotShown(tester, panel),
            ),
            (reply: 0, read: 1, dot: 1.0),
          );
        },
      );

      testWidgets(
        'when its call of dart test arrives there, its row naming it, '
        'then no run is drawn under what you read, and To the latest wears its dot.',
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));
          final panel = find.byType(ThreadWhole);
          await readUp(tester, panel);

          final dartTest = callAt(58, 'dart test');
          backend.writeToThread(Threaded.context.id, [dartTest]);
          backend.chats = [
            designPagesAtWork(
              since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
              step: StepCall(dartTest, thread: Threaded.context.id),
            ),
            Threaded.syncV2,
          ];
          await letPageSettle(tester);

          expect(
            (
              runs: find
                  .descendant(of: panel, matching: find.byType(InfoRun))
                  .evaluate()
                  .length,
              dot: latestDotShown(tester, panel),
            ),
            (runs: 0, dot: 1.0),
          );
        },
      );

      testWidgets(
        'when its agent writes The composer is done. there and you press To the latest, '
        "then the reply opens in at the panel's foot, in sight.",
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));
          final panel = find.byType(ThreadWhole);
          await readUp(tester, panel);

          backend.writeToThread(Threaded.context.id, [
            AgentMessage(
              id: 'composer-done',
              at: Threaded.at(15, 45).add(const Duration(seconds: 58)),
              text: 'The composer is done.',
            ),
          ]);
          await letPageSettle(tester);
          await tester.tap(latestIn(panel));
          await letPageSettle(tester);

          expect(
            tester.getRect(
              find.descendant(
                of: panel,
                matching: find.text(
                  'The composer is done.',
                  findRichText: true,
                ),
              ),
            ),
            endsIn(tester.getRect(talkIn(panel))),
          );
        },
      );

      testWidgets(
        'when its call of dart test arrives there, its row naming it, and you press To the latest, '
        'then its run opens in over the line.',
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));
          final panel = find.byType(ThreadWhole);
          await readUp(tester, panel);

          final dartTest = callAt(58, 'dart test');
          backend.writeToThread(Threaded.context.id, [dartTest]);
          backend.chats = [
            designPagesAtWork(
              since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
              step: StepCall(dartTest, thread: Threaded.context.id),
            ),
            Threaded.syncV2,
          ];
          await letPageSettle(tester);
          await tester.tap(latestIn(panel));
          await letPageSettle(tester);

          expect(
            find.descendant(of: panel, matching: find.byType(InfoRun)),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages with A context with no window open from its line in the chat, sixteen more replies of its agent in it, its agent at rest, read to its card's foot, and the Threads list read up from there,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, sixteenReplies);
      });

      testWidgets('when its agent replies there at 15:55, '
          'then the thread waits on you still, read only before that reply.', (
        tester,
      ) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));
        await readUpInList(tester, Threaded.context);

        backend.tellThread(Threaded.contextReplied);
        await letPageSettle(tester);
        backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
        await letPageSettle(tester);

        expect(backend.threadsRead, [Threaded.context.id]);
      });

      testWidgets(
        'when its agent replies there at 15:55 and you press To the latest, '
        'then the thread is read again as its reply comes into sight.',
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await readUpInList(tester, Threaded.context);

          backend.tellThread(Threaded.contextReplied);
          await letPageSettle(tester);
          backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
          await letPageSettle(tester);
          await tester.tap(latestIn(theThreads));
          await settle(tester);

          expect(backend.threadsRead, [
            Threaded.context.id,
            Threaded.context.id,
          ]);
        },
      );
    },
  );

  group(
    "Given Design pages with A context with no window given the whole panel, sixteen more replies of its agent in it, read as it opened, its agent at rest, read up from the panel's foot,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, sixteenReplies);
      });

      testWidgets('when its agent replies there at 15:55, '
          'then the thread waits on you still, read only as it opened.', (
        tester,
      ) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));
        await tapThenSettle(tester, iconNamed('Open in the panel'));
        await readUp(tester, find.byType(ThreadWhole));

        backend.tellThread(Threaded.contextReplied);
        await letPageSettle(tester);
        backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
        await letPageSettle(tester);

        expect(backend.threadsRead, [Threaded.context.id]);
      });

      testWidgets(
        'when its agent replies there at 15:55 and you press To the latest, '
        'then the thread is read again as its reply opens in.',
        (tester) async {
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));
          final panel = find.byType(ThreadWhole);
          await readUp(tester, panel);

          backend.tellThread(Threaded.contextReplied);
          await letPageSettle(tester);
          backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
          await letPageSettle(tester);
          await tester.tap(latestIn(panel));
          await letPageSettle(tester);

          expect(backend.threadsRead, [
            Threaded.context.id,
            Threaded.context.id,
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages with its Threads open, its agent at rest, '
    "when its agent goes to work at 15:45:54 on a turn run in A context with no window, its row's step saying Renaming the files in that thread, "
    "then the line opens in at the card's foot, in part halfway and whole within motion.md's limit.",
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await goThrough(tester, PanelKind.threads);
      final line = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(LiveLine),
      );

      backend.chats = [
        designPagesAtWork(
          since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
          step: StepWords('Renaming the files', thread: Threaded.context.id),
        ),
        Threaded.syncV2,
      ];
      await deliver(tester);
      await tester.pump(midMotion);
      final halfway = foldShown(tester, line);
      await tester.pump(motionLimit - midMotion);
      final atLimit = foldShown(tester, line);
      // The rest of the app settles too: the chat's own line opens in, and
      // its faces move as its agent works.
      await settle(tester);
      final whole = foldShown(tester, line);

      expect(
        (inPart: halfway > 0 && halfway < whole, atLimit: atLimit == whole),
        (inPart: true, atLimit: true),
      );
    },
  );

  testWidgets(
    'Given reduced motion, Design pages with its Threads open, its agent at rest, '
    "when its agent goes to work at 15:45:54 on a turn run in A context with no window, its row's step saying Renaming the files in that thread, "
    "then the line stands whole at the card's foot in the frame it comes in.",
    (tester) async {
      setReducedMotion(tester);
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await goThrough(tester, PanelKind.threads);
      final line = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(LiveLine),
      );

      backend.chats = [
        designPagesAtWork(
          since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
          step: StepWords('Renaming the files', thread: Threaded.context.id),
        ),
        Threaded.syncV2,
      ];
      await deliver(tester);
      final first = foldShown(tester, line);
      await tester.pump(motionLimit);
      final whole = foldShown(tester, line);

      expect(first, whole);
    },
  );
}
