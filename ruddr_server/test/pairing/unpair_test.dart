import 'dart:async';

import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/anywhere_record.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/serial.dart';
import 'package:serverpod/serverpod.dart' show Session, UuidValue;
import 'package:test/test.dart';

import '../account/support/account_world.dart';
import '../calls/support/pushes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/shown_code.dart';

/// Unpair ends one phone, from the list of them on your desktop or on the
/// phone itself (S574; phone.md, On your own Wi-Fi; unpair/p1 B): the pairing
/// on the test's database, on a clock the test moves, with the machine signed
/// in to a stand-in cloud (AccountWorld) that takes its keys and its pushes.
void main() {
  // Each a key of 32 bytes of one value, so its hex reads as that byte 32
  // times.
  final serverKey = endpointIdOf(List.filled(32, 0x5e));
  final pixelKey = endpointIdOf(List.filled(32, 0xa1));
  final iPhoneKey = endpointIdOf(List.filled(32, 0xb2));
  String hex(int byte) => byte.toRadixString(16) * 32;

  withServerpod('Unpair', (sessionBuilder, endpoints) {
    late DateTime now;

    // The test's database, whose one transaction takes one call at a time.
    final database = Serial('the test database');

    /// The pairing on the test's database, at the test's [now].
    Pairing pairingHere() => Pairing(
      withSession: <T>(action) =>
          database.run(() => action(sessionBuilder.build())),
      now: () => now,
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

    /// A phone on [platform] paired with a code your app made, naming its
    /// EndpointId [key] and its [model], and registered for pushes as
    /// [pushTarget]: its token, and its paired app's id.
    Future<({String token, int app})> paired(
      Pairing pairing,
      DevicePlatform platform, {
      required String key,
      required String? model,
      required String pushTarget,
    }) async {
      final token = await pairing.claim(
        platform,
        code: (await codeShown(pairing)).code,
        deviceEndpointId: key,
        model: model,
      );
      final app = int.parse(
        (await pairing.authenticate(
          sessionBuilder.build(),
          token,
        ))!.userIdentifier,
      );
      await devicesOn(sessionBuilder.build).register(
        platform,
        pushTarget,
        pairedDeviceId: app,
        noteKey: NoteKeyPair.generate().publicKey,
      );
      return (token: token, app: app);
    }

    /// Whether [pairing], and one read afresh from the database, take [token]
    /// as a paired app's.
    Future<(bool, bool)> takes(Pairing pairing, String token) async => (
      await pairing.authenticate(sessionBuilder.build(), token) != null,
      await pairingHere().authenticate(sessionBuilder.build(), token) != null,
    );

    /// The phones [pairing] lists now, as it tells them last once [whole]
    /// holds of them.
    Future<List<PairedPhone>> listed(
      Pairing pairing, {
      required bool Function(List<PairedPhone> phones) whole,
    }) => untilDone(
      pairing
          .phones()
          .map((event) => event.phones ?? const [])
          .firstWhere(whole),
      'the phones to be listed so',
    );

    setUp(() {
      now = DateTime.utc(2026, 12, 21, 9);
    });

    group(
      'Given your desktop app paired, with a Pixel 9 registered for pushes as "pixel" and an iPhone as "iphone", '
      'and ruddr.sh told the server\'s key and both phones\',',
      () {
        late AccountWorld world;
        late Pairing pairing;
        late String desktop;
        late ({String token, int app}) pixel;
        late ({String token, int app}) iPhone;
        late FcmSender sender;

        setUp(() async {
          world = await AccountWorld.make(
            machineId: '5d41402abc4b2a76b9719d911017c592',
          );
          await world.serverStarts();
          world.appWatches(world.account.watch());
          await world.signsIn(
            () => world.account.signIn(),
            credential: 'credential-of-devbox',
            account: UuidValue.fromString(
              '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
            ),
          );
          pairing = pairingHere();
          desktop = await pairing.claim(DevicePlatform.windows);
          pixel = await paired(
            pairing,
            DevicePlatform.android,
            key: pixelKey,
            model: 'Pixel 9',
            pushTarget: 'pixel',
          );
          iPhone = await paired(
            pairing,
            DevicePlatform.iOS,
            key: iPhoneKey,
            model: 'iPhone',
            pushTarget: 'iphone',
          );
          final record =
              AnywhereRecord(
                account: world.account,
                server: serverKey,
                phones: pairing.phoneEndpointIds,
              )..follow(
                accountWatch: world.account.watch(),
                pairings: pairing.pairingsMoved,
              );
          addTearDown(record.close);
          await until(
            () => world.cloud.keys.length == 1,
            what: 'ruddr.sh to take the first keys',
          );
          sender = senderThrough(
            world.account.push,
            devices: devicesOn(sessionBuilder.build),
            log: [],
          );
        });

        /// What stands once ruddr.sh took the keys again: which tokens are
        /// taken, the phones it was told, in hex, and whom a call pushed
        /// then goes to.
        Future<
          ({
            (bool, bool) pixel,
            (bool, bool) iPhone,
            (bool, bool) desktop,
            List<String> keys,
            List<String> pushed,
          })
        >
        after() async {
          await until(
            () => world.cloud.keys.length == 2,
            what: 'ruddr.sh to take the keys again',
          );
          await sender.push(41, (
            type: CallType.decision,
            chatId: 12,
            decisionId: 7,
            approvalId: null,
            threadId: null,
          ), null);
          return (
            pixel: await takes(pairing, pixel.token),
            iPhone: await takes(pairing, iPhone.token),
            desktop: await takes(pairing, desktop),
            keys: world.cloud.keys.last.phones,
            pushed: [for (final push in world.cloud.pushes) push.token],
          );
        }

        group(
          'when your desktop unpairs the Pixel 9, and a call is pushed,',
          () {
            late List<int> closed;
            late ({
              (bool, bool) pixel,
              (bool, bool) iPhone,
              (bool, bool) desktop,
              List<String> keys,
              List<String> pushed,
            })
            left;

            setUp(() async {
              closed = [];
              await pairing.unpair(
                pixel.app,
                revoke: (app) async => closed.add(app),
              );
              left = await after();
            });

            test('then the Pixel 9\'s token is taken no more.', () {
              expect(left.pixel, (false, false));
            });

            test(
              'then the iPhone\'s and your desktop app\'s are taken still.',
              () {
                expect(
                  [left.iPhone, left.desktop],
                  [(true, true), (true, true)],
                );
              },
            );

            test('then the Pixel 9\'s streams alone are closed.', () {
              expect(closed, [pixel.app]);
            });

            test('then ruddr.sh keeps the iPhone\'s key alone.', () {
              expect(left.keys, [hex(0xb2)]);
            });

            test('then the call goes to the iPhone alone.', () {
              expect(left.pushed, ['iphone']);
            });
          },
        );

        group('when the Pixel 9 leaves, and a call is pushed,', () {
          late List<int> closed;
          late ({
            (bool, bool) pixel,
            (bool, bool) iPhone,
            (bool, bool) desktop,
            List<String> keys,
            List<String> pushed,
          })
          left;

          setUp(() async {
            closed = [];
            await pairing.leave(
              pixel.app,
              revoke: (app) async => closed.add(app),
            );
            left = await after();
          });

          test('then the Pixel 9\'s token is taken no more.', () {
            expect(left.pixel, (false, false));
          });

          test(
            'then the iPhone\'s and your desktop app\'s are taken still.',
            () {
              expect(
                [left.iPhone, left.desktop],
                [(true, true), (true, true)],
              );
            },
          );

          test('then the Pixel 9\'s streams alone are closed.', () {
            expect(closed, [pixel.app]);
          });

          test('then ruddr.sh keeps the iPhone\'s key alone.', () {
            expect(left.keys, [hex(0xb2)]);
          });

          test('then the call goes to the iPhone alone.', () {
            expect(left.pushed, ['iphone']);
          });
        });

        group(
          'when the Pixel 9 pairs again with a new code, naming its EndpointId, and a call is pushed,',
          () {
            late List<int> closed;
            late (bool, bool) again;
            late ({
              (bool, bool) pixel,
              (bool, bool) iPhone,
              (bool, bool) desktop,
              List<String> keys,
              List<String> pushed,
            })
            left;
            late List<PairedPhone> phones;

            setUp(() async {
              closed = [];
              final token = await pairing.claim(
                DevicePlatform.android,
                code: (await codeShown(pairing)).code,
                deviceEndpointId: pixelKey,
                model: 'Pixel 9',
                revoke: (app) async => closed.add(app),
              );
              again = await takes(pairing, token);
              left = await after();
              phones = await listed(pairing, whole: (_) => true);
            });

            test(
              'then its new token is taken, and the one before no more.',
              () {
                expect([again, left.pixel], [(true, true), (false, false)]);
              },
            );

            test(
              'then the streams of its pairing before alone are closed.',
              () {
                expect(closed, [pixel.app]);
              },
            );

            test('then it\'s listed once, after the iPhone.', () {
              expect(
                [for (final phone in phones) phone.model],
                ['iPhone', 'Pixel 9'],
              );
            });

            test('then ruddr.sh keeps both phones\' keys.', () {
              expect(left.keys, unorderedEquals([hex(0xa1), hex(0xb2)]));
            });

            test('then the call goes to both phones still.', () {
              expect(left.pushed, unorderedEquals(['pixel', 'iphone']));
            });
          },
        );

        test(
          'when your desktop unpairs the Pixel 9 as Pair a phone shows a code, and a new phone claims with that code, '
          'then the new phone is paired.',
          () async {
            final code = (await codeShown(pairing)).code;
            await pairing.unpair(pixel.app);

            final token = await pairing.claim(
              DevicePlatform.android,
              code: code,
            );

            expect(await takes(pairing, token), (true, true));
          },
        );

        test(
          'when your desktop unpairs its own app\'s id, '
          'then your desktop app is paired still, as only a phone is unpaired so.',
          () async {
            final own = int.parse(
              (await pairing.authenticate(
                sessionBuilder.build(),
                desktop,
              ))!.userIdentifier,
            );

            await pairing.unpair(own);

            expect(await takes(pairing, desktop), (true, true));
          },
        );
      },
    );

    group(
      'Given a Pixel 9 paired at 9:00, and an iPhone paired at 9:05, neither connected since,',
      () {
        late Pairing pairing;
        late ({String token, int app}) pixel;

        setUp(() async {
          pairing = pairingHere();
          await pairing.claim(DevicePlatform.windows);
          pixel = await paired(
            pairing,
            DevicePlatform.android,
            key: pixelKey,
            model: 'Pixel 9',
            pushTarget: 'pixel',
          );
          now = DateTime.utc(2026, 12, 21, 9, 5);
          await paired(
            pairing,
            DevicePlatform.iOS,
            key: iPhoneKey,
            model: 'iPhone',
            pushTarget: 'iphone',
          );
        });

        test(
          'when your desktop lists your phones, '
          'then it hears both, not your desktop\'s app, each not here and last here as it paired.',
          () async {
            final phones = await listed(pairing, whole: (_) => true);

            expect(
              [
                for (final phone in phones)
                  (phone.model, phone.platform, phone.here, phone.lastHereAt),
              ],
              [
                (
                  'Pixel 9',
                  DevicePlatform.android,
                  false,
                  DateTime.utc(2026, 12, 21, 9),
                ),
                (
                  'iPhone',
                  DevicePlatform.iOS,
                  false,
                  DateTime.utc(2026, 12, 21, 9, 5),
                ),
              ],
            );
          },
        );

        test(
          'when the Pixel 9 opens its pairing\'s watch twice at 9:10 and closes one at 9:20, '
          'then it\'s listed as here now.',
          () async {
            now = DateTime.utc(2026, 12, 21, 9, 10);
            final first = pairing.watch(callOf(pixel.app)).listen((_) {});
            final second = pairing.watch(callOf(pixel.app)).listen((_) {});
            addTearDown(second.cancel);
            now = DateTime.utc(2026, 12, 21, 9, 20);
            await first.cancel();

            final phones = await listed(pairing, whole: (_) => true);

            expect(phones.first.here, isTrue);
          },
        );

        test(
          'when the Pixel 9 opens its pairing\'s watch at 9:10 and closes it at 9:20, '
          'then it\'s listed as last here at 9:20.',
          () async {
            now = DateTime.utc(2026, 12, 21, 9, 10);
            final watch = pairing.watch(callOf(pixel.app)).listen((_) {});
            now = DateTime.utc(2026, 12, 21, 9, 20);
            await watch.cancel();

            final phones = await listed(
              pairing,
              whole: (phones) =>
                  phones.first.lastHereAt != DateTime.utc(2026, 12, 21, 9) &&
                  phones.first.lastHereAt != DateTime.utc(2026, 12, 21, 9, 10),
            );

            expect(
              (phones.first.here, phones.first.lastHereAt),
              (false, DateTime.utc(2026, 12, 21, 9, 20)),
            );
          },
        );

        test(
          'when the server stops at 9:30 with the Pixel 9\'s watch open since 9:10, and starts again, '
          'then it\'s listed as last here at 9:30.',
          () async {
            now = DateTime.utc(2026, 12, 21, 9, 10);
            final watch = pairing.watch(callOf(pixel.app)).listen((_) {});
            addTearDown(watch.cancel);
            now = DateTime.utc(2026, 12, 21, 9, 30);
            await pairing.close();

            final phones = await listed(pairingHere(), whole: (_) => true);

            expect(
              (phones.first.here, phones.first.lastHereAt),
              (false, DateTime.utc(2026, 12, 21, 9, 30)),
            );
          },
        );
      },
    );

    group(
      'Given a phone paired before phones told their model or the server kept when they were here,',
      () {
        late Pairing pairing;
        late int app;

        setUp(() async {
          app = (await PairedDevice.db.insertRow(
            sessionBuilder.build(),
            PairedDevice(
              tokenHash: 'the-hash-of-its-token',
              way: PairingWay.code,
              platform: DevicePlatform.android,
              pairedAt: DateTime.utc(2026, 12, 1),
            ),
          )).id!;
          pairing = pairingHere();
        });

        test(
          'when your desktop lists your phones, '
          'then it\'s listed with neither.',
          () async {
            final phones = await listed(pairing, whole: (_) => true);

            expect(
              [
                for (final phone in phones)
                  (phone.model, phone.here, phone.lastHereAt),
              ],
              [(null, false, null)],
            );
          },
        );

        test(
          'when your desktop lists your phones, and it then opens its pairing\'s watch, naming its model "Pixel 7a", '
          'then the list hears it\'s a Pixel 7a, here now.',
          () async {
            final told = <PairedPhonesEvent>[];
            final listing = pairing.phones().listen(told.add);
            addTearDown(listing.cancel);
            await until(() => told.isNotEmpty, what: 'the first list');
            final watch = pairing
                .watch(callOf(app), model: 'Pixel 7a')
                .listen((_) {});
            addTearDown(watch.cancel);
            await until(
              () => told.last.phones!.single.model != null,
              what: 'its model to be listed',
            );

            final phone = told.last.phones!.single;

            expect((phone.model, phone.here), ('Pixel 7a', true));
          },
        );
      },
    );

    group(
      'Given your Pixel 9 alone paired, and your desktop listing your phones,',
      () {
        late Pairing pairing;
        late int app;
        late List<List<String?>> told;

        setUp(() async {
          pairing = pairingHere();
          app = (await paired(
            pairing,
            DevicePlatform.android,
            key: pixelKey,
            model: 'Pixel 9',
            pushTarget: 'pixel',
          )).app;
          told = [];
          final listing = pairing.phones().listen(
            (event) =>
                told.add([for (final phone in event.phones!) phone.model]),
          );
          addTearDown(listing.cancel);
          await until(() => told.isNotEmpty, what: 'the first list');
        });

        test(
          'when it\'s unpaired, '
          'then the list hears that none is paired.',
          () async {
            await pairing.unpair(app);
            await until(() => told.length > 1, what: 'the next list');

            expect(told, [
              ['Pixel 9'],
              <String?>[],
            ]);
          },
        );
      },
    );

    group(
      'Given your desktop app and a Pixel 9 paired, the Pixel 9\'s pairing.watch and another stream of its open, and your network let in for it,',
      () {
        late Pairing pairing;
        late int app;
        late HeldReads? held;

        /// What the Pixel 9 hears, and what is closed on it, in order.
        late List<String> heard;

        setUp(() async {
          held = null;
          heard = [];
          pairing = Pairing(
            withSession: <T>(action) async {
              await held?.pass();
              return database.run(() => action(sessionBuilder.build()));
            },
            now: () => now,
          );
          await pairing.claim(DevicePlatform.windows);
          app = (await paired(
            pairing,
            DevicePlatform.android,
            key: pixelKey,
            model: 'Pixel 9',
            pushTarget: 'pixel',
          )).app;
          pairing.network = ({required open}) async {
            heard.add(open ? 'your network is let in' : 'your network is shut');
            return true;
          };
          await pairing.reachNetwork();
          final watch = pairing
              .watch(callOf(app))
              .listen((state) => heard.add('it is ${state.stand.name}'));
          addTearDown(watch.cancel);
          final other = StreamController<void>();
          addTearDown(other.close);
          final stream = pairing
              .whilePaired(callOf(app), () => other.stream)
              .listen((_) {}, onDone: () => heard.add('its other stream ends'));
          addTearDown(stream.cancel);
          await until(() => heard.length == 2, what: 'the watch\'s first word');
        });

        /// Does [unpairing] with every read of the database after its first
        /// [through] held until all that waits for none of them is done.
        Future<void> holding(
          Future<void> Function() unpairing, {
          required int through,
        }) async {
          final reads = held = HeldReads(through: through);
          final done = unpairing();
          await untilDone(reads.asked, 'a read after the unpairing');
          await pumpEventQueue();
          reads.answer();
          await done;
          await until(
            () =>
                heard.where((each) => each.startsWith('your network')).length >
                1,
            what: 'your network to be let in or shut',
          );
        }

        test(
          'when you reset the pairing, the database slow to read once every app is unpaired, '
          'then the Pixel 9 hears it\'s unpaired before its streams are closed and your network is shut.',
          () async {
            await holding(
              () => pairing.reset(
                revoke: (closed) async {
                  if (closed == app) heard.add('its streams are closed');
                },
              ),
              through: 1,
            );

            expect(
              [heard.take(3).toList(), heard.skip(3).toSet()],
              [
                ['your network is let in', 'it is paired', 'it is open'],
                {
                  'its other stream ends',
                  'its streams are closed',
                  'your network is shut',
                },
              ],
            );
          },
        );

        test(
          'when your desktop unpairs it, the database slow to read once it\'s unpaired, '
          'then the Pixel 9 hears it\'s unpaired before its streams are closed and your network is shut.',
          () async {
            await holding(
              () => pairing.unpair(
                app,
                revoke: (_) async => heard.add('its streams are closed'),
              ),
              through: 1,
            );

            expect(
              [heard.take(3).toList(), heard.skip(3).toSet()],
              [
                ['your network is let in', 'it is paired', 'it is held'],
                {
                  'its other stream ends',
                  'its streams are closed',
                  'your network is shut',
                },
              ],
            );
          },
        );

        test(
          'when the Pixel 9 pairs again with a new code, the database slow to read once its pairing from before is ended, '
          'then its watch from before hears it\'s unpaired before its streams are closed.',
          () async {
            final code = (await codeShown(pairing)).code;
            heard.clear();

            await holding(
              () => pairing.claim(
                DevicePlatform.android,
                code: code,
                deviceEndpointId: pixelKey,
                model: 'Pixel 9',
                revoke: (_) async => heard.add('its streams are closed'),
              ),
              through: 2,
            );

            expect(
              [heard.first, heard.skip(1).toSet()],
              [
                'it is held',
                {
                  'its other stream ends',
                  'its streams are closed',
                  'your network is let in',
                },
              ],
            );
          },
        );
      },
    );
  });
}

/// The reads of a database that answers the first [through] of them at
/// once, and those after them once [answer]ed.
final class HeldReads {
  HeldReads({required this.through});

  final int through;
  var _passed = 0;
  final _asked = Completer<void>();
  final _answered = Completer<void>();

  /// Done once a read is held.
  Future<void> get asked => _asked.future;

  Future<void> pass() async {
    if (_passed++ < through) return;
    if (!_asked.isCompleted) _asked.complete();
    await untilDone(_answered.future, 'the reads held to be answered');
  }

  void answer() => _answered.complete();
}
