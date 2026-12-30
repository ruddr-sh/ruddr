import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/pairing/wifi_certificate.dart'
    show pairingNeedsOpenssl;
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/shown_code.dart';

/// A phone pairs on your Wi-Fi (S448; phone.md, On your own Wi-Fi): a
/// code's QR carries the Wi-Fi listener's port and key and the machine's
/// name, claims through the listener are limited, and a paired app's Pair a
/// phone panel holds a stream of codes until a phone pairs.
void main() {
  withServerpod('Pairing on your Wi-Fi', (sessionBuilder, endpoints) {
    const fiveMinutes = Duration(minutes: 5);
    const oneMinute = Duration(minutes: 1);
    late DateTime now;

    /// The pairing on the test's database, at the test's [now].
    Pairing pairingHere() => Pairing(
      withSession: <T>(action) => action(sessionBuilder.build()),
      now: () => now,
    );

    /// Whether [pairing] takes [token] as a paired app's.
    Future<bool> pairs(Pairing pairing, String token) async =>
        await pairing.authenticate(sessionBuilder.build(), token) != null;

    /// The failure of [call], or null when it went through.
    Future<Object?> failureOf(Future<Object?> Function() call) =>
        call().then<Object?>((_) => null, onError: (Object error) => error);

    Future<void> wrongClaim(Future<String> claim) async {
      try {
        await claim;
      } on AgentException catch (error) {
        if (error.kind == AgentErrorKind.unauthorized &&
            error.message.startsWith('that code pairs nothing')) {
          return;
        }
        rethrow;
      }
      throw StateError('The wrong code paired a device.');
    }

    /// A phone's claims through the Wi-Fi listener from [source], each with
    /// one of [codes], none of which pairs, refused each.
    Future<void> wrongClaims(
      Pairing pairing,
      List<String> codes, {
      required String source,
    }) async {
      for (final code in codes) {
        await wrongClaim(
          pairing.claim(DevicePlatform.android, code: code, source: source),
        );
      }
    }

    setUp(() {
      now = DateTime.utc(2026, 12, 1, 9);
    });

    group(
      'Given the pairing with the Wi-Fi listener on 8744, its key 9f86d081, on a machine named Studio PC,',
      () {
        late Pairing pairing;

        setUp(() {
          pairing = pairingHere()
            ..wifi = (port: 8744, key: '9f86d081')
            ..machineName = (() => 'Studio PC');
        });

        test(
          'when your app makes a code at 9:00, then its QR carries the code, its end five minutes on, the port, the key and the name.',
          () async {
            final qr = await codeShown(pairing);

            expect(
              [qr.code, qr.endsAt, qr.port, qr.key, qr.name],
              [
                matches(RegExp(r'^[2-9A-HJKMNP-Z]{3}-[2-9A-HJKMNP-Z]{3}$')),
                DateTime.utc(2026, 12, 1, 9, 5),
                8744,
                '9f86d081',
                'Studio PC',
              ],
            );
          },
        );
      },
    );

    group('Given a code your app made,', () {
      late Pairing pairing;
      late String code;

      setUp(() async {
        pairing = pairingHere();
        code = (await codeShown(pairing)).code;
      });

      test(
        'when a phone through the Wi-Fi listener claims with four wrong codes, then a claim with the code pairs it.',
        () async {
          await wrongClaims(pairing, [
            'AAA-AAA',
            'AAA-AAB',
            'AAA-AAC',
            'AAA-AAD',
          ], source: '127.0.0.1');
          final token = await pairing.claim(
            DevicePlatform.android,
            code: code,
            source: '127.0.0.1',
          );

          expect(await pairs(pairing, token), isTrue);
        },
      );

      test(
        'when a phone through the Wi-Fi listener claims with five wrong codes, then a claim with the code is refused, as the code ended.',
        () async {
          await wrongClaims(pairing, [
            'AAA-AAA',
            'AAA-AAB',
            'AAA-AAC',
            'AAA-AAD',
            'AAA-AAE',
          ], source: '127.0.0.1');
          final failure = await failureOf(
            () => pairing.claim(
              DevicePlatform.android,
              code: code,
              source: '127.0.0.1',
            ),
          );

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.message,
              'message',
              contains('that code pairs nothing'),
            ),
          );
        },
      );

      test(
        'when a phone on the API\'s port claims with five wrong codes, then a claim with the code pairs it, as only the listener\'s claims count.',
        () async {
          for (final wrong in [
            'AAA-AAA',
            'AAA-AAB',
            'AAA-AAC',
            'AAA-AAD',
            'AAA-AAE',
          ]) {
            await wrongClaim(
              pairing.claim(DevicePlatform.android, code: wrong),
            );
          }
          final token = await pairing.claim(DevicePlatform.android, code: code);

          expect(await pairs(pairing, token), isTrue);
        },
      );
    });

    group(
      'Given a phone through the Wi-Fi listener that claimed with nine wrong codes, then a code your app made,',
      () {
        late Pairing pairing;
        late String code;

        setUp(() async {
          pairing = pairingHere();
          await wrongClaims(pairing, [
            for (var at = 0; at < 9; at++) 'AAA-AA${'ABCDEFGHJ'[at]}',
          ], source: '127.0.0.1');
          code = (await codeShown(pairing)).code;
        });

        test(
          'when it claims with the code, then it is paired, as it isn\'t held off yet.',
          () async {
            final token = await pairing.claim(
              DevicePlatform.android,
              code: code,
              source: '127.0.0.1',
            );

            expect(await pairs(pairing, token), isTrue);
          },
        );
      },
    );

    group(
      'Given a phone through the Wi-Fi listener that claimed with ten wrong codes, then a code your app made,',
      () {
        late Pairing pairing;
        late String code;

        setUp(() async {
          pairing = pairingHere();
          await wrongClaims(pairing, [
            for (var at = 0; at < 10; at++) 'AAA-AA${'ABCDEFGHJK'[at]}',
          ], source: '127.0.0.1');
          code = (await codeShown(pairing)).code;
        });

        test(
          'when it claims with the code, then it is refused untried, held off for a minute.',
          () async {
            final failure = await failureOf(
              () => pairing.claim(
                DevicePlatform.android,
                code: code,
                source: '127.0.0.1',
              ),
            );

            expect(
              failure,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.heldOff)
                  .having(
                    (error) => error.message,
                    'message',
                    contains('try again in a minute'),
                  ),
            );
          },
        );

        test(
          'when it claims with the code a minute later, then it is paired.',
          () async {
            now = now.add(oneMinute);
            final token = await pairing.claim(
              DevicePlatform.android,
              code: code,
              source: '127.0.0.1',
            );

            expect(await pairs(pairing, token), isTrue);
          },
        );

        test(
          'when a phone from another source claims with the code, then it is paired.',
          () async {
            final token = await pairing.claim(
              DevicePlatform.android,
              code: code,
              source: '192.168.1.40',
            );

            expect(await pairs(pairing, token), isTrue);
          },
        );
      },
    );

    test('Given the pairing on a PC with no openssl, where no phone pairs, '
        'when your app opens Pair a phone, '
        'then it ends with why, and no code.', () async {
      final pairing = pairingHere()..noWifi = pairingNeedsOpenssl;

      final events = <PhonePairingEvent>[];
      final why = await failureOf(
        () => pairing.pairPhone().forEach(events.add),
      );

      expect(
        (events.length, (why! as AgentException).message),
        (
          0,
          'Ruddr needs openssl to pair a phone, and it isn\'t installed. '
              'Install it, then restart your PC.',
        ),
      );
    });

    group(
      'Given your app\'s Pair a phone panel open, its codes\' five minutes held,',
      () {
        late Pairing pairing;
        late TimerGate expiry;
        late List<PhonePairingEvent> events;
        late bool ended;
        late StreamSubscription<PhonePairingEvent> panel;

        setUp(() async {
          pairing = pairingHere();
          expiry = TimerGate(fiveMinutes);
          events = [];
          ended = false;
          panel = expiry.run(
            () => pairing.pairPhone().listen(
              events.add,
              onDone: () => ended = true,
            ),
          );
          addTearDown(panel.cancel);
          await until(() => events.isNotEmpty);
        });

        group('when a phone claims with the code it shows,', () {
          setUp(() async {
            await pairing.claim(
              DevicePlatform.android,
              code: events.first.code!.code,
            );
            await until(() => ended);
          });

          test(
            'then the stream shows the code, then says an Android phone paired, and ends.',
            () {
              expect(
                [for (final event in events) (event.kind, event.platform)],
                [
                  (PhonePairingEventKind.code, null),
                  (PhonePairingEventKind.paired, DevicePlatform.android),
                ],
              );
            },
          );
        });

        group(
          'when the code\'s five minutes end, and a phone claims with it then,',
          () {
            late Object? failure;

            setUp(() async {
              now = now.add(fiveMinutes);
              expiry.fire();
              await until(() => events.length == 2);
              failure = await failureOf(
                () => pairing.claim(
                  DevicePlatform.android,
                  code: events.first.code!.code,
                ),
              );
            });

            test('then the stream shows another code.', () {
              expect(
                [
                  for (final event in events)
                    (event.kind, event.code?.code == events.first.code!.code),
                ],
                [
                  (PhonePairingEventKind.code, true),
                  (PhonePairingEventKind.code, false),
                ],
              );
            });

            test('then the claim is refused, as the code ended.', () {
              expect(failure, isA<AgentException>());
            });
          },
        );

        group(
          'when a phone through the Wi-Fi listener claims with five wrong codes,',
          () {
            setUp(() async {
              await wrongClaims(pairing, [
                'AAA-AAA',
                'AAA-AAB',
                'AAA-AAC',
                'AAA-AAD',
                'AAA-AAE',
              ], source: '127.0.0.1');
              await until(() => events.length == 2);
            });

            test(
              'then the stream shows another code, in place of the one that ended.',
              () {
                expect(
                  [
                    for (final event in events)
                      (event.kind, event.code?.code == events.first.code!.code),
                  ],
                  [
                    (PhonePairingEventKind.code, true),
                    (PhonePairingEventKind.code, false),
                  ],
                );
              },
            );
          },
        );

        group('when the pairing is reset,', () {
          setUp(() async {
            await pairing.reset();
            await until(() => ended);
          });

          test('then the stream ends, having shown its one code alone.', () {
            expect(
              [for (final event in events) event.kind],
              [PhonePairingEventKind.code],
            );
          });
        });

        group(
          'when the panel closes, and a phone claims with its code then,',
          () {
            late Object? failure;

            setUp(() async {
              await panel.cancel();
              failure = await failureOf(
                () => pairing.claim(
                  DevicePlatform.android,
                  code: events.first.code!.code,
                ),
              );
            });

            test('then the claim is refused, as the code ended with it.', () {
              expect(failure, isA<AgentException>());
            });
          },
        );
      },
    );

    group(
      'Given your app\'s Pair a phone panel open, its codes\' five minutes held, '
      'and its code\'s five minutes ended, with the database held as the next code is made,',
      () {
        late TimerGate expiry;
        late Completer<void> held;
        late StreamSubscription<PhonePairingEvent> panel;

        setUp(() async {
          var holding = false;
          held = Completer<void>();
          final pairing = Pairing(
            withSession: <T>(action) async {
              if (holding) await held.future;
              return action(sessionBuilder.build());
            },
            now: () => now,
          );
          expiry = TimerGate(fiveMinutes);
          final events = <PhonePairingEvent>[];
          panel = expiry.run(() => pairing.pairPhone().listen(events.add));
          await until(() => events.isNotEmpty);
          holding = true;
          now = now.add(fiveMinutes);
          expiry.fire();
        });

        test(
          'when the panel closes, and the database answers then, '
          'then no code\'s five minutes are held any more.',
          () async {
            final closing = panel.cancel();
            held.complete();
            await closing;

            expect(expiry.pending, isFalse);
          },
        );
      },
    );

    group(
      'Given the pairing on a Mac, your network let in by Pair a phone\'s open panel, and shut out only once the calls under way on it are answered,',
      () {
        late Pairing pairing;
        late Completer<void> shutting;
        late Completer<void> answered;
        late StreamSubscription<PhonePairingEvent> panel;

        setUp(() async {
          shutting = Completer<void>();
          answered = Completer<void>();
          pairing = pairingHere()
            ..network = ({required open}) async {
              if (open) return true;
              shutting.complete();
              await untilDone(answered.future, 'the claim to be answered');
              return true;
            };
          final events = <PhonePairingEvent>[];
          panel = pairing.pairPhone().listen(events.add);
          await until(() => events.isNotEmpty, what: 'the panel\'s first code');
        });

        test(
          'when the panel closes, and a phone\'s claim with a wrong code is under way on it, '
          'then the claim is answered, as wrong, before your network is shut out (S573).',
          () async {
            await panel.cancel();
            await untilDone(shutting.future, 'your network to be shutting');
            final failure = await untilDone(
              failureOf(
                () => pairing.claim(
                  DevicePlatform.android,
                  code: 'AAA-AAA',
                  source: '192.168.1.40',
                ),
              ),
              'the claim\'s answer',
            );
            answered.complete();

            expect(
              failure,
              isA<AgentException>().having(
                (error) => error.message,
                'message',
                startsWith('that code pairs nothing'),
              ),
            );
          },
        );
      },
    );

    group(
      'Given the pairing on a Mac, Pair a phone open and your network let in by it, its first code waiting for ruddr.sh to take its ticket,',
      () {
        late Completer<String?> took;
        late Completer<void> shut;
        late StreamSubscription<PhonePairingEvent> panel;

        setUp(() async {
          final waiting = Completer<void>();
          final letIn = Completer<void>();
          took = Completer<String?>();
          shut = Completer<void>();
          final pairing = pairingHere()
            ..network = ({required open}) async {
              (open ? letIn : shut).complete();
              return true;
            }
            ..ticket = () {
              waiting.complete();
              return took.future;
            };
          panel = pairing.pairPhone().listen((_) {});
          await untilDone(letIn.future, 'your network to be let in');
          await untilDone(waiting.future, 'the first code to wait');
        });

        test('when the panel closes, '
            'then your network is shut out before ruddr.sh answers.', () async {
          final closing = panel.cancel();
          await untilDone(shut.future, 'your network to be shut out');
          final answered = took.isCompleted;
          took.complete(null);
          await closing;

          expect(answered, isFalse);
        });
      },
    );

    group('Given a pairing whose database fails,', () {
      late Pairing pairing;

      setUp(() {
        pairing = Pairing(
          withSession: <T>(_) =>
              Future<T>.error(StateError('the database is down')),
          now: () => now,
        );
      });

      test(
        'when your app\'s Pair a phone panel opens, '
        'then it gets the database\'s failure, and ends.',
        () async {
          final failures = <Object>[];
          var ended = false;
          final panel = pairing.pairPhone().listen(
            (_) {},
            onError: failures.add,
            onDone: () => ended = true,
          );
          addTearDown(panel.cancel);

          await until(() => ended);

          expect(failures, [isA<StateError>()]);
        },
      );
    });
  });
}
