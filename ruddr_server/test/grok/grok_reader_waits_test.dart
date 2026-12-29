import 'dart:async';

import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/scratch_files.dart';
import 'support/grok_kit.dart';
import 'support/sdk_registry.dart';

/// A Grok chat read while Cursor's SDK, which reads it, isn't on the machine
/// (S575): it says so, and reads on once the SDK comes, from a registry of
/// the test's own on loopback, never npm's.
void main() {
  const id = '5e55e540-c11c-4a1a-8a1a-000000000575';

  List<Object?> words(List<Map<String, Object?>> lines) => [
    for (final line in lines) line['text'],
  ];

  group(
    'Given a registry that holds its answer for Cursor\'s SDK and zod, a machine with Grok and no SDK, and a session of your message and Grok\'s reply,',
    () {
      late SdkRegistry registry;
      late void Function() letGo;
      late GrokReader reader;

      setUpAll(() async {
        final packages = {
          '@cursor/sdk': packedSdk(),
          'zod': packed({'index.js': 'zod'}),
        };
        registry = await SdkRegistry.start();
        packages.forEach(registry.gives);
        letGo = registry.holdsOnce('@cursor/sdk');
        addTearDown(letGo);
        final root = await newScratch('grok-reader-waits');
        await writeFiles(root, {
          'grok/package-lock.json': registry.locks(packages),
        });
        final sdk = GrokSdk(
          lock: '$root/grok/package-lock.json',
          folder: '$root/sdk',
          log: printOnFailure,
        );
        addTearDown(sdk.close);
        await storesTurns('$root/sessions', id, [
          (
            asked: 'Count the files.',
            at: DateTime.utc(2026, 12, 21, 9),
            reply: 'There are two.',
          ),
        ]);
        reader = GrokReader(
          node: grokNodeAlone(),
          sessions: '$root/sessions',
          sdk: sdk,
        );
      });

      group(
        'when it\'s read once and followed, and the registry then gives the SDK,',
        () {
          late String? readBefore;
          late List<String> followSaid;
          late List<Map<String, Object?>> followed;
          late List<Map<String, Object?>> readAfter;

          setUpAll(() async {
            readBefore = await failureOf(() => reader.read(id));
            followSaid = [];
            followed = [];
            final follow = reader.follow(id);
            final lines = follow.lines.listen(
              followed.add,
              onError: (Object error) => followSaid.add('$error'),
            );
            addTearDown(lines.cancel);
            await until(
              () => followSaid.isNotEmpty,
              what: 'the follow to say it waits',
            );

            letGo();
            await follow.caughtUp();
            readAfter = await reader.read(id);
          });

          test('then the read said at once that the SDK is on its way.', () {
            expect(
              readBefore,
              'it waits for Cursor\'s SDK, which reads it, on its way from npm',
            );
          });

          test(
            'then the follow said so once, and gave the message and its reply.',
            () {
              expect(
                {'said': followSaid, 'gave': words(followed)},
                {
                  'said': [
                    'it waits for Cursor\'s SDK, which reads it, on its way from npm',
                  ],
                  'gave': ['Count the files.', 'There are two.'],
                },
              );
            },
          );

          test('then a read after it gave them too.', () {
            expect(words(readAfter), ['Count the files.', 'There are two.']);
          });

          test('then each package was asked for once.', () {
            expect(registry.asked, ['@cursor/sdk', 'zod']);
          });
        },
      );
    },
  );

  group(
    'Given a machine with Grok and no SDK, whose registry answers 503 for zod, and a session,',
    () {
      late SdkRegistry registry;
      late GrokSdk sdk;
      late GrokReader reader;

      setUp(() async {
        final zod = packed({'index.js': 'zod'});
        registry = await SdkRegistry.start()
          ..gives('zod', zod)
          ..refusesOnce('zod', 503);
        final root = await newScratch('grok-reader-refused');
        await writeFiles(root, {
          'grok/package-lock.json': registry.locks({'zod': zod}),
        });
        sdk = GrokSdk(
          lock: '$root/grok/package-lock.json',
          folder: '$root/sdk',
          log: printOnFailure,
        );
        addTearDown(sdk.close);
        reader = GrokReader(
          node: '/bin/false',
          sessions: '$root/sessions',
          sdk: sdk,
        );
      });

      test(
        'when it\'s followed, '
        'then it says that the SDK is on its way, then why it didn\'t come, and follows on.',
        () async {
          final said = <String>[];
          var ended = false;
          final lines = reader
              .follow(id)
              .lines
              .listen(
                (_) {},
                onError: (Object error) => said.add('$error'),
                onDone: () => ended = true,
              );
          addTearDown(lines.cancel);
          await until(
            () => said.length > 1,
            what: 'the follow to say why the SDK didn\'t come',
          );

          expect(
            {'said': said, 'ended': ended},
            {
              'said': [
                'it waits for Cursor\'s SDK, which reads it, on its way from npm',
                'it waits for Cursor\'s SDK, which reads it and didn\'t come from npm: '
                    '${registry.authority} answered 503 for zod. Ruddr tries again automatically',
              ],
              'ended': false,
            },
          );
        },
      );

      test(
        'when it\'s followed, and the chat is read after that try failed, '
        'then the SDK is tried for again at once.',
        () async {
          final said = <String>[];
          final follow = reader.follow(id);
          final lines = follow.lines.listen(
            (_) {},
            onError: (Object error) => said.add('$error'),
          );
          addTearDown(lines.cancel);
          await until(
            () => said.length > 1,
            what: 'the follow to say why the SDK didn\'t come',
          );

          unawaited(follow.caughtUp());
          await until(() => sdk.ready != null, what: 'the SDK');

          expect(registry.asked, ['zod', 'zod']);
        },
      );

      test(
        'when its follow is cancelled while the SDK is on its way, '
        'then the cancel ends without it.',
        () async {
          addTearDown(registry.holdsOnce('zod'));
          await failureOf(sdk.get);
          final lines = reader
              .follow(id)
              .lines
              .listen((_) {}, onError: (Object _) {});
          await until(
            () => registry.asked.length > 1,
            what: 'zod to be asked for again',
          );

          await lines.cancel();

          expect(sdk.ready, isNull);
        },
      );
    },
  );
}
