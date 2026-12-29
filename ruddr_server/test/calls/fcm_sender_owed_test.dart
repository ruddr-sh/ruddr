import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:ruddr_server/src/calls/devices.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pushes.dart';

/// Whether a push is owed still once it was sent (S834): while its way out
/// is away, the cloud out of reach or Google busy, or this server stopped,
/// and never where nothing would send it. A stand-in relays it.
void main() {
  withServerpod('What a push leaves owed', (sessionBuilder, _) {
    group('Given the phones "phone-1" and "phone-2" registered,', () {
      late Devices devices;
      late NoteKeyPair key;
      late Map<String, int> ids;

      /// The push of an Allow? on chat 3, [sender]'s, but to [but].
      Future<Pushed> push(FcmSender sender, {Set<int> but = const {}}) =>
          sender.push(
            41,
            (
              type: CallType.approval,
              chatId: 3,
              decisionId: null,
              approvalId: 'a1',
              threadId: null,
            ),
            (heading: 'Search · Allow?', title: 'git push'),
            but: but,
          );

      /// A sender whose relay answers each token as [answers] says, and
      /// keeps in [asked] each it was asked for.
      FcmSender senderAnswering(
        Map<String, cloud.PushOutcome> answers, {
        required List<String> asked,
      }) => senderThrough(
        (token, note, kind) async {
          asked.add(token);
          return cloud.PushAnswer(outcome: answers[token]!);
        },
        devices: devices,
        log: [],
      );

      setUp(() async {
        devices = devicesOn(sessionBuilder.build);
        key = NoteKeyPair.generate();
        for (final token in ['phone-1', 'phone-2']) {
          await devices.register(
            DevicePlatform.android,
            token,
            noteKey: key.publicKey,
          );
        }
        ids = {
          for (final device in await devices.all()) device.fcmToken: device.id!,
        };
      });

      test(
        'when a call is pushed while the cloud is out of reach, '
        'then it reached none, and is owed.',
        () async {
          final sender = senderThrough(
            (_, _, _) => throw AgentException(
              kind: AgentErrorKind.unavailable,
              message: 'Ruddr\'s cloud can\'t be reached: try again',
            ),
            devices: devices,
            log: [],
          );

          final pushed = await push(sender);

          expect((pushed.reached.length, pushed.owed), (0, true));
        },
      );

      group(
        'when a call is pushed while Google is busy for "phone-1" alone, at every try,',
        () {
          late Pushed pushed;

          setUp(() async {
            pushed = await push(
              senderAnswering({
                'phone-1': cloud.PushOutcome.later,
                'phone-2': cloud.PushOutcome.sent,
              }, asked: []),
            );
          });

          test('then it reached "phone-2".', () {
            expect(pushed.reached, [ids['phone-2']]);
          });

          test('then it is owed.', () {
            expect(pushed.owed, isTrue);
          });
        },
      );

      group('when a call that reached "phone-2" before is pushed again,', () {
        late List<String> asked;
        late Pushed pushed;

        setUp(() async {
          asked = [];
          pushed = await push(
            senderAnswering({
              'phone-1': cloud.PushOutcome.sent,
              'phone-2': cloud.PushOutcome.sent,
            }, asked: asked),
            but: {ids['phone-2']!},
          );
        });

        test('then the cloud is asked for "phone-1" alone.', () {
          expect(asked, ['phone-1']);
        });

        test('then it is owed no more.', () {
          expect(pushed.owed, isFalse);
        });
      });

      test(
        'when a call is pushed under a plan that pushes nothing, '
        'then it is not owed.',
        () async {
          final pushed = await push(
            senderAnswering({
              'phone-1': cloud.PushOutcome.noPlan,
              'phone-2': cloud.PushOutcome.noPlan,
            }, asked: []),
          );

          expect(pushed.owed, isFalse);
        },
      );

      test(
        'when a call is pushed once the server stopped, '
        'then it is owed.',
        () async {
          final sender = senderAnswering(const {}, asked: []);
          await sender.close();

          final pushed = await push(sender);

          expect((pushed.reached.length, pushed.owed), (0, true));
        },
      );

      test(
        'when the answer of a side thread, its row 9, is pushed as call 44, '
        "then its note opens to the fields of the one the iPhone's extension keeps the thread of, its fixture's.",
        () async {
          final notes = <String>[];
          final sender = senderThrough(
            (_, note, _) async {
              notes.add(note);
              return cloud.PushAnswer(outcome: cloud.PushOutcome.sent);
            },
            devices: devices,
            log: [],
          );
          final fixture =
              jsonDecode(
                    File(
                      '../ruddr_flutter/ios/PushNote/Tests/PushNoteTests/notes.json',
                    ).readAsStringSync(),
                  )
                  as Map<String, Object?>;

          await sender.push(
            44,
            (
              type: CallType.finished,
              chatId: 12,
              decisionId: null,
              approvalId: null,
              threadId: 9,
            ),
            (heading: 'Search · Finished', title: 'Yes, in both places.'),
          );

          expect(
            PushNote.open(notes.first, key),
            ((fixture['notes']! as Map)['thread'] as Map)['fields'],
          );
        },
      );
    });
  });
}
