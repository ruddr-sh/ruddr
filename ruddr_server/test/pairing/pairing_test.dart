import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:ruddr_server/src/team/tokens.dart' show tokenHashOf;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/shown_code.dart';

/// Answering as you takes the app's own token, given at pairing (S269;
/// platform.md, *Answering as you*; pairing/p1 A): the open claim, a
/// phone's pushed code, a code a paired app made, and the reset.
void main() {
  withServerpod('Pairing', (sessionBuilder, endpoints) {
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

    /// A push target registered on [platform] as [fcmToken] before any
    /// pairing.
    Future<Device> targetBefore(String fcmToken, DevicePlatform platform) =>
        Device.db.insertRow(
          sessionBuilder.build(),
          Device(
            platform: platform,
            fcmToken: fcmToken,
            registeredAt: DateTime.utc(2026, 11, 1),
          ),
        );

    /// [code], as the server pushed it to [target] before codes stopped
    /// being pushed (S449): kept with no time it ends.
    Future<void> pushedBefore(Device target, String code) =>
        PairingCode.db.insertRow(
          sessionBuilder.build(),
          PairingCode(
            codeHash: tokenHashOf(Pairing.typedCode(code)),
            deviceId: target.id,
          ),
        );

    setUp(() {
      now = DateTime.utc(2026, 12, 1, 9);
    });

    group('Given no app paired,', () {
      late Pairing pairing;

      setUp(() {
        pairing = pairingHere();
      });

      group('when your desktop app claims with no code,', () {
        late String token;
        late List<PairedDevice> rows;
        late bool authorized;

        setUp(() async {
          token = await pairing.claim(DevicePlatform.windows);
          rows = await PairedDevice.db.find(sessionBuilder.build());
          authorized = await pairs(pairing, token);
        });

        test('then its token is taken as a paired app\'s.', () {
          expect(authorized, isTrue);
        });

        test(
          'then the server keeps its SHA-256 alone, as the open claim\'s.',
          () {
            expect(
              [for (final row in rows) (row.tokenHash, row.way)],
              [(tokenHashOf(token), PairingWay.open)],
            );
          },
        );
      });

      test(
        'when two apps claim with no code at once, then the first is paired and the second refused.',
        () async {
          final claims = await Future.wait([
            failureOf(() => pairing.claim(DevicePlatform.windows)),
            failureOf(() => pairing.claim(DevicePlatform.windows)),
          ]);

          expect(
            [for (final failure in claims) failure is AgentException],
            [false, true],
          );
        },
      );

      test(
        'when a token no app was given calls, then it is taken as no paired app\'s.',
        () async {
          expect(
            await pairs(pairing, 'bm8tYXBwLXdhcy1naXZlbi10aGlzLXRva2VuIQ'),
            isFalse,
          );
        },
      );
    });

    group('Given your desktop app holding the open claim,', () {
      late Pairing pairing;

      setUp(() async {
        pairing = pairingHere();
        await pairing.claim(DevicePlatform.windows);
      });

      test(
        'when it makes a code, then it reads as three letters or digits, a dash and three more, none that reads as another.',
        () async {
          final code = (await codeShown(pairing)).code;

          expect(
            code,
            matches(RegExp(r'^[2-9A-HJKMNP-Z]{3}-[2-9A-HJKMNP-Z]{3}$')),
          );
        },
      );

      test(
        'when another app claims with no code, then it is refused as unauthorized, naming `ruddr pairing reset`.',
        () async {
          final failure = await failureOf(
            () => pairing.claim(DevicePlatform.windows),
          );

          expect(
            failure,
            isA<AgentException>()
                .having((e) => e.kind, 'kind', AgentErrorKind.unauthorized)
                .having(
                  (e) => e.message,
                  'message',
                  'another app is paired with $yourPc. To replace it, run '
                      '`ruddr pairing reset` in a terminal',
                ),
          );
        },
      );

      test(
        'when a desktop app with no token asks where it stands, then it is told the claim is held.',
        () async {
          final state = await pairing.stateOf(sessionBuilder.build());

          expect(state.stand, PairingStand.held);
        },
      );
    });

    group(
      'Given your phone\'s push target "phone-1" and your desktop\'s "desk-1" registered before any pairing,',
      () {
        late Device phone;

        setUp(() async {
          phone = await targetBefore('phone-1', DevicePlatform.android);
          await targetBefore('desk-1', DevicePlatform.windows);
        });

        test(
          'when your phone\'s app watches where it stands, naming "phone-1", then it is told it waits for a code.',
          () async {
            final first = await untilDone(
              pairingHere()
                  .watch(sessionBuilder.build(), pushTarget: 'phone-1')
                  .first,
              'the phone\'s first stand',
            );

            expect(first.stand, PairingStand.waiting);
          },
        );

        group(
          'and the code "PUSHEDBEFORE7" pushed to "phone-1" before codes stopped being pushed (S449),',
          () {
            setUp(() async {
              await pushedBefore(phone, 'PUSHEDBEFORE7');
            });

            group('when the phone claims with that code,', () {
              late bool authorized;
              late int? targetPairing;
              late int? tokenPairing;

              setUp(() async {
                final pairing = pairingHere();
                final token = await pairing.claim(
                  DevicePlatform.android,
                  code: 'PUSHEDBEFORE7',
                );
                authorized = await pairs(pairing, token);
                final target = await Device.db.findById(
                  sessionBuilder.build(),
                  phone.id!,
                );
                targetPairing = target?.pairedDeviceId;
                final paired = await PairedDevice.db.findFirstRow(
                  sessionBuilder.build(),
                  where: (t) => t.tokenHash.equals(tokenHashOf(token)),
                );
                tokenPairing = paired?.id;
              });

              test('then its token is taken as a paired app\'s.', () {
                expect(authorized, isTrue);
              });

              test('then its push target is held by its pairing.', () {
                expect(targetPairing, allOf(isNotNull, tokenPairing));
              });
            });

            test(
              'when the phone claims with that code, then your desktop app\'s claim with no code still pairs it.',
              () async {
                final pairing = pairingHere();
                await pairing.claim(
                  DevicePlatform.android,
                  code: 'PUSHEDBEFORE7',
                );

                final desktop = await pairing.claim(DevicePlatform.windows);

                expect(await pairs(pairing, desktop), isTrue);
              },
            );
          },
        );
      },
    );

    group(
      'Given your phone\'s push target "phone-1" registered by your paired phone,',
      () {
        setUp(() async {
          final paired = await PairedDevice.db.insertRow(
            sessionBuilder.build(),
            PairedDevice(
              tokenHash: tokenHashOf('the-phone-token'),
              way: PairingWay.pushed,
              platform: DevicePlatform.android,
              pairedAt: now,
            ),
          );
          final phone = await targetBefore('phone-1', DevicePlatform.android);
          await Device.db.updateRow(
            sessionBuilder.build(),
            phone.copyWith(pairedDeviceId: paired.id),
          );
        });

        test(
          'when a phone with no token naming that target asks where it stands, then it is told its claim is held.',
          () async {
            final state = await pairingHere().stateOf(
              sessionBuilder.build(),
              pushTarget: 'phone-1',
            );

            expect(state.stand, PairingStand.held);
          },
        );
      },
    );

    group('Given your paired app made a code at 9:00,', () {
      late Pairing pairing;
      late String code;

      setUp(() async {
        pairing = pairingHere();
        code = (await codeShown(pairing)).code;
      });

      test(
        'when a new device claims with it at 9:04, typed in lower case with no dash, then it is paired by a code.',
        () async {
          now = DateTime.utc(2026, 12, 1, 9, 4);

          final token = await pairing.claim(
            DevicePlatform.android,
            code: code.replaceAll('-', '').toLowerCase(),
          );

          final row = await PairedDevice.db.findFirstRow(
            sessionBuilder.build(),
            where: (t) => t.tokenHash.equals(tokenHashOf(token)),
          );
          expect(row?.way, PairingWay.code);
        },
      );

      test(
        'when a new device claims with it at 9:06, then it is refused, as past its 5 minutes.',
        () async {
          now = DateTime.utc(2026, 12, 1, 9, 6);

          final failure = await failureOf(
            () => pairing.claim(DevicePlatform.android, code: code),
          );

          expect(
            failure,
            isA<AgentException>().having(
              (e) => e.message,
              'message',
              'that code pairs nothing: it\'s wrong, used, or past its 5 '
                  'minutes',
            ),
          );
        },
      );

      test(
        'when two devices claim with it one after the other, then the second is refused.',
        () async {
          await pairing.claim(DevicePlatform.android, code: code);

          final failure = await failureOf(
            () => pairing.claim(DevicePlatform.android, code: code),
          );

          expect(failure, isA<AgentException>());
        },
      );
    });

    group(
      'Given your desktop app paired by the open claim, and your phone by the code "PUSHEDBEFORE7" pushed to its target "phone-1" before codes stopped being pushed (S449),',
      () {
        late Pairing pairing;
        late String desktop;
        late String phone;
        late List<int> apps;

        setUp(() async {
          pairing = pairingHere();
          await pushedBefore(
            await targetBefore('phone-1', DevicePlatform.android),
            'PUSHEDBEFORE7',
          );
          desktop = await pairing.claim(DevicePlatform.windows);
          phone = await pairing.claim(
            DevicePlatform.android,
            code: 'PUSHEDBEFORE7',
          );
          apps = [
            for (final row in await PairedDevice.db.find(
              sessionBuilder.build(),
              orderBy: (t) => t.id,
            ))
              row.id!,
          ];
        });

        group('when the pairing is reset,', () {
          late List<int> revoked;
          late int unpaired;
          late PairingState desktopState;
          late (bool, bool) cachedTokens;
          late (bool, bool) storedTokens;

          setUp(() async {
            revoked = [];
            unpaired = await pairing.reset(
              revoke: (app) async => revoked.add(app),
            );
            desktopState = await pairing.stateOf(sessionBuilder.build());
            cachedTokens = (
              await pairs(pairing, desktop),
              await pairs(pairing, phone),
            );
            final fresh = pairingHere();
            storedTokens = (
              await pairs(fresh, desktop),
              await pairs(fresh, phone),
            );
          });

          test('then it says it unpaired both apps.', () {
            expect(unpaired, 2);
          });

          test('then neither token is taken any more.', () {
            expect(cachedTokens, (false, false));
          });

          test(
            'then a pairing read afresh from the database takes neither token.',
            () {
              expect(storedTokens, (false, false));
            },
          );

          test('then both apps\' streams are closed.', () {
            expect(revoked, apps);
          });

          test(
            'then your desktop app, asking where it stands, is told the open claim is free.',
            () {
              expect(desktopState.stand, PairingStand.open);
            },
          );
        });

        test(
          'when the pairing is reset and the phone claims with a code your paired app made, as Pair a phone\'s QR carries, then the phone is paired again.',
          () async {
            await pairing.reset();
            await pairing.claim(DevicePlatform.windows);
            final code = (await codeShown(pairing)).code;

            final token = await pairing.claim(
              DevicePlatform.android,
              code: code,
            );

            expect(await pairs(pairing, token), isTrue);
          },
        );
      },
    );

    group('Given a desktop app with no token watching where it stands,', () {
      late Pairing pairing;
      late List<PairingStand> told;

      setUp(() async {
        pairing = pairingHere();
        told = [];
        final watching = pairing
            .watch(sessionBuilder.build())
            .listen((state) => told.add(state.stand));
        addTearDown(watching.cancel);
        await until(() => told.isNotEmpty, what: 'its first state');
      });

      test(
        'when another app takes the open claim, then it is told the claim is open, then held.',
        () async {
          await pairing.claim(DevicePlatform.windows);
          await until(() => told.length > 1, what: 'its next state');

          expect(told, [PairingStand.open, PairingStand.held]);
        },
      );
    });
  });
}
