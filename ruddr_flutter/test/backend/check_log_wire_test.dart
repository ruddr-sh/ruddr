import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart' show ServerLacks;
import 'package:ruddr_flutter/src/backend/backend.dart' show CheckTold;
import 'package:ruddr_flutter/src/model/check_log.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review_checks.dart';

import '../support/fake_api.dart';
import 'reviews_wire_test.dart' show first, reviewPage;
import 'server_backend_test.dart' show backendOver;

// What a check of a review does and its log, on the wire (S970; A750).

final _began = DateTime.utc(2026, 7, 21, 9);

void main() {
  group('Given a review whose check job/1 the app watches,', () {
    late FakeApi api;
    late List<CheckTold> told;

    setUp(() async {
      api = FakeApi();
      told = [];
      final watch = backendOver(
        api,
      ).watchReviewCheck(const PageId(reviewPage), 'job/1').listen(told.add);
      addTearDown(watch.cancel);
      await pumpEventQueue();
    });

    test(
      'when the server says it failed, its log kept and its base passing, '
      'then its step, its log and its base come, with the last lines of that step.',
      () async {
        api.checkWatches.single.add(
          wire.ReviewCheckEvent(
            kind: wire.ReviewCheckEventKind.check,
            check: wire.ReviewCheck(
              id: 'job/1',
              commit: first,
              steps: [
                wire.ReviewCheckStep(
                  number: 7,
                  name: 'Run the tests',
                  state: wire.ReviewChecksState.failed,
                  startedAt: _began,
                  endedAt: _began.add(const Duration(minutes: 2)),
                  runs: 'dart test',
                  firstLine: 31,
                  lastLine: 140,
                ),
              ],
              log: wire.ReviewCheckLog(
                state: wire.ReviewCheckLogState.kept,
                firstLine: 1,
                lastLine: 160,
              ),
              onBase: wire.ReviewCheckOnBase.passed,
            ),
            lines: wire.ReviewCheckLines(
              first: 140,
              lines: [
                wire.ReviewCheckLine(
                  text: 'Process completed with exit code 1.',
                  mark: wire.ReviewCheckMark.error,
                ),
              ],
            ),
          ),
        );
        await pumpEventQueue();

        final (:check, :lines) = told.single;
        expect(
          {'check': check, 'first': lines?.first, 'lines': lines?.lines},
          {
            'check': CheckRead(
              id: 'job/1',
              commit: first,
              steps: [
                CheckStep(
                  number: 7,
                  name: 'Run the tests',
                  state: ReviewChecksState.failed,
                  startedAt: _began,
                  endedAt: _began.add(const Duration(minutes: 2)),
                  runs: 'dart test',
                  firstLine: 31,
                  lastLine: 140,
                ),
              ],
              log: const CheckLog(
                state: CheckLogState.kept,
                firstLine: 1,
                lastLine: 160,
              ),
              onBase: CheckOnBase.passed,
            ),
            'first': 140,
            'lines': const [
              CheckLogLine(
                'Process completed with exit code 1.',
                mark: CheckLineMark.error,
              ),
            ],
          },
        );
      },
    );

    test(
      'when the server says how its base and a line stand in words the app has none for, '
      'then nothing is said of either.',
      () async {
        api.checkWatches.single.add(
          wire.ReviewCheckEvent(
            kind: wire.ReviewCheckEventKind.check,
            check: wire.ReviewCheck(
              id: 'job/1',
              steps: [],
              log: wire.ReviewCheckLog(state: wire.ReviewCheckLogState.kept),
              onBase: wire.ReviewCheckOnBase.unknown,
            ),
            lines: wire.ReviewCheckLines(
              first: 1,
              lines: [
                wire.ReviewCheckLine(
                  text: 'station kestrel',
                  mark: wire.ReviewCheckMark.unknown,
                ),
              ],
            ),
          ),
        );
        await pumpEventQueue();

        expect(
          (told.single.check.onBase, told.single.lines?.lines.single.mark),
          (null, null),
        );
      },
    );
  });

  test('Given a server from before logs, '
      'when the app watches a check of a review, '
      'then it hears that the server lacks them.', () async {
    final api = FakeApi()..lacks.add('reviews.watchCheck');

    final watched = backendOver(
      api,
    ).watchReviewCheck(const PageId(reviewPage), 'job/1').first;

    await expectLater(watched, throwsA(isA<ServerLacks>()));
  });
}
