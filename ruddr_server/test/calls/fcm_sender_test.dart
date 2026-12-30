import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:ruddr_server/src/calls/devices.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../account/support/account_world.dart';
import '../account/support/stand_in_cloud.dart' show RelayedPush;
import '../agents/support/timer_gate.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart';
import 'support/pushes.dart';

/// Pushing a call (S51; SPEC §24), through Anywhere's relay alone (S449;
/// platform.md, *the push relay*): each phone that gave its note key gets
/// its push's data sealed to that key, which the cloud sends on, while the
/// machine is signed in; and a call's gone (S112) goes to the phones its
/// push reached. Against a stand-in for Ruddr's cloud.
void main() {
  withServerpod('Pushing a call', (sessionBuilder, _) {
    final account = UuidValue.fromString(
      '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
    );
    late Devices devices;
    late AccountWorld world;

    setUp(() async {
      devices = devicesOn(sessionBuilder.build);
      world = await AccountWorld.make(
        machineId: '5d41402abc4b2a76b9719d911017c592',
      );
      await world.serverStarts();
      world.appWatches(world.account.watch());
    });

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phones "phone-1" and "phone-2" registered with their note keys, '
      'and "phone-keyless" with none,',
      () {
        late NoteKeyPair key1;
        late NoteKeyPair key2;
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          key1 = NoteKeyPair.generate();
          key2 = NoteKeyPair.generate();
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: key1.publicKey,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-2',
            noteKey: key2.publicKey,
          );
          await devices.register(DevicePlatform.android, 'phone-keyless');
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group(
          'when call 41, a decision on chat 12, decision 7, is pushed with its words, "Search · Decision" over "Which empty state ships first?",',
          () {
            late List<int> reached;
            late Map<String, int> ids;

            setUp(() async {
              reached = (await sender.push(
                41,
                (
                  type: CallType.decision,
                  chatId: 12,
                  decisionId: 7,
                  approvalId: null,
                  threadId: null,
                ),
                (
                  heading: 'Search · Decision',
                  title: 'Which empty state ships first?',
                ),
              )).reached;
              ids = {
                for (final device in await devices.all())
                  device.fcmToken: device.id!,
              };
            });

            test(
              'then the cloud relays one push each to "phone-1" and "phone-2" with the machine\'s credential, '
              'and none to "phone-keyless".',
              () {
                expect(
                  [
                    for (final push in world.cloud.pushes)
                      [push.credential, push.token],
                  ],
                  unorderedEquals([
                    ['credential-of-devbox', 'phone-1'],
                    ['credential-of-devbox', 'phone-2'],
                  ]),
                );
              },
            );

            test(
              "then each note opens with its phone's key to the call's type, its own row, the ids it names and its words (S557).",
              () {
                final keys = {'phone-1': key1, 'phone-2': key2};
                expect(
                  [
                    for (final push in world.cloud.pushes)
                      PushNote.open(push.note, keys[push.token]!),
                  ],
                  [
                    for (var i = 0; i < 2; i++)
                      {
                        'type': 'decision',
                        'callId': '41',
                        'chatId': '12',
                        'decisionId': '7',
                        'heading': 'Search · Decision',
                        'title': 'Which empty state ships first?',
                      },
                  ],
                );
              },
            );

            test(
              "then each note opens to the fields of the words note the iPhone's extension shows in its own tests, its fixture's (S557).",
              () {
                final fixture =
                    jsonDecode(
                          File(
                            '../ruddr_flutter/ios/PushNote/Tests/PushNoteTests/notes.json',
                          ).readAsStringSync(),
                        )
                        as Map<String, Object?>;
                final shown =
                    ((fixture['notes']! as Map)['words'] as Map)['fields'];
                final keys = {'phone-1': key1, 'phone-2': key2};
                expect(
                  [
                    for (final push in world.cloud.pushes)
                      PushNote.open(push.note, keys[push.token]!),
                  ],
                  [shown, shown],
                );
              },
            );

            test(
              'then it gives "phone-1"\'s and "phone-2"\'s devices as reached.',
              () {
                expect(
                  reached,
                  unorderedEquals([ids['phone-1'], ids['phone-2']]),
                );
              },
            );

            test('then nothing is logged.', () {
              expect(log, isEmpty);
            });
          },
        );

        test(
          'when call 44, the check "Log Claude in before Jan 5" on chat 12, decision 9, is pushed with its words and that day, for a login that ends at 22:30 UTC, '
          "then each note opens to the fields of the day note the iPhone's extension shows in its own tests, its fixture's (S846).",
          () async {
            await sender.push(
              44,
              (
                type: CallType.decision,
                chatId: 12,
                decisionId: 9,
                approvalId: null,
                threadId: null,
              ),
              (
                heading: 'Search · Ready to check',
                title: 'Log Claude in before Jan 5',
              ),
              day: SaidDay(said: 'Jan 5', at: DateTime.utc(2027, 1, 5, 22, 30)),
            );

            final fixture =
                jsonDecode(
                      File(
                        '../ruddr_flutter/ios/PushNote/Tests/PushNoteTests/notes.json',
                      ).readAsStringSync(),
                    )
                    as Map<String, Object?>;
            final shown = ((fixture['notes']! as Map)['day'] as Map)['fields'];
            final keys = {'phone-1': key1, 'phone-2': key2};
            expect(
              [
                for (final push in world.cloud.pushes)
                  PushNote.open(push.note, keys[push.token]!),
              ],
              [shown, shown],
            );
          },
        );

        test(
          'when the computer Studio PC, of the EndpointId "ed25519-key", goes to sleep at 02:00 UTC, '
          'then each phone gets a push in the background that says so, with no words to show (S892).',
          () async {
            await sender.asleep(
              at: DateTime.utc(2026, 12, 29, 2),
              name: 'Studio PC',
              pc: 'ed25519-key',
            );

            final keys = {'phone-1': key1, 'phone-2': key2};
            const said = {
              'type': 'asleep',
              'at': '1798509600000',
              'name': 'Studio PC',
              'pc': 'ed25519-key',
            };
            expect(
              {
                for (final push in world.cloud.pushes)
                  push.token: (
                    push.kind,
                    '${PushNote.open(push.note, keys[push.token]!)}',
                  ),
              },
              {
                'phone-1': (cloud.PushKind.background, '$said'),
                'phone-2': (cloud.PushKind.background, '$said'),
              },
            );
          },
        );

        test(
          'when the computer goes to sleep, and Google is busy for "phone-1", '
          'then "phone-1"\'s push is tried once, as the computer sleeps by then (S892).',
          () async {
            world.cloud.answerPushes('phone-1', [
              cloud.PushAnswer(outcome: cloud.PushOutcome.later),
            ]);

            await sender.asleep(
              at: DateTime.utc(2026, 12, 29, 2),
              name: 'Studio PC',
            );

            expect(
              [
                for (final push in world.cloud.pushes)
                  if (push.token == 'phone-1') push.token,
              ],
              hasLength(1),
            );
          },
        );

        group(
          'when call 41, an approval on chat 3, Allow? "a1", is pushed with its words, "Search · Allow?" over "git push", '
          'and its gone goes to "phone-1"\'s device alone,',
          () {
            late List<RelayedPush> gone;

            setUp(() async {
              const data = (
                type: CallType.approval,
                chatId: 3,
                decisionId: null,
                approvalId: 'a1',
                threadId: null,
              );
              await sender.push(41, data, (
                heading: 'Search · Allow?',
                title: 'git push',
              ));
              final pushed = world.cloud.pushes.length;
              final phone1 = (await devices.all()).firstWhere(
                (device) => device.fcmToken == 'phone-1',
              );
              await sender.gone(41, data, [phone1.id!]);
              gone = world.cloud.pushes.sublist(pushed);
            });

            test(
              'then the cloud relays the gone to "phone-1" alone, '
              'and its note opens to the call\'s type, row and ids with gone "1", none of its words (S557).',
              () {
                expect(
                  [
                    for (final push in gone)
                      [push.token, PushNote.open(push.note, key1)],
                  ],
                  [
                    [
                      'phone-1',
                      {
                        'type': 'approval',
                        'callId': '41',
                        'chatId': '3',
                        'approvalId': 'a1',
                        'gone': '1',
                      },
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the Android phone "phone-1" and the iPhone "iphone-1" registered with their note keys,',
      () {
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          await devices.register(
            DevicePlatform.iOS,
            'iphone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          sender = senderThrough(world.account.push, devices: devices, log: []);
        });

        test(
          'when an approval call on chat 3, Allow? "a1", is pushed, and then its gone, '
          "then the cloud takes each phone's call as an alert and its gone in the background, an iPhone's as an Android's (S551, S557).",
          () async {
            const data = (
              type: CallType.approval,
              chatId: 3,
              decisionId: null,
              approvalId: 'a1',
              threadId: null,
            );
            final reached = (await sender.push(41, data, null)).reached;
            await sender.gone(41, data, reached);

            final kinds = <String, List<cloud.PushKind?>>{};
            for (final push in world.cloud.pushes) {
              (kinds[push.token] ??= []).add(push.kind);
            }
            expect(kinds, {
              'phone-1': [cloud.PushKind.alert, cloud.PushKind.background],
              'iphone-1': [cloud.PushKind.alert, cloud.PushKind.background],
            });
          },
        );
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key,',
      () {
        late NoteKeyPair key;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          key = NoteKeyPair.generate();
          await devices.register(
            DevicePlatform.iOS,
            'phone-1',
            noteKey: key.publicKey,
          );
          sender = senderThrough(world.account.push, devices: devices, log: []);
        });

        group(
          'when call 41, a decision on chat 12, decision 7, is pushed with its words, "Search · Decision" over a title of 4,200 characters, "Observações 🚢 " over and over,',
          () {
            final title = 'Observações 🚢 ' * 300;
            late String note;
            late Map<String, String>? opened;

            setUp(() async {
              await sender.push(
                41,
                (
                  type: CallType.decision,
                  chatId: 12,
                  decisionId: 7,
                  approvalId: null,
                  threadId: null,
                ),
                (heading: 'Search · Decision', title: title),
              );
              note = world.cloud.pushes.single.note;
              opened = PushNote.open(note, key);
            });

            test(
              'then its note is no longer than the sender\'s limit (S557).',
              () {
                expect(note.length, lessThanOrEqualTo(FcmSender.noteLimit));
              },
            );

            test(
              'then its note opens to the call\'s type, ids and heading whole (S557).',
              () {
                expect(
                  {...?opened}..remove('title'),
                  {
                    'type': 'decision',
                    'callId': '41',
                    'chatId': '12',
                    'decisionId': '7',
                    'heading': 'Search · Decision',
                  },
                );
              },
            );

            test(
              'then its title is as many of its first characters as the note keeps room for, an ellipsis after them (S557).',
              () {
                final kept = opened!['title']!.runes.length - 1;
                final cut = String.fromCharCodes(title.runes.take(kept));
                final oneMore = String.fromCharCodes(
                  title.runes.take(kept + 1),
                );
                expect(
                  (
                    opened!['title'],
                    PushNote.lengthOf({...opened!, 'title': '$oneMore…'}) >
                        FcmSender.noteLimit,
                  ),
                  ('$cut…', true),
                );
              },
            );
          },
        );

        group(
          'when call 41, a decision on chat 12, decision 7, is pushed with its words, a heading of 4,200 characters, "Observações 🚢 " over and over, over "Which empty state ships first?",',
          () {
            final heading = 'Observações 🚢 ' * 300;
            late String note;
            late Map<String, String>? opened;

            setUp(() async {
              await sender.push(
                41,
                (
                  type: CallType.decision,
                  chatId: 12,
                  decisionId: 7,
                  approvalId: null,
                  threadId: null,
                ),
                (heading: heading, title: 'Which empty state ships first?'),
              );
              note = world.cloud.pushes.single.note;
              opened = PushNote.open(note, key);
            });

            test(
              'then its note is no longer than the sender\'s limit (S557).',
              () {
                expect(note.length, lessThanOrEqualTo(FcmSender.noteLimit));
              },
            );

            test(
              'then its note opens to the call\'s type and ids whole, with no title (S557).',
              () {
                expect({...?opened}..remove('heading'), {
                  'type': 'decision',
                  'callId': '41',
                  'chatId': '12',
                  'decisionId': '7',
                });
              },
            );

            test(
              'then its heading is as many of its first characters as the note keeps room for, an ellipsis after them (S557).',
              () {
                final kept = opened!['heading']!.runes.length - 1;
                final cut = String.fromCharCodes(heading.runes.take(kept));
                final oneMore = String.fromCharCodes(
                  heading.runes.take(kept + 1),
                );
                expect(
                  (
                    opened!['heading'],
                    PushNote.lengthOf({...opened!, 'heading': '$oneMore…'}) >
                        FcmSender.noteLimit,
                  ),
                  ('$cut…', true),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a home of its own holding, at the old path .config/ruddr/fcm-service-account.json and at mode 0600, a service account of the project "ruddr-own", '
      'and the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key,',
      () {
        late FcmSender sender;

        setUp(() async {
          final home = await newScratch('ruddr-home');
          await writeFiles(home, {
            '.config/ruddr/fcm-service-account.json': jsonEncode({
              'type': 'service_account',
              'project_id': 'ruddr-own',
              'client_email': 'ruddr@ruddr-own.iam.gserviceaccount.com',
            }),
          });
          await Process.run('chmod', [
            '600',
            '$home/.config/ruddr/fcm-service-account.json',
          ]);
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          sender = senderThrough(world.account.push, devices: devices, log: []);
        });

        group(
          'when a call is pushed, every file it opens and every address it reaches watched,',
          () {
            late ({Pushed result, List<String> files, List<Uri> addresses})
            push;
            late int phone;

            setUp(() async {
              push = await watched(
                () => sender.push(41, (
                  type: CallType.decision,
                  chatId: 12,
                  decisionId: 7,
                  approvalId: null,
                  threadId: null,
                ), null),
              );
              phone = (await devices.all()).single.id!;
            });

            test('then no fcm-service-account.json is opened.', () {
              expect(
                [
                  for (final path in push.files)
                    if (path.endsWith('fcm-service-account.json')) path,
                ],
                isEmpty,
              );
            });

            test(
              'then it reaches the cloud\'s address alone: no other, Google\'s or FCM\'s.',
              () {
                expect(
                  {for (final address in push.addresses) address.host},
                  {'127.0.0.1'},
                );
              },
            );

            test('then the phone is reached through the relay.', () {
              expect(
                [
                  push.result.reached,
                  [for (final relayed in world.cloud.pushes) relayed.token],
                ],
                [
                  [phone],
                  ['phone-1'],
                ],
              );
            });
          },
        );
      },
    );

    group(
      'Given the machine signed out, '
      'and the phone "phone-1" registered with its note key,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group('when two calls are pushed,', () {
          late List<List<int>> reached;

          setUp(() async {
            reached = [
              (await sender.push(41, (
                type: CallType.decision,
                chatId: 12,
                decisionId: 7,
                approvalId: null,
                threadId: null,
              ), null)).reached,
              (await sender.push(42, (
                type: CallType.stopped,
                chatId: 4,
                decisionId: null,
                approvalId: null,
                threadId: null,
              ), null)).reached,
            ];
          });

          test('then the cloud is asked nothing.', () {
            expect(world.cloud.calls, isEmpty);
          });

          test('then neither reached the phone.', () {
            expect(reached, [<int>[], <int>[]]);
          });

          test('then the log says once that the machine isn\'t signed in.', () {
            expect(log, [
              'this machine isn\'t signed in to Ruddr\'s cloud: no push '
                  'through its relay',
            ]);
          });
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phones "phone-gone" and "phone-kept" registered with their note keys, '
      'and the cloud answering gone to "phone-gone",',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          for (final token in ['phone-gone', 'phone-kept']) {
            await devices.register(
              DevicePlatform.android,
              token,
              noteKey: NoteKeyPair.generate().publicKey,
            );
          }
          world.cloud.answerPushes('phone-gone', [
            cloud.PushAnswer(outcome: cloud.PushOutcome.gone),
          ]);
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group('when a call is pushed,', () {
          late List<int> reached;
          late List<Device> kept;

          setUp(() async {
            reached = (await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null)).reached;
            kept = await devices.all();
          });

          test(
            'then "phone-gone"\'s device is forgotten, and "phone-kept"\'s stays.',
            () {
              expect(
                [for (final device in kept) device.fcmToken],
                [
                  'phone-kept',
                ],
              );
            },
          );

          test('then it gives "phone-kept"\'s device alone as reached.', () {
            expect(reached, [kept.single.id]);
          });

          test('then the log says a device was forgotten.', () {
            expect(log, [
              'FCM no longer knows a device\'s token: it is forgotten',
            ]);
          });
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key, '
      'and the cloud answering later once to it, waiting 0 seconds, with a backoff of an hour,',
      () {
        const backoff = Duration(hours: 1);
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          world.cloud.answerPushes('phone-1', [
            cloud.PushAnswer(outcome: cloud.PushOutcome.later, waitSeconds: 0),
          ]);
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
            backoff: (_) => backoff,
          );
        });

        group('when a call is pushed,', () {
          late List<int> reached;
          late int phone;
          late bool usedBackoff;

          setUp(() async {
            final clock = TimerGate(backoff);
            final sent = clock.run(
              () => sender.push(41, (
                type: CallType.decision,
                chatId: 12,
                decisionId: 7,
                approvalId: null,
                threadId: null,
              ), null),
            );
            await until(
              () => clock.pending || world.cloud.pushes.length >= 2,
              what: 'the retry or the default backoff',
            );
            usedBackoff = clock.pending;
            if (usedBackoff) clock.fire();
            reached = (await untilDone(sent, 'the relay to finish')).reached;
            phone = (await devices.all()).single.id!;
          });

          test(
            'then the cloud is asked twice, at once rather than in an hour.',
            () {
              expect(world.cloud.pushes, hasLength(2));
              expect(usedBackoff, isFalse);
            },
          );

          test('then it reached the phone.', () {
            expect(reached, [phone]);
          });

          test('then nothing is logged.', () {
            expect(log, isEmpty);
          });
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key, '
      'and the cloud answering later to it four times, with no wait,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          world.cloud.answerPushes('phone-1', [
            for (var i = 0; i < 4; i++)
              cloud.PushAnswer(outcome: cloud.PushOutcome.later),
          ]);
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group('when a call is pushed,', () {
          late List<int> reached;

          setUp(() async {
            reached = (await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null)).reached;
          });

          test(
            'then the cloud is asked four times, once and three retries.',
            () {
              expect(world.cloud.pushes, hasLength(4));
            },
          );

          test('then it reached no phone.', () {
            expect(reached, isEmpty);
          });

          test(
            'then the log says the relay couldn\'t push it, by its kind alone.',
            () {
              expect(log, [
                'Ruddr\'s relay couldn\'t push a decision call (later)',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key, '
      'and the cloud answering failed to it,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          world.cloud.answerPushes('phone-1', [
            cloud.PushAnswer(outcome: cloud.PushOutcome.failed),
          ]);
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group('when a call is pushed,', () {
          late List<String> kept;

          setUp(() async {
            await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null);
            kept = [for (final device in await devices.all()) device.fcmToken];
          });

          test('then the cloud is asked once.', () {
            expect(world.cloud.pushes, hasLength(1));
          });

          test(
            'then the log says the relay couldn\'t push it, by its kind alone.',
            () {
              expect(log, [
                'Ruddr\'s relay couldn\'t push a decision call (failed)',
              ]);
            },
          );

          test('then the phone\'s device stays.', () {
            expect(kept, ['phone-1']);
          });
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key, '
      'and the cloud answering "newOutcome" to it, which this server doesn\'t know,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          world.cloud.answerPushWithNewOutcome('phone-1', 'newOutcome');
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        test(
          'when a call is pushed, '
          'then it is taken as failed: asked once, and logged.',
          () async {
            await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null);

            expect(
              [world.cloud.pushes.length, log],
              [
                1,
                ['Ruddr\'s relay couldn\'t push a decision call (unknown)'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phones "phone-a" and "phone-b" registered with their note keys, '
      'and the cloud answering noPlan to each,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          for (final token in ['phone-a', 'phone-b']) {
            await devices.register(
              DevicePlatform.android,
              token,
              noteKey: NoteKeyPair.generate().publicKey,
            );
            world.cloud.answerPushes(token, [
              for (var i = 0; i < 2; i++)
                cloud.PushAnswer(outcome: cloud.PushOutcome.noPlan),
            ]);
          }
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group('when two calls are pushed,', () {
          late List<List<int>> reached;
          late int firstPushCount;

          setUp(() async {
            final first = (await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null)).reached;
            firstPushCount = world.cloud.pushes.length;
            final second = (await sender.push(42, (
              type: CallType.stopped,
              chatId: 4,
              decisionId: null,
              approvalId: null,
              threadId: null,
            ), null)).reached;
            reached = [first, second];
          });

          test(
            'then the cloud is asked once for each, and nothing more for either.',
            () {
              expect(firstPushCount, 1);
              expect(world.cloud.pushes.length - firstPushCount, 1);
            },
          );

          test('then neither reached a phone.', () {
            expect(reached, [<int>[], <int>[]]);
          });

          test('then the log says once that the account holds no plan.', () {
            expect(log, [
              'Ruddr\'s account holds no plan that pushes now: no push '
                  'through its relay',
            ]);
          });
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phones "phone-a" and "phone-b" registered with their note keys, '
      'and the cloud answering off to each,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          for (final token in ['phone-a', 'phone-b']) {
            await devices.register(
              DevicePlatform.android,
              token,
              noteKey: NoteKeyPair.generate().publicKey,
            );
            world.cloud.answerPushes(token, [
              cloud.PushAnswer(outcome: cloud.PushOutcome.off),
            ]);
          }
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group('when a call is pushed,', () {
          setUp(() async {
            await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null);
          });

          test('then the cloud is asked once, and nothing more.', () {
            expect(world.cloud.pushes, hasLength(1));
          });

          test('then the log says the cloud pushes nothing now.', () {
            expect(log, [
              'Ruddr\'s cloud pushes nothing now: no push through its relay',
            ]);
          });
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key, '
      'and the cloud refusing the credential,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          world.cloud.refusesCredentials = true;
          log = [];
          sender = senderThrough(
            world.account.push,
            devices: devices,
            log: log,
          );
        });

        group('when a call is pushed,', () {
          late RuddrAccount read;

          setUp(() async {
            await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null);
            read = await world.appReadsNow();
          });

          test('then the machine is signed out.', () {
            expect(read.stage, RuddrAccountStage.signedOut);
          });

          test('then nothing is relayed.', () {
            expect(world.cloud.pushes, isEmpty);
          });

          test('then the log says the machine isn\'t signed in.', () {
            expect(log, [
              'this machine isn\'t signed in to Ruddr\'s cloud: no push '
                  'through its relay',
            ]);
          });
        });
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key, '
      'and the cloud unreachable,',
      () {
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          world.cloud.reachable = false;
          sender = senderThrough(world.account.push, devices: devices, log: []);
        });

        test(
          'when a call is pushed, '
          'then the account\'s log says the push couldn\'t go, by its kind alone.',
          () async {
            await sender.push(41, (
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
              threadId: null,
            ), null);

            expect(
              world.said.last,
              'a push couldn\'t go through the relay: the cloud couldn\'t be '
              'reached',
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phone "phone-1" registered with its note key, '
      'and the cloud answering later once to it, waiting 30 seconds,',
      () {
        const wait = Duration(seconds: 30);
        late FcmSender sender;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          world.cloud.answerPushes('phone-1', [
            cloud.PushAnswer(
              outcome: cloud.PushOutcome.later,
              waitSeconds: wait.inSeconds,
            ),
          ]);
          sender = senderThrough(world.account.push, devices: devices, log: []);
        });

        group(
          'when a call is pushed, and the pairing is reset while it waits to try again (S449),',
          () {
            late List<int> reached;

            setUp(() async {
              final clock = TimerGate(wait);
              final sent = clock.run(
                () => sender.push(41, (
                  type: CallType.decision,
                  chatId: 12,
                  decisionId: 7,
                  approvalId: null,
                  threadId: null,
                ), null),
              );
              await until(() => clock.pending, what: 'the push to wait');
              await Pairing(
                withSession: <T>(action) => action(sessionBuilder.build()),
              ).reset();
              clock.fire();
              reached = (await untilDone(sent, 'the push to end')).reached;
            });

            test('then the cloud is asked once, and not again.', () {
              expect(world.cloud.pushes, hasLength(1));
            });

            test('then it reached no phone.', () {
              expect(reached, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given the machine signed in to Ruddr\'s cloud as "credential-of-devbox", '
      'and the phones "phone-1" and "phone-2" registered with their note keys, in that order,',
      () {
        late FcmSender sender;
        late Map<String, int> ids;

        setUp(() async {
          await world.signsIn(
            world.account.signIn,
            credential: 'credential-of-devbox',
            account: account,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-1',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          await devices.register(
            DevicePlatform.android,
            'phone-2',
            noteKey: NoteKeyPair.generate().publicKey,
          );
          ids = {
            for (final device in await devices.all())
              device.fcmToken: device.id!,
          };
          final pairing = Pairing(
            withSession: <T>(action) => action(sessionBuilder.build()),
          );
          sender = senderThrough(
            (token, note, kind) async {
              final answer = await world.account.push(token, note, kind);
              if (token == 'phone-1') await pairing.reset();
              return answer;
            },
            devices: devices,
            log: [],
          );
        });

        group(
          'when a call is pushed, and the pairing is reset as the cloud answers its push to "phone-1" (S449),',
          () {
            late List<int> reached;

            setUp(() async {
              reached = (await sender.push(41, (
                type: CallType.decision,
                chatId: 12,
                decisionId: 7,
                approvalId: null,
                threadId: null,
              ), null)).reached;
            });

            test('then the cloud is asked for "phone-1" alone.', () {
              expect(
                [for (final push in world.cloud.pushes) push.token],
                ['phone-1'],
              );
            });

            test('then it reached "phone-1" alone.', () {
              expect(reached, [ids['phone-1']]);
            });
          },
        );
      },
    );
  });
}
