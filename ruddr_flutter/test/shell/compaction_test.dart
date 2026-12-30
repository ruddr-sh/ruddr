import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/context_donut.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';

import '../support/app.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/keys.dart' show findTip;

/// A backend with the compaction state's chats, [search] in Search's place,
/// and [thread] as its thread.
FakeBackend withSearch(Chat search, List<ThreadItem> thread) => FakeBackend(
  chats: CompactionState.withChat(search),
  threads: {search.id: thread},
);

/// Starts the app on [backend] with its clock at [now], and opens [chat].
Future<void> openAt(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime now,
  required ChatId chat,
}) async {
  await pumpApp(tester, backend: backend, clock: drawingClock(now));
  await showChat(tester, chat);
}

/// Clicks the donut beside Send and waits for its popover to open.
Future<void> openDonut(WidgetTester tester) async {
  await tester.tap(find.byType(ContextDonut));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Closes the open popover with Esc, and waits for it to fold away.
Future<void> closePopover(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Rests the mouse's pointer on [finder], and waits for its tip.
Future<void> restOn(WidgetTester tester, Finder finder) async {
  final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(pointer.removePointer);
  await pointer.addPointer(location: Offset.zero);
  await pointer.moveTo(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// What reads [text] in the open popover.
Finder inPopover(String text) =>
    find.descendant(of: find.byType(PopPanel), matching: find.text(text));

/// How the donut beside Send paints now.
DonutPainter donutPainter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(Donut),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as DonutPainter;

/// The palette the donut beside Send paints with.
Palette donutPalette(WidgetTester tester) =>
    Palette.of(tester.element(find.byType(Donut)));

/// Whether Compact when idle is on.
bool ruleOn(WidgetTester tester) =>
    tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on;

/// Compact now, at the popover's foot.
final compactNow = findTip('Compact now');

/// How wide the popover's meter is filled: its second box, over its well
/// and under its tick.
double meterFill(WidgetTester tester) => tester
    .getSize(
      find
          .descendant(
            of: find.byType(ContextMeter),
            matching: find.byType(DecoratedBox),
          )
          .at(1),
    )
    .width;

/// The refusals these servers give, saying [message].
Matcher refusalSaying(String message) =>
    isA<Refused>().having((error) => error.reason, 'reason', message);

/// A backend whose server answers each turn of an idle rule once the test
/// lets it, in [answers], which can refuse it instead.
class AnsweringLater extends FakeBackend {
  AnsweringLater({super.chats, super.threads});

  /// The answer to each turn asked for, in order.
  final answers = <Completer<void>>[];

  @override
  Future<void> setAutoCompact(ChatId chat, {required bool on}) async {
    final answer = Completer<void>();
    answers.add(answer);
    await answer.future;
    await super.setAutoCompact(chat, on: on);
  }
}

/// A backend whose server answers each turn of an idle rule when the test
/// says, and whose rows come only as the test brings them, as from a server
/// whose list lags behind its answers.
class LateRules extends FakeBackend {
  LateRules({super.chats, super.threads});

  /// Each turn asked for, in order, with its answer.
  final asked = <({bool on, Completer<void> answer})>[];

  @override
  Future<void> setAutoCompact(ChatId chat, {required bool on}) {
    final answer = Completer<void>();
    asked.add((on: on, answer: answer));
    return answer.future;
  }
}

void main() {
  readsSemantics();

  group(
    "Given Search compacted by the idle rule from 212k to 31k of Claude's 600k window at 15:20, its cache warm for the hour after, its idle rule on, and the clock at 15:21,",
    () {
      final search = CompactionState.searchAtRest(
        tokens: 31200,
        window: 600000,
        ended: DateTime(2026, 11, 6, 15, 20),
        warmUntil: DateTime(2026, 11, 6, 16, 20),
        autoCompact: true,
      );
      final thread = CompactionState.threadEndingIn(
        Compaction(
          id: 'compaction-1',
          at: DateTime(2026, 11, 6, 15, 20),
          cause: CompactionCause.idle,
          before: 212000,
          after: 31200,
        ),
      );
      final now = DateTime(2026, 11, 6, 15, 21);

      testWidgets('when it is open, '
          'then the donut beside Send reads 31k.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        final donut = tester.getRect(find.byType(ContextDonut));
        final send = tester.getRect(find.byType(SendButton));
        expect(
          find.descendant(
            of: find.byType(ContextDonut),
            matching: find.text('31k'),
          ),
          findsOneWidget,
        );
        expect(donut.right, lessThan(send.left));
        expect(donut.center.dy, moreOrLessEquals(send.center.dy));
      });

      testWidgets('when it is open, '
          'then its ring fills in ink-3, under 150k.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        expect(donutPainter(tester).fill, donutPalette(tester).ink3);
      });

      testWidgets(
        'when its donut is clicked, '
        "then its popover opens over the donut, its right edge on the donut's.",
        (tester) async {
          await openAt(
            tester,
            withSearch(search, thread),
            now: now,
            chat: search.id,
          );

          await openDonut(tester);

          final donut = tester.getRect(find.byType(ContextDonut));
          final panel = tester.getRect(find.byType(PopPanel));
          expect(panel.bottom, lessThan(donut.top));
          expect(panel.right, moreOrLessEquals(donut.right));
        },
      );

      testWidgets(
        'when its donut is clicked, '
        "then its popover grows from the donut's corner within the motion limit.",
        (tester) async {
          await openAt(
            tester,
            withSearch(search, thread),
            now: now,
            chat: search.id,
          );

          // A popover laid out from its control reads it again in each
          // frame, which the tester counts as motion: its end is read past
          // the limit.
          await tester.tap(find.byType(ContextDonut));
          await tester.pump();
          await tester.pump(midMotion);
          final growing = tester.getRect(find.byType(PopPanel));
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getRect(find.byType(PopPanel));
          await tester.pump(motionLimit);
          final grown = tester.getRect(find.byType(PopPanel));

          expect(growing.width, inExclusiveRange(0, grown.width));
          expect(
            growing.bottomRight,
            offsetMoreOrLessEquals(grown.bottomRight),
          );
          expect(atLimit, grown);
        },
      );

      testWidgets('when a screen reader taps its donut, '
          'then its popover opens.', (tester) async {
        final semantics = tester.ensureSemantics();
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        tester.semantics.tap(find.semantics.byLabel('Context'));
        await tester.pump();
        await tester.pump(motionLimit);
        semantics.dispose();

        expect(find.byType(PopPanel), findsOneWidget);
      });

      testWidgets('when its donut is clicked, '
          'then its popover reads Context, 31k of 600k.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        await openDonut(tester);

        expect(inPopover('Context'), findsOneWidget);
        expect(inPopover('31k of 600k'), findsOneWidget);
      });

      testWidgets('when its donut is clicked, '
          'then its popover says its cache is warm, with 59 min left.', (
        tester,
      ) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        await openDonut(tester);

        expect(inPopover('Cache'), findsOneWidget);
        expect(inPopover('warm, 59 min left'), findsOneWidget);
      });

      testWidgets('when a minute passes with its popover open, '
          'then its cache has 58 min left.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );
        await openDonut(tester);

        await tester.pump(const Duration(minutes: 1));

        expect(inPopover('warm, 58 min left'), findsOneWidget);
      });

      testWidgets('when its donut is clicked, '
          'then its popover has Compact when idle on.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        await openDonut(tester);

        expect(ruleOn(tester), isTrue);
      });

      testWidgets('when the pointer rests on Compact when idle, '
          'then its tip gives the idle rule, not due.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );
        await openDonut(tester);

        await restOn(tester, find.byType(ToggleSwitch));

        expect(
          find.text(
            'Compacts after 50 minutes idle, once the context is over 150k tokens.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Compact now is clicked, '
          "then Search's agent is asked to compact.", (tester) async {
        final backend = withSearch(search, thread);
        await openAt(tester, backend, now: now, chat: search.id);
        await openDonut(tester);

        await tester.tap(compactNow);
        await tester.pump();

        expect(backend.compacted, [search.id]);
      });

      testWidgets(
        'when Compact now is clicked, '
        "then the popover folds away, and nothing else shows until the server's line comes.",
        (tester) async {
          await openAt(
            tester,
            withSearch(search, thread),
            now: now,
            chat: search.id,
          );
          await openDonut(tester);

          await tester.tap(compactNow);
          await tester.pump();
          await tester.pump(motionLimit);

          expect(find.byType(PopPanel), findsNothing);
          expect(find.textContaining('Compacted by you'), findsNothing);
        },
      );

      testWidgets('when Compact when idle is clicked, '
          "then Search's idle rule is turned off.", (tester) async {
        final backend = withSearch(search, thread);
        await openAt(tester, backend, now: now, chat: search.id);
        await openDonut(tester);

        await tester.tap(find.byType(ToggleSwitch));
        await tester.pump();

        expect(backend.autoCompacts, [(search.id, false)]);
      });

      testWidgets(
        'when it is open, '
        'then its compaction marker says when and why it ran, with the context it freed: 15:20 · Compacted after 50 min idle · 212k → 31k.',
        (tester) async {
          await openAt(
            tester,
            withSearch(search, thread),
            now: now,
            chat: search.id,
          );

          expect(
            find.text('15:20 · Compacted after 50 min idle · 212k → 31k'),
            findsOneWidget,
          );
        },
      );

      testWidgets('when a new chat is opened from it, '
          "then the new chat's composer has no donut.", (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        await tapPlus(tester);
        await tester.pump(motionLimit);

        expect(find.byType(ContextDonut), findsNothing);
      });

      testWidgets('when its context grows to 212k, '
          'then its ring sweeps to 212k within the motion limit.', (
        tester,
      ) async {
        final backend = withSearch(search, thread);
        await openAt(tester, backend, now: now, chat: search.id);

        backend.chats = CompactionState.withChat(
          search.copyWith(
            context: const AgentContext(tokens: 212000, window: 600000),
          ),
        );
        await deliver(tester);
        await tester.pump(midMotion);
        final sweeping = donutPainter(tester).filled;
        final remaining = await settle(tester);
        final swept = donutPainter(tester).filled;

        expect(sweeping, inExclusiveRange(31200 / 600000, swept));
        expect(swept, 212000 / 600000);
        expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
      });

      testWidgets(
        "when its context grows by 800 tokens, less than a pixel of its ring's, "
        'then its figure says 32k, and no frame comes after for its ring.',
        (tester) async {
          final backend = withSearch(search, thread);
          await openAt(tester, backend, now: now, chat: search.id);

          backend.chats = CompactionState.withChat(
            search.copyWith(
              context: const AgentContext(tokens: 32000, window: 600000),
            ),
          );
          await deliver(tester);
          final figures = wordsIn(tester, find.byType(ContextDonut));
          final frames = await framesAskedOver(tester, motionLimit);

          expect(
            (figures: figures.join(' '), frames: frames),
            (figures: '32k', frames: 0),
          );
        },
      );

      testWidgets(
        'when its context of 26,500 tokens grows to 32,500 of 200,000, 300 at a time, '
        'then its ring never stands a pixel from it.',
        (tester) async {
          AgentContext of(int tokens) =>
              AgentContext(tokens: tokens, window: 200000);
          final grown = search.copyWith(context: of(26500));
          final backend = withSearch(grown, thread);
          await openAt(tester, backend, now: now, chat: search.id);
          final around = Donut.pixelsIn(tester.element(find.byType(Donut)));

          final apart = <double>[];
          for (var tokens = 26800; tokens <= 32500; tokens += 300) {
            backend.chats = CompactionState.withChat(
              grown.copyWith(context: of(tokens)),
            );
            await deliver(tester);
            await settle(tester);
            apart.add(
              (donutPainter(tester).filled - of(tokens).filled).abs() * around,
            );
          }

          expect(apart, everyElement(lessThan(1)));
        },
      );

      testWidgets("when its context grows by one of its ring's pixels, "
          'then its ring is there on the next frame, and stays.', (
        tester,
      ) async {
        final backend = withSearch(search, thread);
        await openAt(tester, backend, now: now, chat: search.id);
        final around = Donut.pixelsIn(tester.element(find.byType(Donut)));
        final tokens = 31200 + (600000 / around).ceil();

        backend.chats = CompactionState.withChat(
          search.copyWith(
            context: AgentContext(tokens: tokens, window: 600000),
          ),
        );
        await deliver(tester);
        final next = donutPainter(tester).filled;
        final after = await eachFrame(
          tester,
          motionLimit,
          () => donutPainter(tester).filled,
        );

        expect([next, ...after], everyElement(tokens / 600000));
      });

      testWidgets('with reduced motion, '
          'when its context grows to 212k, '
          'then its ring is at 212k on the next frame.', (tester) async {
        setReducedMotion(tester);
        final backend = withSearch(search, thread);
        await openAt(tester, backend, now: now, chat: search.id);

        backend.chats = CompactionState.withChat(
          search.copyWith(
            context: const AgentContext(tokens: 212000, window: 600000),
          ),
        );
        await deliver(tester);
        final next = donutPainter(tester).filled;
        final moving = tester.hasRunningAnimations;

        expect(moving, isFalse);
        expect(next, 212000 / 600000);
      });

      testWidgets('when its context grows to 212k with its popover open, '
          'then its meter fills to 212k within the motion limit.', (
        tester,
      ) async {
        final backend = withSearch(search, thread);
        await openAt(tester, backend, now: now, chat: search.id);
        await openDonut(tester);
        final start = meterFill(tester);

        // A popover laid out from its control reads it again in each frame,
        // which the tester counts as motion: its end is read past the limit.
        backend.chats = CompactionState.withChat(
          search.copyWith(
            context: const AgentContext(tokens: 212000, window: 600000),
          ),
        );
        await deliver(tester);
        await tester.pump(midMotion);
        final filling = meterFill(tester);
        await tester.pump(motionLimit - midMotion);
        final atLimit = meterFill(tester);
        await tester.pump(motionLimit);
        final filled = meterFill(tester);

        expect(filling, inExclusiveRange(start, filled));
        expect(atLimit, filled);
        expect(filled / start, moreOrLessEquals(212000 / 31200));
      });

      group(
        'whose server answers each turn of its idle rule once the test lets it,',
        () {
          testWidgets('when Compact when idle is clicked, '
              'then it shows off at once.', (tester) async {
            final backend = AnsweringLater(
              chats: CompactionState.withChat(search),
              threads: {search.id: thread},
            );
            await openAt(tester, backend, now: now, chat: search.id);
            await openDonut(tester);

            await tester.tap(find.byType(ToggleSwitch));
            await tester.pump();

            expect(ruleOn(tester), isFalse);
          });

          testWidgets(
            'when Compact when idle is clicked and the server refuses, '
            'then it goes back on.',
            (tester) async {
              final backend = AnsweringLater(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);

              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              backend.answers.single.completeError(const Refused('refused'));
              await tester.pump();
              final refusal = tester.takeException();

              expect(
                refusal,
                refusalSaying('refused'),
                reason: 'the refusal, and nothing else, was reported',
              );
              expect(ruleOn(tester), isTrue);
            },
          );

          testWidgets(
            'when Compact when idle is clicked and the server refuses, '
            'then the refusal is reported.',
            (tester) async {
              final backend = AnsweringLater(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);

              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              backend.answers.single.completeError(const Refused('refused'));
              await tester.pump();
              final refusal = tester.takeException();

              expect(refusal, refusalSaying('refused'));
            },
          );

          testWidgets(
            'when Compact when idle is clicked three times, and the server refuses the first after the third, '
            'then it stays off, as the third turned it.',
            (tester) async {
              final backend = AnsweringLater(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);

              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              backend.answers.first.completeError(const Refused('refused'));
              await tester.pump();
              final refusal = tester.takeException();

              expect(
                refusal,
                refusalSaying('refused'),
                reason: 'the refusal, and nothing else, was reported',
              );
              expect(ruleOn(tester), isFalse);
            },
          );

          testWidgets(
            'when Compact when idle is clicked, the popover closed, and the server refuses, '
            'then the refusal alone is reported.',
            (tester) async {
              final backend = AnsweringLater(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);

              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              await closePopover(tester);
              backend.answers.single.completeError(const Refused('refused'));
              await tester.pump();
              final refusal = tester.takeException();

              expect(refusal, refusalSaying('refused'));
            },
          );

          testWidgets(
            'when Compact when idle is clicked, and the popover closed and opened again before the server answers, '
            'then it shows off.',
            (tester) async {
              final backend = AnsweringLater(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);

              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              await closePopover(tester);
              await openDonut(tester);

              expect(ruleOn(tester), isFalse);
            },
          );
        },
      );

      group(
        'whose server answers each turn of its idle rule when the test says, and whose rows come only as the test brings them,',
        () {
          testWidgets(
            'when Compact when idle is clicked twice, and the row that turned it off comes, '
            'then it shows on, as the second turned it.',
            (tester) async {
              final backend = LateRules(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);

              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              backend.chats = CompactionState.withChat(
                search.copyWith(autoCompact: false),
              );
              await deliver(tester);

              expect(ruleOn(tester), isTrue);
            },
          );

          testWidgets(
            'when Compact when idle is clicked twice, the server takes the second, and the row that turned it off comes, '
            'then it shows on, as the second turned it.',
            (tester) async {
              final backend = LateRules(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);

              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              backend.asked.last.answer.complete();
              await deliver(tester);
              backend.chats = CompactionState.withChat(
                search.copyWith(autoCompact: false),
              );
              await deliver(tester);

              expect(ruleOn(tester), isTrue);
            },
          );

          testWidgets(
            'when Compact when idle is clicked twice, the server takes both and the rows turning it off and on come, and then another device turns it off, '
            'then it shows off.',
            (tester) async {
              final backend = LateRules(
                chats: CompactionState.withChat(search),
                threads: {search.id: thread},
              );
              await openAt(tester, backend, now: now, chat: search.id);
              await openDonut(tester);
              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              await tester.tap(find.byType(ToggleSwitch));
              await tester.pump();
              backend.asked.first.answer.complete();
              backend.asked.last.answer.complete();
              backend.chats = CompactionState.withChat(
                search.copyWith(autoCompact: false),
              );
              await deliver(tester);
              backend.chats = CompactionState.withChat(
                search.copyWith(autoCompact: true),
              );
              await deliver(tester);

              backend.chats = CompactionState.withChat(
                search.copyWith(autoCompact: false),
              );
              await deliver(tester);

              expect(ruleOn(tester), isFalse);
            },
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search's cache warm until 16:19:30, and the clock at 15:21, "
    'when its donut is clicked, '
    'then its popover rounds the minutes left up, to 59.',
    (tester) async {
      final search = CompactionState.searchAtRest(
        tokens: 31200,
        window: 600000,
        ended: DateTime(2026, 11, 6, 15, 20),
        warmUntil: DateTime(2026, 11, 6, 16, 19, 30),
        autoCompact: true,
      );
      await openAt(
        tester,
        withSearch(search, CompactionState.searchThread),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: search.id,
      );

      await openDonut(tester);

      expect(inPopover('warm, 59 min left'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's cache gone cold at 13:10, an hour after its turn ended, and the clock at 15:21, "
    'when its donut is clicked, '
    'then its popover says its cache is cold since 13:10.',
    (tester) async {
      final search = CompactionState.searchAtRest(
        tokens: 31200,
        window: 600000,
        ended: DateTime(2026, 11, 6, 12, 10),
        warmUntil: DateTime(2026, 11, 6, 13, 10),
        autoCompact: true,
      );
      await openAt(
        tester,
        withSearch(search, CompactionState.searchThread),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: search.id,
      );

      await openDonut(tester);

      expect(inPopover('cold since 13:10'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's cache gone cold yesterday at 22:40, and the clock at 15:21, "
    'when its donut is clicked, '
    'then its popover says its cache is cold since yesterday.',
    (tester) async {
      final search = CompactionState.searchAtRest(
        tokens: 31200,
        window: 600000,
        ended: DateTime(2026, 11, 5, 21, 40),
        warmUntil: DateTime(2026, 11, 5, 22, 40),
        autoCompact: true,
      );
      await openAt(
        tester,
        withSearch(search, CompactionState.searchThread),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: search.id,
      );

      await openDonut(tester);

      expect(inPopover('cold since yesterday'), findsOneWidget);
    },
  );

  testWidgets("Given Search's first turn still running, its context known, "
      'when its donut is clicked, '
      'then its popover says its cache is cold.', (tester) async {
    final search = TeamState.search.copyWith(
      state: AgentState.working,
      word: 'working',
      context: const AgentContext(tokens: 31200, window: 600000),
    );
    await openAt(
      tester,
      withSearch(search, CompactionState.searchThread),
      now: DateTime(2026, 11, 6, 15, 21),
      chat: search.id,
    );

    await openDonut(tester);

    expect(inPopover('cold'), findsOneWidget);
  });

  group('Given Search at 31k with its idle rule turned off,', () {
    final search = CompactionState.searchAtRest(
      tokens: 31200,
      window: 600000,
      ended: DateTime(2026, 11, 6, 15, 20),
      warmUntil: DateTime(2026, 11, 6, 16, 20),
      autoCompact: false,
    );

    testWidgets('when its donut is clicked, '
        'then its popover has Compact when idle off.', (tester) async {
      await openAt(
        tester,
        withSearch(search, CompactionState.searchThread),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: search.id,
      );

      await openDonut(tester);

      expect(ruleOn(tester), isFalse);
    });

    testWidgets('when the pointer rests on Compact when idle, '
        'then its tip gives the idle rule alone.', (tester) async {
      await openAt(
        tester,
        withSearch(search, CompactionState.searchThread),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: search.id,
      );
      await openDonut(tester);

      await restOn(tester, find.byType(ToggleSwitch));

      expect(
        find.text(
          'Compacts after 50 minutes idle, once the context is over 150k tokens.',
        ),
        findsOneWidget,
      );
    });
  });

  group(
    "Given Search at 212k of Claude's 600k window, at rest since its turn ended at 14:43, its idle rule on, the server timing its compaction for 15:33, and the clock at 15:21, 38 minutes on,",
    () {
      final search = CompactionState.searchAtRest(
        tokens: 212000,
        window: 600000,
        ended: DateTime(2026, 11, 6, 14, 43),
        warmUntil: DateTime(2026, 11, 6, 15, 43),
        autoCompact: true,
        compactsAt: DateTime(2026, 11, 6, 15, 33),
      );
      final now = DateTime(2026, 11, 6, 15, 21);

      testWidgets('when it is open, '
          'then its ring fills darker, in ink-2.', (tester) async {
        await openAt(
          tester,
          withSearch(search, CompactionState.searchThread),
          now: now,
          chat: search.id,
        );

        expect(donutPainter(tester).fill, donutPalette(tester).ink2);
      });

      testWidgets('when the pointer rests on Compact when idle, '
          'then its tip says it compacts in 12 min.', (tester) async {
        await openAt(
          tester,
          withSearch(search, CompactionState.searchThread),
          now: now,
          chat: search.id,
        );
        await openDonut(tester);

        await restOn(tester, find.byType(ToggleSwitch));

        expect(
          find.text(
            'Compacts after 50 minutes idle, once the context is over 150k tokens. Compacts in 12 minutes.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('when its tip shows and a minute passes, '
          'then its tip says it compacts in 11 min.', (tester) async {
        await openAt(
          tester,
          withSearch(search, CompactionState.searchThread),
          now: now,
          chat: search.id,
        );
        await openDonut(tester);

        await restOn(tester, find.byType(ToggleSwitch));
        await tester.pump(const Duration(minutes: 1));
        // Its tip says its new words from the frame after.
        await tester.pump();

        expect(
          find.text(
            'Compacts after 50 minutes idle, once the context is over 150k tokens. Compacts in 11 minutes.',
          ),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given Search at 212k, at rest since its turn ended at 14:30, the server timing no compaction, as when the idle rule's was dropped, and the clock at 15:21, 51 minutes on, "
    'when the pointer rests on Compact when idle, '
    'then its tip says it is not due.',
    (tester) async {
      final search = CompactionState.searchAtRest(
        tokens: 212000,
        window: 600000,
        ended: DateTime(2026, 11, 6, 14, 30),
        warmUntil: DateTime(2026, 11, 6, 15, 30),
        autoCompact: true,
      );
      await openAt(
        tester,
        withSearch(search, CompactionState.searchThread),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: search.id,
      );
      await openDonut(tester);

      await restOn(tester, find.byType(ToggleSwitch));

      expect(
        find.text(
          'Compacts after 50 minutes idle, once the context is over 150k tokens.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Search at 212k, at rest since its turn ended at 14:42:30, its idle rule off, the server timing no compaction, a server that answers a turn of it once the test lets it, and the clock at 15:21, '
    'when Compact when idle is clicked and 45 seconds pass unanswered, '
    'then its tip says the rule is on and not due yet.',
    (tester) async {
      final search = CompactionState.searchAtRest(
        tokens: 212000,
        window: 600000,
        ended: DateTime(2026, 11, 6, 14, 42, 30),
        warmUntil: DateTime(2026, 11, 6, 16, 20),
        autoCompact: false,
      );
      final backend = AnsweringLater(
        chats: CompactionState.withChat(search),
        threads: {search.id: CompactionState.searchThread},
      );
      await openAt(
        tester,
        backend,
        now: DateTime(2026, 11, 6, 15, 21),
        chat: search.id,
      );
      await openDonut(tester);

      await tester.tap(find.byType(ToggleSwitch));
      await tester.pump();
      await tester.pump(const Duration(seconds: 45));

      expect(
        findTip(
          'Compacts after 50 minutes idle, once the context is over 150k tokens.',
        ),
        findsOneWidget,
      );
    },
  );

  group("Given Search's Codex implementer at 90k of its 272k window,", () {
    final implementer = TeamState.implementer.copyWith(
      context: const AgentContext(tokens: 90000, window: 272000),
    );

    testWidgets('when its donut is clicked, '
        'then its popover reads Context, 90k of 272k.', (tester) async {
      await openAt(
        tester,
        FakeBackend(chats: CompactionState.withChat(implementer)),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: implementer.id,
      );

      await openDonut(tester);

      expect(inPopover('90k of 272k'), findsOneWidget);
    });

    testWidgets('when its donut is clicked, '
        'then its popover has neither the cache nor Compact when idle.', (
      tester,
    ) async {
      await openAt(
        tester,
        FakeBackend(chats: CompactionState.withChat(implementer)),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: implementer.id,
      );

      await openDonut(tester);

      expect(inPopover('Cache'), findsNothing);
      expect(find.byType(ToggleSwitch), findsNothing);
    });

    testWidgets('when its donut is clicked, '
        "then its popover has Compact now at its foot's end.", (tester) async {
      await openAt(
        tester,
        FakeBackend(chats: CompactionState.withChat(implementer)),
        now: DateTime(2026, 11, 6, 15, 21),
        chat: implementer.id,
      );

      await openDonut(tester);

      expect(compactNow, findsOneWidget);
      expect(
        tester.getCenter(compactNow).dx,
        greaterThan(tester.getCenter(find.byType(PopPanel)).dx),
      );
    });
  });

  group(
    "Given Search at 212k, on a model Claude's settings give no window, its cache warm for the hour after 15:20, its idle rule on, and the clock at 15:21,",
    () {
      final search = CompactionState.searchAtRest(
        tokens: 212000,
        window: null,
        ended: DateTime(2026, 11, 6, 15, 20),
        warmUntil: DateTime(2026, 11, 6, 16, 20),
        autoCompact: true,
      );
      final thread = TeamState.searchThread;
      final now = DateTime(2026, 11, 6, 15, 21);

      testWidgets('when it is open, '
          'then 212k sits beside Send, with no ring.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        final count = find.descendant(
          of: find.byType(ContextDonut),
          matching: find.text('212k'),
        );
        expect(count, findsOneWidget);
        expect(
          tester.getRect(count).right,
          lessThan(tester.getRect(find.byType(SendButton)).left),
        );
        expect(find.byType(Donut), findsNothing);
      });

      testWidgets('when a screen reader reads its context, '
          'then it says Context, 212k.', (tester) async {
        final semantics = tester.ensureSemantics();
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        final value = find.semantics.byLabel('Context').evaluate().single.value;
        semantics.dispose();

        expect(value, '212k');
      });

      testWidgets(
        'when its count is clicked, '
        "then its popover reads Context, 212k, and that Claude's settings set no window for this model.",
        (tester) async {
          await openAt(
            tester,
            withSearch(search, thread),
            now: now,
            chat: search.id,
          );

          await openDonut(tester);

          expect(inPopover('Context'), findsOneWidget);
          expect(inPopover('212k'), findsOneWidget);
          expect(
            inPopover("Claude's settings set no window for this model."),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its count is clicked, '
          'then its popover has no meter.', (tester) async {
        await openAt(
          tester,
          withSearch(search, thread),
          now: now,
          chat: search.id,
        );

        await openDonut(tester);

        expect(find.byType(ContextMeter), findsNothing);
      });

      testWidgets(
        'when its count is clicked, '
        'then its popover keeps its cache, Compact when idle and Compact now.',
        (tester) async {
          await openAt(
            tester,
            withSearch(search, thread),
            now: now,
            chat: search.id,
          );

          await openDonut(tester);

          expect(inPopover('warm, 59 min left'), findsOneWidget);
          expect(find.byType(ToggleSwitch), findsOneWidget);
          expect(compactNow, findsOneWidget);
        },
      );
    },
  );

  testWidgets("Given Search, whose context the server doesn't know yet, "
      'when it is open, '
      'then no donut sits beside Send.', (tester) async {
    await openAt(
      tester,
      FakeBackend(chats: TeamState.atRest),
      now: DateTime(2026, 11, 6, 15, 21),
      chat: TeamState.search.id,
    );

    expect(find.byType(ContextDonut), findsNothing);
  });

  group("Given Search open, whose context the server doesn't know yet,", () {
    final learnt = CompactionState.searchAtRest(
      tokens: 31200,
      window: 600000,
      ended: DateTime(2026, 11, 6, 15, 20),
      warmUntil: DateTime(2026, 11, 6, 16, 20),
      autoCompact: true,
    );

    testWidgets('when the server learns it, '
        'then the donut fades in beside Send within the motion limit.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: TeamState.atRest);
      await openAt(
        tester,
        backend,
        now: DateTime(2026, 11, 6, 15, 21),
        chat: TeamState.search.id,
      );

      backend.chats = CompactionState.withChat(learnt);
      await deliver(tester);
      await tester.pump(midMotion);
      final fading = opacityOf(tester, find.byType(ContextDonut));
      final remaining = await settle(tester);
      final shown = opacityOf(tester, find.byType(ContextDonut));

      expect(fading, inExclusiveRange(0, 1));
      expect(shown, 1);
      expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
    });

    testWidgets('with reduced motion, '
        'when the server learns it, '
        'then the donut is whole beside Send on the next frame.', (
      tester,
    ) async {
      setReducedMotion(tester);
      final backend = FakeBackend(chats: TeamState.atRest);
      await openAt(
        tester,
        backend,
        now: DateTime(2026, 11, 6, 15, 21),
        chat: TeamState.search.id,
      );

      backend.chats = CompactionState.withChat(learnt);
      await deliver(tester);
      final next = opacityOf(tester, find.byType(ContextDonut));
      final moving = tester.hasRunningAnimations;

      expect(moving, isFalse);
      expect(next, 1);
    });
  });
}
