import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';

/// A review's texts by blob, before their colours (S172; review-speed/p1,
/// 5): each file names its blobs at its ends, and `reviews.texts` gives
/// their texts, each read from git once, then from memory, never waiting
/// for its language's server. Sled is served by the tests' fake server.
void main() {
  withServerpod('A review\'s texts by blob', (sessionBuilder, endpoints) {
    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "HOLD" rather than 1, adds a line to README.md and changes the picture logo.png, '
      'and sled served by the fake server, which holds the tokens of a text holding HOLD until the gate is there,',
      () {
        late String log;
        late String gate;
        late int pageId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          addTearDown(() => File(gate).writeAsString(''));
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(log, tokensHeld: (text: 'HOLD', gate: gate)),
            ]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          (:pageId, repository: _) = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {
              'lib/sled.sled': sledReturning('1'),
              'README.md': 'Sled\n',
              'logo.png': 'PNG\x00\x01',
            },
            head: {
              'lib/sled.sled': sledReturning('HOLD'),
              'README.md': 'Sled\nIt bleeds.\n',
              'logo.png': 'PNG\x00\x02',
            },
          );
        });

        group(
          'when the app reads it, shows lib/sled.sled, its code read held there, and asks the texts of its blobs and README.md\'s, at both ends,',
          () {
            late ReviewView view;
            late List<(String, String)> texts;
            late bool codeCameFirst;

            setUpAll(() async {
              view = (await followedThrough(
                endpoints,
                sessionBuilder,
                pageId,
              )).first.view!;
              ReviewFile file(String path) =>
                  view.files.singleWhere((file) => file.path == path);
              var coded = false;
              final coding = endpoints.reviews
                  .code(sessionBuilder, pageId, 'lib/sled.sled')
                  .whenComplete(() => coded = true);
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held tokens ')),
              );
              texts = [
                for (final text in await endpoints.reviews.texts(
                  sessionBuilder,
                  pageId,
                  [
                    file('lib/sled.sled').oldBlob!,
                    file('lib/sled.sled').newBlob!,
                    file('README.md').oldBlob!,
                    file('README.md').newBlob!,
                  ],
                ))
                  (text.blob, text.text),
              ];
              codeCameFirst = coded;
              await File(gate).writeAsString('');
              await coding;
            });

            test(
              'then each comes, in the order asked: lib/sled.sled\'s at the base and at the head, then README.md\'s.',
              () {
                ReviewFile file(String path) =>
                    view.files.singleWhere((file) => file.path == path);

                expect(texts, [
                  (file('lib/sled.sled').oldBlob!, sledReturning('1')),
                  (file('lib/sled.sled').newBlob!, sledReturning('HOLD')),
                  (file('README.md').oldBlob!, 'Sled\n'),
                  (file('README.md').newBlob!, 'Sled\nIt bleeds.\n'),
                ]);
              },
            );

            test(
              'then they came while lib/sled.sled\'s code was still held by its server.',
              () {
                expect(codeCameFirst, isFalse);
              },
            );

            test('then logo.png, binary, names no blob at either end.', () {
              final logo = view.files.singleWhere(
                (file) => file.path == 'logo.png',
              );

              expect(
                (logo.binary, logo.oldBlob, logo.newBlob),
                (true, null, null),
              );
            });
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1, LICENSE left as it was, git\'s commands traced,',
      () {
        late File trace;
        late String licenseBlob;
        late ReviewView view;
        late int pageId;

        /// How many batch reads of blobs git ran so far.
        int batchReads() => trace.existsSync()
            ? trace
                  .readAsLinesSync()
                  .where((line) => line.contains('cat-file --batch'))
                  .length
            : 0;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          trace = File('${scratch.path}/git.trace');
          final world = await DecisionWorld.start(
            sessionBuilder,
            gitEnvironment: {'GIT_TRACE': trace.path},
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {
              'lib/sled.sled': sledReturning('1'),
              'LICENSE': 'Free to ride.\n',
            },
            head: {'lib/sled.sled': sledReturning('"bled"')},
          );
          pageId = review.pageId;
          licenseBlob = await gitIn(review.repository, [
            'rev-parse',
            'main:LICENSE',
          ]);
          view = (await followedThrough(
            endpoints,
            sessionBuilder,
            pageId,
          )).first.view!;
        });

        group(
          'when the app asks the text of lib/sled.sled\'s head blob twice at once, then once more,',
          () {
            late List<List<String>> answers;
            late int reads;

            setUpAll(() async {
              final blob = view.files.single.newBlob!;
              Future<List<String>> textsOf(List<String> blobs) async => [
                for (final text in await endpoints.reviews.texts(
                  sessionBuilder,
                  pageId,
                  blobs,
                ))
                  text.text,
              ];
              final before = batchReads();
              answers = await Future.wait([
                textsOf([blob]),
                textsOf([blob]),
              ]);
              answers.add(await textsOf([blob]));
              reads = batchReads() - before;
            });

            test('then each answer is its text, "slow" returning "bled".', () {
              expect(answers, [
                [sledReturning('"bled"')],
                [sledReturning('"bled"')],
                [sledReturning('"bled"')],
              ]);
            });

            test('then git read it once.', () {
              expect(reads, 1);
            });
          },
        );

        group(
          'when the app asks the texts of lib/sled.sled\'s base blob and of LICENSE\'s, which the review doesn\'t hold,',
          () {
            late List<(String, String)> texts;
            late String sledBase;

            setUpAll(() async {
              sledBase = view.files.single.oldBlob!;
              texts = [
                for (final text in await endpoints.reviews.texts(
                  sessionBuilder,
                  pageId,
                  [licenseBlob, sledBase],
                ))
                  (text.blob, text.text),
              ];
            });

            test('then lib/sled.sled\'s alone comes.', () {
              expect(texts, [(sledBase, sledReturning('1'))]);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
