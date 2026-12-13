import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/team/tokens.dart' show tokenHashOf;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Answering as you takes the app's own token, given at pairing (S269;
/// platform.md, *Answering as you*; pairing/p1 A): the open claim, a
/// phone's pushed code, a code a paired app made, and the reset.
void main() {
  withServerpod('Pairing', (sessionBuilder, endpoints) {
    late DateTime now;
    late List<(Device, String)> pushed;

    /// The pairing on the test's database, at the test's [now], pushing
    /// into [pushed].
    Pairing pairingHere() => Pairing(
      withSession: <T>(action) => action(sessionBuilder.build()),
      pushCode: (device, code) async {
        pushed.add((device, code));
        return true;
      },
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

    setUp(() {
      now = DateTime.utc(2026, 12, 1, 9);
      pushed = [];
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
          final code = (await pairing.makeCode()).code;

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
                  'another app holds this server\'s first pairing: in your '
                      'own terminal, run `ruddr pairing reset`',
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

        group('when the server starts and pushes the codes,', () {
          late Pairing pairing;
          late PairingState state;

          setUp(() async {
            pairing = pairingHere();
            await pairing.pushCodes();
            state = await pairing.stateOf(
              sessionBuilder.build(),
              pushTarget: 'phone-1',
            );
          });

          test('then the phone\'s target alone is pushed a code.', () {
            expect(
              [for (final (device, _) in pushed) device.fcmToken],
              [
                'phone-1',
              ],
            );
          });

          test('then the phone, unpaired, is told its code is on its way.', () {
            expect(state.stand, PairingStand.waiting);
          });
        });

        group('when the phone claims with the code pushed to it,', () {
          late bool authorized;
          late int? targetPairing;
          late int? tokenPairing;

          setUp(() async {
            final pairing = pairingHere();
            await pairing.pushCodes();
            final (_, code) = pushed.single;
            final token = await pairing.claim(
              DevicePlatform.android,
              code: code,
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

        group(
          'when your phone\'s app watches where it stands, naming "phone-1",',
          () {
            late PairingState first;

            setUp(() async {
              first = await pairingHere()
                  .watch(sessionBuilder.build(), pushTarget: 'phone-1')
                  .first;
            });

            test('then the phone\'s target alone is pushed a code.', () {
              expect(
                [for (final (device, _) in pushed) device.fcmToken],
                ['phone-1'],
              );
            });

            test('then it is told its code is on its way.', () {
              expect(first.stand, PairingStand.waiting);
            });
          },
        );

        test(
          'when your phone\'s app, of a build that dropped the code pushed at the server\'s start, is updated and watches where it stands, then the code pushed to it as it watched pairs it.',
          () async {
            final pairing = pairingHere();
            await pairing.pushCodes();
            pushed.clear();

            await pairing
                .watch(sessionBuilder.build(), pushTarget: 'phone-1')
                .first;
            final (_, code) = pushed.single;
            final token = await pairing.claim(
              DevicePlatform.android,
              code: code,
            );
            final authorized = await pairs(pairing, token);

            expect(authorized, isTrue);
          },
        );

        test(
          'when the phone claims with its pushed code and the server starts again, then the phone\'s target is pushed no new code.',
          () async {
            final pairing = pairingHere();
            await pairing.pushCodes();
            final (_, code) = pushed.single;
            await pairing.claim(DevicePlatform.android, code: code);
            pushed.clear();

            await pairingHere().pushCodes();

            expect(pushed, isEmpty);
          },
        );

        test(
          'when the phone claims with its pushed code, then your desktop app\'s claim with no code still pairs it.',
          () async {
            final pairing = pairingHere();
            await pairing.pushCodes();
            final (_, code) = pushed.single;
            await pairing.claim(DevicePlatform.android, code: code);

            final desktop = await pairing.claim(DevicePlatform.windows);

            expect(await pairs(pairing, desktop), isTrue);
          },
        );

        test(
          'when the server starts twice before the phone claims, then the first code pairs nothing and the second pairs it.',
          () async {
            final pairing = pairingHere();
            await pairing.pushCodes();
            await pairing.pushCodes();
            final [(_, first), (_, second)] = pushed;

            final firstClaim = await failureOf(
              () => pairing.claim(DevicePlatform.android, code: first),
            );
            final token = await pairing.claim(
              DevicePlatform.android,
              code: second,
            );

            expect(
              (
                firstClaim is AgentException,
                await pairs(pairing, token),
              ),
              (true, true),
            );
          },
        );
      },
    );

    group(
      'Given the push targets of two phones, "phone-1" and "phone-2", registered before any pairing,',
      () {
        setUp(() async {
          await targetBefore('phone-1', DevicePlatform.android);
          await targetBefore('phone-2', DevicePlatform.android);
        });

        test(
          'when the app on "phone-1" watches where it stands, naming its target, then its target alone is pushed a code.',
          () async {
            await pairingHere()
                .watch(sessionBuilder.build(), pushTarget: 'phone-1')
                .first;

            expect(
              [for (final (device, _) in pushed) device.fcmToken],
              ['phone-1'],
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
          'when the server starts, then it pushes the target no code.',
          () async {
            await pairingHere().pushCodes();

            expect(pushed, isEmpty);
          },
        );

        test(
          'when a phone with no token watches where it stands, naming that target, then it pushes the target no code.',
          () async {
            await pairingHere()
                .watch(sessionBuilder.build(), pushTarget: 'phone-1')
                .first;

            expect(pushed, isEmpty);
          },
        );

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
        code = (await pairing.makeCode()).code;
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
      'Given your desktop app paired by the open claim, and your phone by the code pushed to its target "phone-1",',
      () {
        late Pairing pairing;
        late String desktop;
        late String phone;
        late List<int> apps;

        setUp(() async {
          pairing = pairingHere();
          await targetBefore('phone-1', DevicePlatform.android);
          desktop = await pairing.claim(DevicePlatform.windows);
          await pairing.pushCodes();
          final (_, code) = pushed.single;
          phone = await pairing.claim(DevicePlatform.android, code: code);
          apps = [
            for (final row in await PairedDevice.db.find(
              sessionBuilder.build(),
              orderBy: (t) => t.id,
            ))
              row.id!,
          ];
          pushed.clear();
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

          test('then the phone\'s target alone is pushed a fresh code.', () {
            expect(
              [for (final (device, _) in pushed) device.fcmToken],
              [
                'phone-1',
              ],
            );
          });

          test(
            'then your desktop app, asking where it stands, is told the open claim is free.',
            () {
              expect(desktopState.stand, PairingStand.open);
            },
          );
        });

        test(
          'when the pairing is reset and the phone claims with the code pushed after it, then the phone is paired again.',
          () async {
            await pairing.reset();
            final (_, code) = pushed.single;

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
