import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show answering;

import '../support/decision_fixtures.dart';

// Your acts on their way (A425): what one sets shows over what the server
// tells from the frame you act, beside what the server tells meanwhile,
// until the server answered it and told what it set; one refused takes back
// its own part alone.

/// P8 as the window shows it from [container].
Decision p8In(ProviderContainer container) => container
    .read(decisionsProvider)
    .value!
    .singleWhere((each) => each.id == DecisionsPage.p8.id);

/// [container]'s acts.
Acts actsIn(ProviderContainer container) =>
    container.read(actsProvider.notifier);

/// Your answer of [options] to P8, waiting on you, as its field gives it.
Touch<Decision> answerOfP8(List<String> options) =>
    answering(DecisionsPage.p8.id, [
      for (final option in DecisionsPage.p8View.options)
        if (options.contains(option.id))
          TitledOption(option.id, option.title ?? ''),
    ], withNotes: false);

/// P8 marked with a reply you haven't seen, an act on it beside an answer.
final Touch<Decision> seeingP8 = Touch(
  decisionActs,
  DecisionsPage.p8.id,
  makes: (held) => held.copyWith(replyUnseen: false),
  shows: (held) => !held.replyUnseen,
);

/// A window following [backend]'s decisions, once their first list came.
Future<ProviderContainer> following(FakeBackend backend) async {
  final container = ProviderContainer(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  addTearDown(container.dispose);
  container.listen(decisionsProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

void main() {
  group(
    'Given P8 waiting on you, and your answer of A to it on its way, its send saying that it waits for the server,',
    () {
      late ProviderContainer container;
      late Completer<String> answer;

      setUp(() async {
        container = await following(
          DecisionsPage.backend(decisions: [DecisionsPage.p8]),
        );
        answer = Completer<String>();
        actsIn(container).actThatWaits(
          [
            answerOfP8(const ['A']),
          ],
          (waits) {
            waits();
            return answer.future;
          },
        ).ignore();
      });

      bool late() => lateIn(
        container.read(actsProvider),
        decisionActs,
        DecisionsPage.p8.id,
      );

      test('when nothing more is heard of the server, '
          'then it is late, before its wait passed (A568).', () {
        expect(late(), isTrue);
      });

      test('when the server answers it, '
          'then it is late no more.', () async {
        answer.complete('A');
        await pumpEventQueue();

        expect(late(), isFalse);
      });
    },
  );

  group('Given P8 waiting on you, and your answer of A to it on its way,', () {
    late FakeBackend backend;
    late ProviderContainer container;
    late Completer<String> answer;

    setUp(() async {
      backend = DecisionsPage.backend(decisions: [DecisionsPage.p8]);
      container = await following(backend);
      answer = Completer<String>();
      actsIn(container).act([
        answerOfP8(const ['A']),
      ], () => answer.future).ignore();
    });

    test('when the window reads it, '
        'then P8 waits on its agent with A.', () {
      expect(
        (
          waitsOn: p8In(container).waitsOn,
          answered: [
            for (final option in p8In(container).answered!) option.id,
          ].join(', '),
        ),
        (waitsOn: WaitsOn.agent, answered: 'A'),
      );
    });

    test('when the server refuses it, '
        'then P8 waits on you again.', () async {
      answer.completeError(const Refused('settled meanwhile'));
      await pumpEventQueue();

      expect(
        (waitsOn: p8In(container).waitsOn, answered: p8In(container).answered),
        (waitsOn: DecisionsPage.p8.waitsOn, answered: null),
      );
    });

    test('when the server tells P8 at version 2 meanwhile, '
        'then P8 is at version 2, waiting on its agent with A.', () async {
      backend.decisions = [DecisionsPage.p8.copyWith(latestVersion: 2)];
      await pumpEventQueue();

      expect(
        (
          version: p8In(container).latestVersion,
          waitsOn: p8In(container).waitsOn,
        ),
        (version: 2, waitsOn: WaitsOn.agent),
      );
    });

    test('when the server answers it and tells P8 as it set it, '
        'then no act is on its way.', () async {
      answer.complete('A');
      backend.decisions = [
        DecisionsPage.p8.copyWith(
          waitsOn: () => WaitsOn.agent,
          answered: () => const [TitledOption('A', 'Docked, with Pop out')],
        ),
      ];
      await pumpEventQueue();

      expect(container.read(actsProvider), isEmpty);
    });

    test('when the server answers it but tells P8 as it was, '
        'then P8 still waits on its agent with A.', () async {
      answer.complete('A');
      backend.decisions = [DecisionsPage.p8.copyWith(latestVersion: 2)];
      await pumpEventQueue();

      expect(p8In(container).waitsOn, WaitsOn.agent);
    });
  });

  group(
    'Given P8 waiting on you, its reply unseen, an act marking it seen and your answer of A on their way,',
    () {
      late ProviderContainer container;
      late Completer<void> seen;
      late Completer<String> answer;

      setUp(() async {
        container = await following(
          DecisionsPage.backend(
            decisions: [DecisionsPage.p8.copyWith(replyUnseen: true)],
          ),
        );
        seen = Completer<void>();
        answer = Completer<String>();
        final acts = actsIn(container);
        acts.act([seeingP8], () => seen.future).ignore();
        acts.act([
          answerOfP8(const ['A']),
        ], () => answer.future).ignore();
      });

      test('when the server refuses the answer, '
          'then P8 waits on you, its reply seen.', () async {
        answer.completeError(const Refused('settled meanwhile'));
        await pumpEventQueue();

        expect(
          (
            waitsOn: p8In(container).waitsOn,
            unseen: p8In(container).replyUnseen,
          ),
          (waitsOn: DecisionsPage.p8.waitsOn, unseen: false),
        );
      });
    },
  );
}
