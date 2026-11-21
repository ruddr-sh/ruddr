import 'dart:async';

import 'package:ruddr_server/src/agents/owner_voice.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// What a call in your voice hands on runs after its reply (S155): and so
/// does what work it started hands on later, once that reply has gone, as
/// a review it opened following its branch.
void main() {
  withServerpod('After your reply', (sessionBuilder, _) {
    group(
      'Given a call in your voice that started work going on after its reply,',
      () {
        late Completer<void> nextStep;
        late List<String> ran;

        setUpAll(() async {
          ran = [];
          nextStep = Completer<void>();
          await OwnerVoice().speak(sessionBuilder.build(), () async {
            unawaited(
              nextStep.future.then(
                (_) => OwnerVoice.afterReply(() => ran.add('its line told')),
              ),
            );
          });
        });

        group('when that work hands a job on, its call\'s reply gone,', () {
          setUpAll(() async {
            nextStep.complete();
            await until(() => ran.isNotEmpty, what: 'the job to run');
          });

          test('then the job runs.', () {
            expect(ran, ['its line told']);
          });
        });
      },
    );
  });
}
