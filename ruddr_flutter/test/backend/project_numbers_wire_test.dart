import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/project_numbers.dart';
import 'package:ruddr_flutter/src/shell/project_numbers.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

/// The event telling a project's numbers, as S621's server does: all of
/// them, [work] and [printed] null while it doesn't know them.
wire.ProjectNumbersEvent told(
  wire.ProjectNumbersEventKind kind, {
  required int pages,
  required int decisions,
  required int? work,
  required bool? printed,
}) => wire.ProjectNumbersEvent(
  kind: kind,
  numbers: wire.ProjectNumbers(
    pages: pages,
    decisions: decisions,
    work: work,
    printed: printed,
  ),
);

/// A project's numbers on the wire (S621's projects.watchNumbers), as the
/// rail reads them (A440).
void main() {
  group("Given project 3's numbers watched from the server,", () {
    late FakeApi api;
    late List<ProjectNumbers?> heard;
    late bool ended;

    setUp(() async {
      api = FakeApi();
      heard = [];
      ended = false;
      final watch = backendOver(api)
          .watchProjectNumbers(const ProjectId(3))
          .listen(heard.add, onDone: () => ended = true);
      addTearDown(watch.cancel);
      await pumpEventQueue();
    });

    test('when the server tells them, and again as a page comes to wait, '
        'then the app has each.', () async {
      api.numbersStreams[3]!.single
        ..add(
          told(
            wire.ProjectNumbersEventKind.snapshot,
            pages: 1,
            decisions: 4,
            work: null,
            printed: null,
          ),
        )
        ..add(
          told(
            wire.ProjectNumbersEventKind.changed,
            pages: 2,
            decisions: 4,
            work: 5,
            printed: true,
          ),
        );
      await pumpEventQueue();

      expect(heard, const [
        ProjectNumbers(pages: 1, decisions: 4),
        ProjectNumbers(pages: 2, decisions: 4, work: 5, printed: true),
      ]);
    });

    test('when the connection drops, '
        'then the app watches them again.', () async {
      await api.numbersStreams[3]!.single.close();
      await pumpEventQueue();

      expect(api.numbersStreams[3], hasLength(2));
    });

    test('when the server is one from before them, '
        'then the app hears that it counts none, and asks no more.', () async {
      api.numbersStreams[3]!.single.add(null);
      await api.numbersStreams[3]!.single.close();
      await pumpEventQueue();

      expect(
        [heard, ended, api.numbersStreams[3]!.length],
        [
          [null],
          true,
          1,
        ],
      );
    });
  });

  group(
    "Given project 3's row in the rail counting 5 of its work and dotted for a terminal's print, as the server told them,",
    () {
      late FakeApi api;
      late ProviderSubscription<int> work;
      late ProviderSubscription<bool> printed;

      setUp(() async {
        api = FakeApi();
        final container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        addTearDown(container.dispose);
        work = container.listen(
          projectWorkWaitingProvider(const ProjectId(3)),
          (_, _) {},
        );
        printed = container.listen(
          projectTerminalsUnseenProvider(const ProjectId(3)),
          (_, _) {},
        );
        await pumpEventQueue();
        api.numbersStreams[3]!.single.add(
          told(
            wire.ProjectNumbersEventKind.snapshot,
            pages: 2,
            decisions: 4,
            work: 5,
            printed: true,
          ),
        );
        await pumpEventQueue();
      });

      test(
        'when the server starts again, and tells its numbers before it has read its work or its terminals, '
        'then the row counts 5 and is dotted still.',
        () async {
          await api.numbersStreams[3]!.single.close();
          await pumpEventQueue();
          api.numbersStreams[3]!.last.add(
            told(
              wire.ProjectNumbersEventKind.snapshot,
              pages: 1,
              decisions: 4,
              work: null,
              printed: null,
            ),
          );
          await pumpEventQueue();

          expect([work.read(), printed.read()], [5, true]);
        },
      );
    },
  );
}
