import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import 'compaction_test.dart' show restOn;

// The agent's card (picker.md; design page 12): nothing names the model at
// rest; the header's avatar names it as you rest on it, and opens its card,
// two rows, its models and its efforts, a click on either picking it. A pick
// made while the agent works waits for its turn's end, with a ring on the
// avatar; then a line in the chat says it.

/// The open chat's agent's avatar, in its header.
final agentAvatar = find.byType(AgentAvatar);

/// What [finder] finds in the agent's card.
Finder inCard(Finder finder) =>
    find.descendant(of: find.byType(AgentCard), matching: finder);

/// The open card's rows, an agent's or a new chat's: its models, then its
/// efforts.
List<Tabs<String?>> rowsOf(WidgetTester tester) => tester
    .widgetList<Tabs<String?>>(
      find.descendant(
        of: find.byType(RunsOnRows),
        matching: find.byType(Tabs<String?>),
      ),
    )
    .toList();

/// The tab that reads [label] in the card.
Finder tabOf(String label) => inCard(find.text(label));

/// The mark under the chosen tab of the card's efforts' row.
Finder get effortMark => inCard(find.byType(TabMark)).last;

/// How opaque the ring on the header's avatar is drawn.
double ringOf(WidgetTester tester) => opacityOf(tester, find.byType(PickRing));

/// How many lines of the thread say [what].
int linesSaying(String what) => find
    .byWidgetPredicate((widget) => widget is InfoLineRow && widget.what == what)
    .evaluate()
    .length;

/// Starts the app at the page's time on [backend], and opens Design pages.
Future<void> openDesignPages(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend, clock: drawingClock(PickerPage.now));
  await showChat(tester, PickerPage.designPages.id);
}

/// Clicks the header's avatar, and waits for its card to have grown.
Future<void> openCard(WidgetTester tester) async {
  await tester.tap(agentAvatar);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Clicks the tab that reads [label] in the card, and lets the server's
/// answer and its row come.
Future<void> pick(WidgetTester tester, String label) async {
  await tester.tap(tabOf(label));
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// A backend whose server answers each pick once the test lets it, in
/// [answers], which can refuse it instead; then as [FakeBackend] does.
class PickingLater extends FakeBackend {
  PickingLater({super.chats, super.threads, super.clock});

  /// The answer to each pick asked for, in order.
  final answers = <Completer<void>>[];

  @override
  Future<void> pick(ChatId chat, RunsOn runsOn) async {
    final answer = Completer<void>();
    answers.add(answer);
    await answer.future;
    await super.pick(chat, runsOn);
  }
}

/// Ends Design pages' turn on [backend], as the server does: its agent at
/// rest, and the pick that waited applied.
void endTurn(FakeBackend backend) {
  backend.chats = [
    for (final chat in backend.chats)
      chat.id == PickerPage.designPages.id
          ? chat.copyWith(state: AgentState.idle, word: 'idle')
          : chat,
  ];
  backend.applyPick(PickerPage.designPages.id);
}

void main() {
  group(
    "Given Design pages open at rest, herdr's coordinator on Claude running Opus · max, on the desktop,",
    () {
      testWidgets('when it is open, '
          'then nothing on the screen names its model.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        expect(find.textContaining('Opus'), findsNothing);
      });

      testWidgets('when the pointer rests on its avatar, '
          'then its tip says coordinator · Claude · Opus · max.', (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await restOn(tester, agentAvatar);

        expect(find.text('coordinator · Claude · Opus · max'), findsOneWidget);
      });

      testWidgets('when its avatar is clicked, '
          'then its card names coordinator, and Claude after it.', (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await openCard(tester);

        expect(
          tester.getTopLeft(inCard(find.text('coordinator'))).dx,
          lessThan(tester.getTopLeft(inCard(find.text('Claude'))).dx),
        );
      });

      testWidgets('when its avatar is clicked, '
          "then the card's first row is Claude's models, Opus marked.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await openCard(tester);

        final models = rowsOf(tester).first;
        expect(
          [models.values, models.chosen],
          [
            ['Haiku', 'Sonnet', 'Opus', 'Fable'],
            'Opus',
          ],
        );
      });

      testWidgets('when its avatar is clicked, '
          "then the card's second row is Claude's efforts, max marked.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await openCard(tester);

        final efforts = rowsOf(tester).last;
        expect(
          [efforts.values, efforts.chosen],
          [
            ['low', 'medium', 'high', 'xhigh', 'max'],
            'max',
          ],
        );
      });

      testWidgets(
        'when its avatar is clicked, '
        'then the card says a pick counts from its next turn, other chats keeping theirs.',
        (tester) async {
          await openDesignPages(
            tester,
            PickerPage.backend(PickerPage.designPages),
          );

          await openCard(tester);

          expect(
            inCard(find.text('From its next turn. Other chats keep theirs.')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its avatar is clicked, '
          'then the card stands under the avatar, out past its left edge.', (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await openCard(tester);

        final avatar = tester.getRect(agentAvatar);
        final card = tester.getRect(find.byType(AgentCard));
        expect(
          (card.top > avatar.bottom, card.left < avatar.left),
          (true, true),
        );
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          'then the server is asked to run it on Opus · high.', (tester) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'high');

        expect(backend.picks, [
          (PickerPage.designPages.id, const RunsOn('Opus', 'high')),
        ]);
      });

      testWidgets('when its avatar is clicked and Sonnet is clicked, '
          'then the server is asked to run it on Sonnet · max.', (
        tester,
      ) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'Sonnet');

        expect(backend.picks, [
          (PickerPage.designPages.id, const RunsOn('Sonnet', 'max')),
        ]);
      });

      testWidgets('when its avatar is clicked and max, marked, is clicked, '
          'then the server is asked nothing.', (tester) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'max');

        expect(backend.picks, isEmpty);
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          'then the card stays open, high marked.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await pick(tester, 'high');

        expect(rowsOf(tester).last.chosen, 'high');
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          'then one line in its thread says Opus · high from here.', (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await pick(tester, 'high');

        expect(linesSaying('Opus · high from here'), 1);
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          'then its avatar wears no ring.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await pick(tester, 'high');

        expect(ringOf(tester), 0);
      });

      testWidgets('when its avatar is clicked, '
          'then the card starts growing from the avatar.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await tester.tap(agentAvatar);
        await tester.pump();
        final started = moving(tester);
        await tester.pump(midMotion);

        expect(
          (
            started,
            grownOf(tester, find.byType(AgentCard)) > 0 &&
                grownOf(tester, find.byType(AgentCard)) < 1,
          ),
          (true, true),
        );
      });

      testWidgets('when its avatar is clicked, '
          'then the card has grown whole within 300 ms.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await tester.tap(agentAvatar);
        await tester.pump();
        final moved = await settle(tester);

        expect(
          (moved <= motionLimit, grownOf(tester, find.byType(AgentCard))),
          (true, 1.0),
        );
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          "then the efforts' mark starts sliding from max to high.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);
        final from = tester.getRect(effortMark).center.dx;
        final to = tester.getRect(tabOf('high')).center.dx;

        await tester.tap(tabOf('high'));
        await tester.pump();
        await tester.pump(midMotion);

        final at = tester.getRect(effortMark).center.dx;
        expect(at < from && at > to, true);
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          "then the efforts' mark has come under high within 300 ms.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(
          tester.getRect(effortMark).center.dx,
          moreOrLessEquals(tester.getRect(tabOf('high')).center.dx),
        );
      });
    },
  );

  group(
    'Given Design pages open at rest on Opus · max, on the desktop, under reduced motion,',
    () {
      testWidgets('when its avatar is clicked, '
          'then one frame shows the card whole, and nothing moves.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await tester.tap(agentAvatar);
        await tester.pump();
        await tester.pump();

        expect(
          (grownOf(tester, find.byType(AgentCard)), moving(tester)),
          (1.0, false),
        );
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          "then one frame brings the efforts' mark under high.", (
        tester,
      ) async {
        setReducedMotion(tester);
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();
        await tester.pump();

        expect(
          tester.getRect(effortMark).center.dx,
          moreOrLessEquals(tester.getRect(tabOf('high')).center.dx),
        );
      });
    },
  );

  group(
    'Given Design pages open at rest on Opus · max, with a server that answers a pick only when let, on the desktop,',
    () {
      late PickingLater backend;

      setUp(
        () => backend = PickingLater(
          chats: [PickerPage.designPages, ...PickerPage.others],
          threads: {PickerPage.designPages.id: PickerPage.thread},
          clock: drawingClock(PickerPage.now),
        ),
      );

      testWidgets('when high is picked in its card, '
          'then its card marks high before the server answers.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();

        expect(rowsOf(tester).last.chosen, 'high');
      });

      testWidgets('when high is picked in its card and the server refuses, '
          'then its card marks max again, and the refusal is reported.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();
        backend.answers.single.completeError(StateError('refused'));
        await deliver(tester);
        await tester.pump(motionLimit);
        final refusal = tester.takeException();

        expect(rowsOf(tester).last.chosen, 'max');
        expect(
          refusal,
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'refused',
          ),
        );
      });
    },
  );

  group('Given Design pages open at work on Opus · max, on the desktop,', () {
    testWidgets('when high is picked in its card, '
        'then the server is asked to run it on Opus · high.', (tester) async {
      final backend = PickerPage.backend(PickerPage.working);
      await openDesignPages(tester, backend);
      await openCard(tester);

      await pick(tester, 'high');

      expect(backend.picks, [
        (PickerPage.designPages.id, const RunsOn('Opus', 'high')),
      ]);
    });

    testWidgets('when high is picked in its card, '
        'then its avatar wears the ring.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);

      await pick(tester, 'high');

      expect(ringOf(tester), 1);
    });

    testWidgets('when high is picked in its card, '
        'then the ring starts fading in.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);

      await tester.tap(tabOf('high'));
      await deliver(tester);
      await tester.pump(midMotion);

      expect(ringOf(tester) > 0 && ringOf(tester) < 1, true);
    });

    testWidgets('when high is picked in its card, '
        'then no line comes into its thread yet.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);

      await pick(tester, 'high');

      expect(linesSaying('Opus · high from here'), 0);
    });

    testWidgets(
      'when high is picked in its card and the pointer rests on its avatar, '
      'then its tip says Opus · high from its next turn, and Opus · max until then.',
      (tester) async {
        await openDesignPages(tester, PickerPage.backend(PickerPage.working));
        await openCard(tester);
        await pick(tester, 'high');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(motionLimit);

        await restOn(tester, agentAvatar);

        expect(
          find.text('Opus · high from its next turn · Opus · max until then'),
          findsOneWidget,
        );
      },
    );

    testWidgets('when high and after it max are picked in its card, '
        'then its avatar wears no ring.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);
      await pick(tester, 'high');

      await pick(tester, 'max');

      expect(ringOf(tester), 0);
    });
  });

  group(
    'Given Design pages at work, with Opus · high picked to run on from its next turn, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PickerPage.backend(
          PickerPage.working.copyWith(pick: const RunsOn('Opus', 'high')),
        ),
      );

      testWidgets('when it is open, '
          "then its card marks the pick's high.", (tester) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(rowsOf(tester).last.chosen, 'high');
      });

      testWidgets('when its turn ends, '
          'then one line in its thread says Opus · high from here.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        await settle(tester);

        expect(linesSaying('Opus · high from here'), 1);
      });

      testWidgets('when its turn ends, '
          'then its avatar wears no ring.', (tester) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        await settle(tester);

        expect(ringOf(tester), 0);
      });

      testWidgets('when its turn ends, '
          'then the ring starts fading out.', (tester) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(ringOf(tester) > 0 && ringOf(tester) < 1, true);
      });

      testWidgets('when its turn ends, '
          'then the ring has gone within 300 ms.', (tester) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        final moved = await settle(tester);

        expect((moved <= motionLimit, ringOf(tester)), (true, 0.0));
      });
    },
  );

  testWidgets(
    'Given Design pages at work, with Opus · high picked to run on from its next turn, on the desktop, under reduced motion, '
    'when its turn ends, '
    'then one frame takes the ring away.',
    (tester) async {
      setReducedMotion(tester);
      final backend = PickerPage.backend(
        PickerPage.working.copyWith(pick: const RunsOn('Opus', 'high')),
      );
      await openDesignPages(tester, backend);

      endTurn(backend);
      await deliver(tester);
      await tester.pump();

      expect(ringOf(tester), 0);
    },
  );

  group(
    'Given Design pages paused, with Opus · high picked to run on from its resume, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PickerPage.backend(
          PickerPage.designPages.copyWith(
            agentId: null,
            pausedAt: DateTime(2026, 11, 12, 16, 10),
            pick: const RunsOn('Opus', 'high'),
          ),
        ),
      );

      testWidgets(
        'when the pointer rests on its avatar, '
        'then its tip says Opus · high from its resume, and Opus · max until then.',
        (tester) async {
          await openDesignPages(tester, backend);

          await restOn(tester, agentAvatar);

          expect(
            find.text('Opus · high from its resume · Opus · max until then'),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its avatar is clicked, '
          'then the card says a pick counts from its resume.', (tester) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(
          inCard(find.text('From its resume. Other chats keep theirs.')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Design pages open at rest on Opus · max, a server that lists no agent's models yet, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.designPages)
              ..models = const [],
      );

      testWidgets('when its avatar is clicked, '
          'then no card opens.', (tester) async {
        await openDesignPages(tester, backend);

        await tester.tap(agentAvatar);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(find.byType(AgentCard), findsNothing);
      });

      testWidgets('when the pointer rests on its avatar, '
          'then its tip says coordinator · Claude · Opus · max.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await restOn(tester, agentAvatar);

        expect(find.text('coordinator · Claude · Opus · max'), findsOneWidget);
      });
    },
  );
}
