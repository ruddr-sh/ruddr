import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:ruddr_server/src/serial.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/shown_code.dart';

/// An app on its server's own computer can always pair, with no terminal
/// (A537; platform.md, *Answering as you*), on the test's database: a claim
/// whose answer was lost, asked again with its secret, pairs the app that
/// asked it and no other, until a call carries its token; and Pair this app
/// pairs a desktop in the place of the one paired before it, your phones
/// staying paired.
void main() {
  withServerpod('Claims asked again', (sessionBuilder, endpoints) {
    late List<String> said;

    // The test's database, whose one transaction takes one call at a time.
    final database = Serial('the test database');

    /// The pairing on the test's database, as a server that just started
    /// reads it, each line it logs in [said].
    Pairing serverStarts() => Pairing(
      withSession: <T>(action) =>
          database.run(() => action(sessionBuilder.build())),
      now: () => DateTime.utc(2026, 12, 25, 9),
      log: said.add,
    );

    /// Whether a call that carries [token] is taken by [pairing] as a paired
    /// app's.
    Future<bool> takes(Pairing pairing, String token) async =>
        await pairing.authenticate(sessionBuilder.build(), token) != null;

    /// The paired app whose token a call carries, by its id.
    Future<int> calls(Pairing pairing, String token) async => int.parse(
      (await pairing.authenticate(
        sessionBuilder.build(),
        token,
      ))!.userIdentifier,
    );

    /// The session of a call the paired app [app] makes.
    Session callOf(int app) => sessionBuilder
        .copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            '$app',
            {Pairing.owner},
          ),
        )
        .build();

    /// What refuses [claim], in the server's words; none when it pairs.
    Future<String?> refusalOf(Future<String> claim) => claim.then<String?>(
      (_) => null,
      onError: (Object error) => (error as AgentException).message,
    );

    final held =
        'another app is paired with $yourPc. To replace it, run '
        '`ruddr pairing reset` in a terminal';

    setUp(() => said = []);

    group(
      'Given your desktop app paired by its claim with the secret "of-this-app", its answer lost on the way, so that no call carried its token,',
      () {
        late Pairing pairing;
        late String lost;

        setUp(() async {
          pairing = serverStarts();
          lost = await pairing.claim(
            DevicePlatform.windows,
            secret: 'of-this-app',
          );
        });

        group('when it claims again with "of-this-app",', () {
          late bool taken;
          late bool lostTaken;
          late int paired;

          setUp(() async {
            final again = await pairing.claim(
              DevicePlatform.windows,
              secret: 'of-this-app',
            );
            lostTaken = await takes(pairing, lost);
            taken = await takes(pairing, again);
            paired = await PairedDevice.db.count(sessionBuilder.build());
          });

          test('then the token it is given is taken as its own.', () {
            expect(taken, isTrue);
          });

          test('then the token that was lost is taken as nobody\'s.', () {
            expect(lostTaken, isFalse);
          });

          test('then it is paired once.', () {
            expect(paired, 1);
          });
        });

        test(
          'when the server restarts, and it claims again with "of-this-app", then the token it is given is taken as its own.',
          () async {
            final restarted = serverStarts();
            final again = await restarted.claim(
              DevicePlatform.windows,
              secret: 'of-this-app',
            );

            expect(await takes(restarted, again), isTrue);
          },
        );

        test(
          'when another app claims with the secret "of-another", then it is refused, the pairing being held.',
          () async {
            final refusal = await refusalOf(
              pairing.claim(DevicePlatform.windows, secret: 'of-another'),
            );

            expect(refusal, held);
          },
        );

        test(
          'when an app from before claims, which names no secret, then it is refused, the pairing being held.',
          () async {
            final refusal = await refusalOf(
              pairing.claim(DevicePlatform.windows),
            );

            expect(refusal, held);
          },
        );
      },
    );

    group(
      'Given your desktop app paired by its claim with the secret "of-this-app", and a call that carried its token,',
      () {
        late Pairing pairing;
        late String token;

        setUp(() async {
          pairing = serverStarts();
          token = await pairing.claim(
            DevicePlatform.windows,
            secret: 'of-this-app',
          );
          await calls(pairing, token);
        });

        test(
          'when a claim comes with "of-this-app" again, then it is refused, the pairing being held.',
          () async {
            final refusal = await refusalOf(
              pairing.claim(DevicePlatform.windows, secret: 'of-this-app'),
            );

            expect(refusal, held);
          },
        );

        test(
          'when the server restarts, and a claim comes with "of-this-app" again, then it is refused, the pairing being held.',
          () async {
            final refusal = await refusalOf(
              serverStarts().claim(
                DevicePlatform.windows,
                secret: 'of-this-app',
              ),
            );

            expect(refusal, held);
          },
        );
      },
    );

    group('Given no app paired,', () {
      group(
        'when an app claims with the secret "of-this-app", and again before the first answer came,',
        () {
          late List<bool> taken;

          setUp(() async {
            final pairing = serverStarts();
            final tokens = await Future.wait([
              pairing.claim(DevicePlatform.windows, secret: 'of-this-app'),
              pairing.claim(DevicePlatform.windows, secret: 'of-this-app'),
            ]);
            taken = [
              await takes(pairing, tokens.first),
              await takes(pairing, tokens.last),
            ];
          });

          test('then the token of the last answer alone is taken.', () {
            expect(taken, [false, true]);
          });
        },
      );

      test(
        'when two apps claim at once, with the secrets "of-this-app" and "of-another", then the first is paired and the second refused.',
        () async {
          final pairing = serverStarts();
          final refusals = await Future.wait([
            refusalOf(
              pairing.claim(DevicePlatform.windows, secret: 'of-this-app'),
            ),
            refusalOf(
              pairing.claim(DevicePlatform.windows, secret: 'of-another'),
            ),
          ]);

          expect(refusals, [isNull, held]);
        },
      );
    });

    group(
      'Given a phone paired by its claim with a code your app made and the secret "of-the-phone", its answer lost on the way, so that no call carried its token,',
      () {
        late Pairing pairing;
        late String code;

        setUp(() async {
          pairing = serverStarts();
          code = (await codeShown(pairing)).code;
          await pairing.claim(
            DevicePlatform.android,
            code: code,
            secret: 'of-the-phone',
          );
        });

        test(
          'when it claims again with that code and "of-the-phone", then the token it is given is taken as its own.',
          () async {
            final again = await pairing.claim(
              DevicePlatform.android,
              code: code,
              secret: 'of-the-phone',
            );

            expect(await takes(pairing, again), isTrue);
          },
        );

        test(
          'when another phone claims with that code and the secret "of-another", then it is refused, the code being used.',
          () async {
            final refusal = await refusalOf(
              pairing.claim(
                DevicePlatform.android,
                code: code,
                secret: 'of-another',
              ),
            );

            expect(
              refusal,
              'that code pairs nothing: it\'s wrong, used, or past its 5 '
              'minutes',
            );
          },
        );
      },
    );

    group(
      'Given your desktop app paired, holding its watch open, and your phone paired with a code it made,',
      () {
        late Pairing pairing;
        late String before;
        late String phone;
        late List<String> happened;

        setUp(() async {
          pairing = serverStarts();
          before = await pairing.claim(DevicePlatform.windows);
          phone = await pairing.claim(
            DevicePlatform.android,
            code: (await codeShown(pairing)).code,
          );
          happened = [];
          final watch = pairing
              .watch(callOf(await calls(pairing, before)))
              .listen((state) => happened.add('told ${state.stand.name}'));
          addTearDown(watch.cancel);
          await until(
            () => happened.isNotEmpty,
            what: 'your desktop app to be told that it stands paired',
          );
        });

        group(
          'when another desktop app is paired in its place, as your click on Pair this app asks,',
          () {
            late ({bool now, bool before, bool phone}) taken;

            setUp(() async {
              final now = await pairing.claim(
                DevicePlatform.windows,
                secret: 'of-this-app',
                instead: true,
                revoke: (app) async => happened.add('its streams closed'),
              );
              taken = (
                now: await takes(pairing, now),
                before: await takes(pairing, before),
                phone: await takes(pairing, phone),
              );
            });

            test('then it is paired, and the one before it no more.', () {
              expect((taken.now, taken.before), (true, false));
            });

            test('then your phone stays paired.', () {
              expect(taken.phone, isTrue);
            });

            test(
              'then the one before it is told that the pairing is held before its streams close.',
              () {
                expect(happened, [
                  'told paired',
                  'told held',
                  'its streams closed',
                ]);
              },
            );

            test('then the server logs that it was paired so.', () {
              expect(
                said.last,
                'paired a windows app (open), in the place of the one paired '
                'before it',
              );
            });
          },
        );

        test(
          'when another desktop app is paired in its place, and then it in that one\'s, then it and your phone alone are paired.',
          () async {
            final other = await pairing.claim(
              DevicePlatform.windows,
              instead: true,
            );
            final again = await pairing.claim(
              DevicePlatform.windows,
              instead: true,
            );

            expect(
              (
                again: await takes(pairing, again),
                other: await takes(pairing, other),
                phone: await takes(pairing, phone),
              ),
              (again: true, other: false, phone: true),
            );
          },
        );

        test(
          'when another desktop app is paired in its place with the secret "of-this-app", its answer lost, and claims again with it, then the token it is given is taken as its own.',
          () async {
            await pairing.claim(
              DevicePlatform.windows,
              secret: 'of-this-app',
              instead: true,
            );
            final again = await pairing.claim(
              DevicePlatform.windows,
              secret: 'of-this-app',
            );

            expect(await takes(pairing, again), isTrue);
          },
        );
      },
    );
  });
}
