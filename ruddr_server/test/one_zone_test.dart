import 'dart:async';

import 'package:ruddr_server/src/one_zone.dart';
import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver;
import 'package:test/test.dart';

import 'hc/support/waits.dart';

/// The one zone the server lives in (S971; [inOneZone]): an error nobody hears
/// is logged, and ends nothing.
void main() {
  group('Given work run in the server\'s zone, its log read,', () {
    late List<String> said;

    setUp(() => said = []);

    test(
      'when a timer it set going throws, which nobody waits for, '
      'then its log says the error and where it began, and the work goes on.',
      () async {
        final ended = Completer<String>();

        await inOneZone(() async {
          Timer.run(_breaks);
          Timer.run(() => ended.complete('went on'));
        }, log: said.add);
        final went = await untilDone(ended.future, 'the work to go on');

        expect(
          [went, said],
          [
            'went on',
            [
              allOf(
                startsWith('an error nobody heard: Bad state: the mast broke'),
                contains('_breaks'),
              ),
            ],
          ],
        );
      },
    );

    test(
      'when a read it set going, which nobody waits for, is ended by the server\'s stop, '
      'then its log says nothing of it, and the work goes on.',
      () async {
        final ended = Completer<String>();

        await inOneZone(() async {
          Timer.run(() => throw ReadsOver());
          Timer.run(() => ended.complete('went on'));
        }, log: said.add);
        final went = await untilDone(ended.future, 'the work to go on');

        expect([went, said], ['went on', isEmpty]);
      },
    );

    test(
      'when it fails before it gives a future, '
      'then who awaits it hears the error, and its log says nothing.',
      () async {
        Object? heard;

        try {
          await untilDone(
            inOneZone<void>(
              () => throw StateError('the mast broke'),
              log: said.add,
            ),
            'the work to fail',
          );
        } on StateError catch (error) {
          heard = error.message;
        }

        expect([heard, said], ['the mast broke', isEmpty]);
      },
    );

    test(
      'when it fails, '
      'then who awaits it hears the error, and its log says nothing.',
      () async {
        Object? heard;

        try {
          await inOneZone<void>(
            () async => throw StateError('the mast broke'),
            log: said.add,
          );
        } on StateError catch (error) {
          heard = error.message;
        }

        expect([heard, said], ['the mast broke', isEmpty]);
      },
    );
  });
}

Never _breaks() => throw StateError('the mast broke');
