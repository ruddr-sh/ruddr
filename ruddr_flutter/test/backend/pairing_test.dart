import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/linux_keyring.dart'
    show KeyringClosed;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show asRefused;
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart' show pairBehind;

import '../support/fake_api.dart';
import '../support/keychains.dart';
import 'server_backend_test.dart' show backendOver, heard, snapshotOf;

/// How a server refuses a claim that names no key of the account it runs in
/// (S956).
final _notThisAccount = wire.AgentException(
  kind: wire.AgentErrorKind.unauthorized,
  message: 'only the account that Ruddr runs in can do this',
);

/// Where the server says an app stands, on its pairing's watch (S269).
wire.PairingState standing(wire.PairingStand stand) =>
    wire.PairingState(stand: stand);

/// The app's pairing (S269; platform.md, *Answering as you*): what you send
/// in your voice carries the token it was given, kept in its own keychain;
/// a desktop takes the open claim, a phone its pushed code.
void main() {
  late FakeApi api;
  late ServerBackend backend;

  setUp(() {
    api = FakeApi();
    backend = backendOver(api);
  });

  /// Starts [backend]'s pairing on Windows, its token kept in [keep].
  Future<void> startOnWindows(TokenKeep keep) async {
    await backend.startPairing(
      keep: keep,
      platform: TargetPlatform.windows,
      phone: false,
    );
    await pumpEventQueue();
  }

  /// Starts [backend]'s pairing on the phone, its push target [target], its
  /// token kept in [keep], told of a token kept behind it by [keptBehind].
  Future<void> startOnPhone(
    TokenKeep keep, {
    required String target,
    Stream<void>? keptBehind,
  }) async {
    await backend.startPairing(
      keep: keep,
      platform: TargetPlatform.android,
      phone: true,
      pushTarget: () async => target,
      keptBehind: keptBehind,
    );
    await pumpEventQueue();
  }

  /// Tells the newest watch that the app stands at [stand].
  Future<void> serverSays(wire.PairingStand stand) async {
    api.pairingWatches.last.states.add(standing(stand));
    await pumpEventQueue();
  }

  group('Given the desktop app running on macOS with no token kept,', () {
    setUp(() async {
      await backend.startPairing(
        keep: MemoryTokens(),
        platform: TargetPlatform.macOS,
        phone: false,
      );
      await pumpEventQueue();
    });

    test(
      'when the server offers the open claim and gives it "token-1", '
      'then it claims on macOS with no code and no EndpointId, as the device it registers.',
      () async {
        api.claimAnswers.add('token-1');
        await serverSays(wire.PairingStand.open);

        expect(
          [
            for (final call in api.calls)
              if (call.first == 'claimPairing') call,
          ],
          [
            ['claimPairing', wire.DevicePlatform.macOS, null, null],
          ],
        );
      },
    );
  });

  group('Given the desktop app running on Windows with no token kept,', () {
    late MemoryTokens keep;

    setUp(() async {
      keep = MemoryTokens();
      await startOnWindows(keep);
    });

    group('when the server offers the open claim and gives it "token-1",', () {
      late String? kept;
      late bool untold;

      setUp(() async {
        api.claimAnswers.add('token-1');
        await serverSays(wire.PairingStand.open);
        kept = await keep.read();
        untold = await backend.pairedUntold();
      });

      test('then it claims on Windows with no code and no EndpointId.', () {
        expect(
          [
            for (final call in api.calls)
              if (call.first == 'claimPairing') call,
          ],
          [
            ['claimPairing', wire.DevicePlatform.windows, null, null],
          ],
        );
      });

      test('then it keeps the token its server gave it.', () {
        expect(kept, 'token-1');
      });

      test('then its calls carry the token.', () {
        expect(api.pairedToken, 'token-1');
      });

      test('then its watch opens again, with the token.', () {
        expect(api.pairingWatches.map((watch) => watch.token), [
          null,
          'token-1',
        ]);
      });

      test('then it has nothing to tell you of it.', () {
        expect(untold, isFalse);
      });
    });
  });

  test(
    'Given the desktop app paired as it claimed the open claim, when its server says it is paired, then it stands paired.',
    () async {
      api.claimAnswers.add('token-1');
      await startOnWindows(MemoryTokens());
      await serverSays(wire.PairingStand.open);

      await serverSays(wire.PairingStand.paired);

      expect(backend.pairing.value, AppPairing.paired);
    },
  );

  group('Given the desktop app started with no token kept,', () {
    setUp(() async {
      await startOnWindows(MemoryTokens());
    });

    group('when its server says another holds the open claim,', () {
      setUp(() async {
        await serverSays(wire.PairingStand.held);
      });

      test('then it stands held.', () {
        expect(backend.pairing.value, AppPairing.held);
      });

      test('then it claims nothing.', () {
        expect([
          for (final call in api.calls) call.first,
        ], isNot(contains('claimPairing')));
      });
    });

    test(
      'when its server refuses its claim of the free open claim, then it watches again, carrying no token.',
      () async {
        api.claimAnswers.add(
          wire.AgentException(
            kind: wire.AgentErrorKind.unauthorized,
            message: 'another app holds this server\'s first pairing',
          ),
        );

        await serverSays(wire.PairingStand.open);

        expect((api.pairingWatches.length, api.pairedToken), (2, null));
      },
    );
  });

  group(
    'Given the desktop app with the token "old" kept, as before a reset,',
    () {
      late MemoryTokens keep;

      setUp(() {
        keep = MemoryTokens('old');
        api.claimAnswers.add('new');
      });

      test('when it starts, then its calls carry "old".', () async {
        await startOnWindows(keep);

        expect(api.pairedToken, 'old');
      });

      group(
        'when it starts, and its server says the open claim is free, as after a reset,',
        () {
          setUp(() async {
            await startOnWindows(keep);
            await serverSays(wire.PairingStand.open);
          });

          test('then it claims again, and keeps "new".', () async {
            expect(await keep.read(), 'new');
          });

          test('then its calls carry "new".', () {
            expect(api.pairedToken, 'new');
          });
        },
      );

      group(
        'when it starts, and its server says another holds the open claim,',
        () {
          setUp(() async {
            await startOnWindows(keep);
            await serverSays(wire.PairingStand.held);
          });

          test('then it forgets "old".', () async {
            expect((await keep.read(), api.pairedToken), (null, null));
          });

          test('then it stands held.', () {
            expect(backend.pairing.value, AppPairing.held);
          });
        },
      );
    },
  );

  group(
    'Given the desktop app that asked for the free open claim, its answer lost on the way (A537),',
    () {
      late MemoryTokens keep;

      setUp(() async {
        keep = MemoryTokens();
        api.claimAnswers.add(TimeoutException('no answer in 20 s'));
        await startOnWindows(keep);
        await serverSays(wire.PairingStand.open);
      });

      group(
        'when its server says the pairing is held, and answers the claim with "token-1",',
        () {
          late String? kept;

          setUp(() async {
            api.claimAnswers.add('token-1');
            await serverSays(wire.PairingStand.held);
            kept = await keep.read();
          });

          test('then it asked again with the secret it asked with first.', () {
            final [first, again] = api.claimedSecrets;

            expect([first, again], [isNotNull, first]);
          });

          test('then its calls carry "token-1", which it keeps.', () {
            expect((api.pairedToken, kept), ('token-1', 'token-1'));
          });
        },
      );

      group(
        'when its server says the pairing is held, and refuses the claim, another app having it,',
        () {
          setUp(() async {
            api.claimAnswers.add(
              wire.AgentException(
                kind: wire.AgentErrorKind.unauthorized,
                message: 'another app holds this server\'s first pairing',
              ),
            );
            await serverSays(wire.PairingStand.held);
            await serverSays(wire.PairingStand.held);
          });

          test('then it stands held.', () {
            expect(backend.pairing.value, AppPairing.held);
          });

          test('then it asks for it no more.', () {
            expect(api.claimedSecrets, hasLength(2));
          });
        },
      );
    },
  );

  group(
    'Given the desktop app started with a keychain that refuses whatever it is asked, as one that is locked (A537),',
    () {
      late SlowKeychain keep;

      setUp(() async {
        keep = SlowKeychain()..refuses = true;
        await startOnWindows(keep);
      });

      group(
        'when the server offers the open claim and gives it "token-1",',
        () {
          setUp(() async {
            api.claimAnswers.add('token-1');
            await serverSays(wire.PairingStand.open);
            await serverSays(wire.PairingStand.paired);
          });

          test('then its calls carry "token-1".', () {
            expect(api.pairedToken, 'token-1');
          });

          test('then it stands paired.', () {
            expect(backend.pairing.value, AppPairing.paired);
          });
        },
      );
    },
  );

  testWidgets(
    'Given the desktop app started with a keychain that never answers (A537), '
    'when the server offers the open claim and gives it "token-1", '
    'then its calls carry "token-1".',
    (tester) async {
      final keep = SlowKeychain()
        ..holdingReads = true
        ..holdingWrites = true;
      unawaited(
        backend.startPairing(
          keep: keep,
          platform: TargetPlatform.windows,
          phone: false,
        ),
      );
      await tester.pump(const Duration(minutes: 1));

      api.claimAnswers.add('token-1');
      api.pairingWatches.last.states.add(standing(wire.PairingStand.open));
      await tester.pump(const Duration(minutes: 1));

      expect(api.pairedToken, 'token-1');
    },
  );

  testWidgets(
    'Given the desktop app with the token "old" in a keychain that asks you something first, its pairing gone on without it (A537), '
    'when you answer it, '
    'then its calls carry "old", and its watch opens again with it.',
    (tester) async {
      final keep = SlowKeychain('old')..holdingReads = true;
      unawaited(
        backend.startPairing(
          keep: keep,
          platform: TargetPlatform.windows,
          phone: false,
        ),
      );
      await tester.pump(const Duration(minutes: 1));

      keep.heldReads.first.complete();
      // The watch before it ends on the real event loop.
      await tester.pump();
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      expect(
        [api.pairedToken, for (final watch in api.pairingWatches) watch.token],
        ['old', null, 'old'],
      );
    },
  );

  testWidgets(
    'Given the desktop app started with a keychain that keeps nothing and asks you something first, its pairing gone on without it and given "token-1" (A537), '
    'when you answer it, '
    'then it keeps "token-1", for the next start.',
    (tester) async {
      final keep = SlowKeychain()
        ..holdingReads = true
        ..holdingWrites = true;
      unawaited(
        backend.startPairing(
          keep: keep,
          platform: TargetPlatform.macOS,
          phone: false,
        ),
      );
      await tester.pump(const Duration(minutes: 1));
      api.claimAnswers.add('token-1');
      api.pairingWatches.last.states.add(standing(wire.PairingStand.open));
      await tester.pump();

      keep
        ..holdingReads = false
        ..heldReads.first.complete()
        ..heldWrites.first.complete();
      await tester.pump();
      final kept = await keep.read();

      expect(kept, 'token-1');
    },
  );

  testWidgets(
    'Given the desktop app started with the token "old" in a keyring that asks for its password (A542), '
    'when you take ten minutes to answer it, '
    'then it stands locked, and asks its server for no pairing.',
    (tester) async {
      final keep = SlowKeychain('old')..holdingReads = true;
      unawaited(
        backend.startPairing(
          keep: keep,
          platform: TargetPlatform.linux,
          phone: false,
        ),
      );
      keep.asks.value = true;

      await tester.pump(const Duration(minutes: 10));

      expect(
        [backend.pairing.value, api.pairingWatches, api.claimedSecrets],
        [AppPairing.locked, isEmpty, isEmpty],
      );
    },
  );

  testWidgets(
    'Given the desktop app standing locked, the token "old" in a keyring that asks for its password (A542), '
    'when you give it, '
    'then it stands locked no more, and its watch opens with "old".',
    (tester) async {
      final keep = SlowKeychain('old')..holdingReads = true;
      unawaited(
        backend.startPairing(
          keep: keep,
          platform: TargetPlatform.linux,
          phone: false,
        ),
      );
      keep.asks.value = true;
      await tester.pump(const Duration(minutes: 1));

      keep.asks.value = false;
      keep.heldReads.first.complete();
      await tester.pump();
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      expect(
        [
          backend.pairing.value,
          for (final watch in api.pairingWatches) watch.token,
        ],
        [AppPairing.unknown, 'old'],
      );
    },
  );

  testWidgets(
    'Given the desktop app standing locked, a keyring asking for its password (A542), '
    'when you cancel it, '
    'then it stands locked no more, and its watch opens with no token.',
    (tester) async {
      final keep = SlowKeychain('old')..holdingReads = true;
      unawaited(
        backend.startPairing(
          keep: keep,
          platform: TargetPlatform.linux,
          phone: false,
        ),
      );
      keep.asks.value = true;
      await tester.pump(const Duration(minutes: 1));

      keep.asks.value = false;
      keep.heldReads.first.completeError(const KeyringClosed('cancelled'));
      await tester.pump();
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      expect(
        [
          backend.pairing.value,
          for (final watch in api.pairingWatches) watch.token,
        ],
        [AppPairing.unknown, null],
      );
    },
  );

  group(
    'Given the desktop app with no token kept, on the computer of its server, which wrote the key "here-1" as it started (S956),',
    () {
      late String? written;

      setUp(() async {
        written = 'here-1';
        await backend.startPairing(
          keep: MemoryTokens(),
          platform: TargetPlatform.linux,
          phone: false,
          hereKeys: () async => [() async => written],
        );
        await pumpEventQueue();
      });

      test(
        'when the server offers the open claim and gives it "token-1", '
        'then it claimed with "here-1", and its calls carry "token-1".',
        () async {
          api.claimAnswers.add('token-1');

          await serverSays(wire.PairingStand.open);

          expect(
            (api.claimedKeys.single, api.pairedToken),
            ('here-1', 'token-1'),
          );
        },
      );

      test(
        'when the server starts again as the app claims, its key "here-2" by the time it refuses "here-1", '
        'then the app claims with "here-2", and its calls carry the token that gives.',
        () async {
          final refuses = Completer<String>();
          api.claimAnswers
            ..add(refuses.future)
            ..add('token-1');
          await serverSays(wire.PairingStand.open);

          written = 'here-2';
          refuses.completeError(asRefused(_notThisAccount));
          await pumpEventQueue();

          expect(
            (api.claimedKeys.join(', '), api.pairedToken),
            ('here-1, here-2', 'token-1'),
          );
        },
      );

      test(
        'when the server refuses the open claim, still free, as another account\'s, '
        'then the app stands held there, and asks no more by itself.',
        () async {
          api.claimAnswers.add(_notThisAccount);

          await serverSays(wire.PairingStand.open);
          await serverSays(wire.PairingStand.open);

          expect(
            (backend.pairing.value, api.claimedKeys.join(', ')),
            (AppPairing.heldHere, 'here-1'),
          );
        },
      );

      test(
        'when the server refuses the open claim, and you press Pair this app once its key can be read, '
        'then the app is paired by it.',
        () async {
          written = null;
          api.claimAnswers.add(_notThisAccount);
          await serverSays(wire.PairingStand.open);
          await serverSays(wire.PairingStand.open);

          written = 'here-1';
          api.claimAnswers.add('token-1');
          unawaited(backend.pairThisApp());
          await pumpEventQueue();

          expect(
            (api.claimedKeys.map((key) => '$key').join(', '), api.pairedToken),
            ('null, here-1', 'token-1'),
          );
        },
      );

      test(
        'when the server refuses the open claim, and starts again with the key "here-2", '
        'then the app claims with it by itself, and is paired.',
        () async {
          api.claimAnswers.add(_notThisAccount);
          await serverSays(wire.PairingStand.open);
          await serverSays(wire.PairingStand.open);

          written = 'here-2';
          api.claimAnswers.add('token-1');
          await api.pairingWatches.last.states.close();
          await pumpEventQueue();
          await serverSays(wire.PairingStand.open);

          expect(
            (api.claimedKeys.join(', '), api.pairedToken),
            ('here-1, here-2', 'token-1'),
          );
        },
      );

      test(
        'when another app takes the open claim first, and a reset frees it again, '
        'then the app claims it by itself.',
        () async {
          api.claimAnswers.add(_notThisAccount);
          await serverSays(wire.PairingStand.open);
          await serverSays(wire.PairingStand.held);

          api.claimAnswers.add('token-1');
          await serverSays(wire.PairingStand.open);

          expect(api.pairedToken, 'token-1');
        },
      );
    },
  );

  test(
    'Given the desktop app on a PC whose server may be in Ubuntu, its key "here-1", or in Debian, '
    'when the server gives it "token-1" for "here-1", '
    'then Debian was never asked for a key.',
    () async {
      final read = <String>[];
      await backend.startPairing(
        keep: MemoryTokens(),
        platform: TargetPlatform.windows,
        phone: false,
        hereKeys: () async => [
          for (final (distro, key) in [
            ('Ubuntu', 'here-1'),
            ('Debian', 'here-2'),
          ])
            () async {
              read.add(distro);
              return key;
            },
        ],
      );
      await pumpEventQueue();
      api.claimAnswers.add('token-1');

      await serverSays(wire.PairingStand.open);

      expect((read.join(', '), api.pairedToken), ('Ubuntu', 'token-1'));
    },
  );

  group(
    'Given the desktop app with no token kept, on the computer of its server, whose pairing another app holds (A537),',
    () {
      setUp(() async {
        await startOnWindows(MemoryTokens());
        api.pairingWatches.last.states.add(
          wire.PairingState(stand: wire.PairingStand.held, pairsHere: true),
        );
        await pumpEventQueue();
      });

      test(
        'when nothing is pressed, then it stands held there, and claims nothing.',
        () {
          expect(
            [backend.pairing.value, api.claimedSecrets],
            [AppPairing.heldHere, isEmpty],
          );
        },
      );

      group('when it is paired in its place, the server giving "token-1",', () {
        late Future<void> pressed;
        var ended = false;

        setUp(() async {
          ended = false;
          api.claimAnswers.add('token-1');
          pressed = backend.pairThisApp();
          unawaited(pressed.then((_) => ended = true));
          await pumpEventQueue();
        });

        test('then it asked to be, on Windows.', () {
          expect(
            [
              for (final call in api.calls)
                if ('${call.first}'.startsWith('claimPairing')) call,
            ],
            [
              ['claimPairingInstead', wire.DevicePlatform.windows],
            ],
          );
        });

        test('then its calls carry "token-1".', () {
          expect(api.pairedToken, 'token-1');
        });

        test('then its watch opens again, with "token-1".', () {
          expect(api.pairingWatches.map((watch) => watch.token), [
            null,
            'token-1',
          ]);
        });

        test('then its press goes on until the watch says it is paired.', () {
          expect(ended, isFalse);
        });
      });

      test(
        'when it is paired in its place, and its watch says so, then its press has ended with it paired.',
        () async {
          api.claimAnswers.add('token-1');
          final pressed = backend.pairThisApp();
          await pumpEventQueue();
          await serverSays(wire.PairingStand.paired);
          await pressed.timeout(const Duration(minutes: 1));

          expect(backend.pairing.value, AppPairing.paired);
        },
      );

      test(
        'when it is paired in its place, and the server refuses its watch, then its press has ended.',
        () async {
          api.claimAnswers.add('token-1');
          final pressed = backend.pairThisApp();
          await pumpEventQueue();
          api.pairingWatches.last.states.addError(
            wire.AgentException(
              kind: wire.AgentErrorKind.invalid,
              message: 'no such watch',
            ),
          );

          await expectLater(
            pressed.timeout(const Duration(minutes: 1)),
            completes,
          );
        },
      );

      test(
        'when it is paired in its place, the answer lost on its way, and another app is found to hold the pairing still, then its press ends with it held.',
        () async {
          api.claimAnswers
            ..add(TimeoutException('no answer in 20 s'))
            ..add(
              wire.AgentException(
                kind: wire.AgentErrorKind.unauthorized,
                message: 'another app holds this server\'s first pairing',
              ),
            );
          final pressed = backend.pairThisApp();
          await pumpEventQueue();
          await serverSays(wire.PairingStand.held);
          await serverSays(wire.PairingStand.held);
          await pressed.timeout(const Duration(minutes: 1));

          expect(backend.pairing.value, AppPairing.held);
        },
      );

      test(
        'when it is to be paired in its place, and the server refuses it, then it is refused in the server\'s words.',
        () async {
          api.claimAnswers.add(
            wire.AgentException(
              kind: wire.AgentErrorKind.unauthorized,
              message: 'an app is paired on its server\'s own computer alone',
            ),
          );

          final failure = await backend.pairThisApp().then<Object?>(
            (_) => null,
            onError: (Object error) => error,
          );

          expect(
            failure,
            isA<Refused>().having(
              (refused) => refused.reason,
              'reason',
              "An app is paired on its server's own computer alone.",
            ),
          );
        },
      );

      group(
        'when it is paired in its place, the answer lost on its way, and its server says the pairing is held and answers a claim with "token-1",',
        () {
          setUp(() async {
            api.claimAnswers.add(TimeoutException('no answer in 20 s'));
            unawaited(backend.pairThisApp());
            await pumpEventQueue();
            api.claimAnswers.add('token-1');
            await serverSays(wire.PairingStand.held);
          });

          test('then its claim carried the secret it was paired with.', () {
            final [first, again] = api.claimedSecrets;

            expect([first, again], [isNotNull, first]);
          });

          test('then its calls carry "token-1".', () {
            expect(api.pairedToken, 'token-1');
          });
        },
      );
    },
  );

  test(
    'Given the phone, its push target "fcm-1", when it starts, then its watch names its push target.',
    () async {
      await startOnPhone(MemoryTokens(), target: 'fcm-1');

      expect([for (final watch in api.pairingWatches) watch.target], ['fcm-1']);
    },
  );

  group('Given the phone started, its push target "fcm-1", with no token kept,', () {
    late MemoryTokens keep;

    setUp(() async {
      keep = MemoryTokens();
      await startOnPhone(keep, target: 'fcm-1');
    });

    group('when its server says the open claim is free,', () {
      setUp(() async {
        await serverSays(wire.PairingStand.open);
      });

      test('then it waits for its code.', () {
        expect(backend.pairing.value, AppPairing.waiting);
      });

      test('then it never takes the open claim.', () {
        expect([
          for (final call in api.calls) call.first,
        ], isNot(contains('claimPairing')));
      });
    });

    group('when it pairs with the code "C1" its server pushed it,', () {
      late String? kept;
      late bool untold;
      late String? ownId;

      setUp(() async {
        api.claimAnswers.add('token-1');
        await backend.pairWith('C1');
        await pumpEventQueue();
        kept = await keep.read();
        untold = await backend.pairedUntold();
        ownId = keep.key?.endpointId;
      });

      test(
        'then it claims on Android with "C1" and its key\'s EndpointId.',
        () {
          expect(ownId, isNotNull);
          expect(api.calls.last, [
            'claimPairing',
            wire.DevicePlatform.android,
            'C1',
            ownId,
          ]);
        },
      );

      test('then it keeps the token, and its calls carry it.', () {
        expect((kept, api.pairedToken), ('token-1', 'token-1'));
      });

      test('then it has its pairing to tell you of.', () {
        expect(untold, isTrue);
      });
    });

    group(
      'when it pairs with the code "C1", its answer lost on the way, and its server answers it again with "token-1" (A537),',
      () {
        setUp(() async {
          api.claimAnswers
            ..add(TimeoutException('no answer in 20 s'))
            ..add('token-1');
          await backend.pairWith('C1');
          await pumpEventQueue();
        });

        test('then both claims carried one secret.', () {
          final [first, again] = api.claimedSecrets;

          expect([first, again], [isNotNull, first]);
        });

        test('then its calls carry "token-1".', () {
          expect(api.pairedToken, 'token-1');
        });
      },
    );

    test(
      'when its server refuses the code "C1", then it is refused in the server\'s words.',
      () async {
        api.claimAnswers.add(
          wire.AgentException(
            kind: wire.AgentErrorKind.unauthorized,
            message: 'that code pairs nothing',
          ),
        );

        final failure = await backend
            .pairWith('C1')
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          failure,
          isA<Refused>().having(
            (r) => r.reason,
            'reason',
            'That code pairs nothing.',
          ),
        );
      },
    );

    test(
      'when its pushed code pairs it behind the app, keeping "token-1", and its server says its target is held, then it takes up "token-1" and watches again.',
      () async {
        await keep.write('token-1');

        await serverSays(wire.PairingStand.held);

        expect(
          (await keep.read(), api.pairedToken, api.pairingWatches.length),
          ('token-1', 'token-1', 2),
        );
      },
    );
  });

  group(
    'Given the phone started, its push target "fcm-1", its keychain empty, and its server saying its target is held,',
    () {
      late MemoryTokens keep;
      late StreamController<void> keptBehind;

      setUp(() async {
        keep = MemoryTokens();
        keptBehind = StreamController<void>();
        addTearDown(keptBehind.close);
        await startOnPhone(
          keep,
          target: 'fcm-1',
          keptBehind: keptBehind.stream,
        );
        await serverSays(wire.PairingStand.held);
      });

      group(
        'when its push handler, pairing it behind the app, keeps "token-1" and says so,',
        () {
          setUp(() async {
            await keep.write('token-1');
            keptBehind.add(null);
            await pumpEventQueue();
          });

          test('then its calls carry "token-1".', () {
            expect(api.pairedToken, 'token-1');
          });

          test('then its watch opens again, with "token-1".', () {
            expect(api.pairingWatches.map((watch) => watch.token), [
              null,
              'token-1',
            ]);
          });
        },
      );
    },
  );

  group(
    'Given the app in front hearing of a token kept behind it and the phone keeping no token or key,',
    () {
      late Future<void> told;
      late MemoryTokens keep;

      setUp(() {
        told = KeptBehind.heard().first;
        keep = MemoryTokens();
      });

      group(
        'when the push handler pairs the phone behind it with the code "C1", its server giving "token-1",',
        () {
          late String? kept;
          late String? ownId;

          setUp(() async {
            api.claimAnswers.add('token-1');
            await pairBehind('C1', api: api, keep: keep);
            await told.timeout(const Duration(seconds: 5));
            kept = await keep.read();
            ownId = keep.key?.endpointId;
          });

          test(
            'then it claims on Android with "C1" and its key\'s EndpointId.',
            () {
              expect(ownId, isNotNull);
              expect(api.calls, [
                ['claimPairing', wire.DevicePlatform.android, 'C1', ownId],
              ]);
            },
          );

          test('then the phone\'s keychain holds "token-1".', () {
            expect(kept, 'token-1');
          });
        },
      );
    },
  );

  group(
    'Given the phone started, its push target "fcm-1", its keychain slow to write, and its server saying its code is on its way,',
    () {
      late SlowKeychain keep;

      setUp(() async {
        keep = SlowKeychain()..holdingWrites = true;
        await startOnPhone(keep, target: 'fcm-1');
        await serverSays(wire.PairingStand.waiting);
      });

      group(
        'when it pairs with the code "C1", its server giving "token-1", and the watch it had says its target is held while the keychain keeps the token,',
        () {
          late AppPairing whileKeeping;

          setUp(() async {
            final watched = api.pairingWatches.last.states;
            api.claimAnswers.add('token-1');
            final claim = backend.pairWith('C1');
            await pumpEventQueue();
            watched.add(standing(wire.PairingStand.held));
            await pumpEventQueue();
            whileKeeping = backend.pairing.value;
            keep.heldWrites.single.complete();
            await claim;
            await serverSays(wire.PairingStand.paired);
          });

          test(
            'then it waits for its pairing while the keychain keeps it.',
            () {
              expect(whileKeeping, AppPairing.waiting);
            },
          );

          test('then, its server saying so, it stands paired.', () {
            expect(backend.pairing.value, AppPairing.paired);
          });
        },
      );

      test(
        'when it pairs with the code "C1", and its watch says its target is held before its server answers the claim, then it waits for its pairing.',
        () async {
          final answer = Completer<String>();
          api.claimAnswers.add(answer.future);
          final claim = backend.pairWith('C1');
          await pumpEventQueue();

          await serverSays(wire.PairingStand.held);
          final whileClaiming = backend.pairing.value;
          answer.complete('token-1');
          await pumpEventQueue();
          keep.heldWrites.single.complete();
          await claim;

          expect(whileClaiming, AppPairing.waiting);
        },
      );
    },
  );

  group('Given the phone started while FCM has no push target for it,', () {
    String? fcm;
    late StreamController<String> newTargets;

    setUp(() async {
      fcm = null;
      newTargets = StreamController<String>();
      addTearDown(newTargets.close);
      await backend.startPairing(
        keep: MemoryTokens(),
        platform: TargetPlatform.android,
        phone: true,
        pushTarget: () async => fcm,
        pushTargets: newTargets.stream,
      );
      await pumpEventQueue();
    });

    test(
      'when its server says another holds the open claim, then it waits for its code.',
      () async {
        await serverSays(wire.PairingStand.held);

        expect(backend.pairing.value, AppPairing.waiting);
      },
    );

    test(
      'when FCM has "fcm-1" for it and the connection drops and comes back, then its watch names "fcm-1".',
      () async {
        fcm = 'fcm-1';

        await api.drop();

        expect(
          [for (final watch in api.pairingWatches) watch.target],
          [null, 'fcm-1'],
        );
      },
    );

    test(
      'when FCM gives it "fcm-1" as a new target, then its watch opens again naming "fcm-1".',
      () async {
        fcm = 'fcm-1';

        newTargets.add('fcm-1');
        await pumpEventQueue();

        expect(
          [for (final watch in api.pairingWatches) watch.target],
          [null, 'fcm-1'],
        );
      },
    );
  });

  group(
    'Given the phone started, its push target "fcm-1", its keychain empty and slow to read,',
    () {
      late SlowKeychain keep;
      late StreamController<void> keptBehind;

      setUp(() async {
        keep = SlowKeychain();
        keptBehind = StreamController<void>();
        addTearDown(keptBehind.close);
        await startOnPhone(
          keep,
          target: 'fcm-1',
          keptBehind: keptBehind.stream,
        );
      });

      group(
        'when its server says its target is held, and its push handler keeps "token-1" and says so while that answer reads the keychain,',
        () {
          late String? kept;

          setUp(() async {
            keep.holdingReads = true;
            await serverSays(wire.PairingStand.held);
            keep.holdingReads = false;
            await keep.write('token-1');
            keptBehind.add(null);
            await pumpEventQueue();
            keep.heldReads.single.complete();
            await pumpEventQueue();
            kept = await keep.read();
          });

          test('then its keychain still holds "token-1".', () {
            expect(kept, 'token-1');
          });

          test('then its calls carry "token-1".', () {
            expect(api.pairedToken, 'token-1');
          });
        },
      );
    },
  );

  group('Given the desktop app starting with no token,', () {
    setUp(() async {
      await startOnWindows(MemoryTokens());
    });

    test(
      'when it connects to a server from before pairing, and the server is back after a drop, as from its update\'s restart, then it watches its pairing again.',
      () async {
        heard(backend.watchChats());
        await api.list(snapshotOf([]));
        api.pairingWatches.last.states.add(null);
        await pumpEventQueue();

        await api.drop();
        await api.list(snapshotOf([]));

        expect(api.pairingWatches, hasLength(2));
      },
    );

    group('when it connects to a server from before pairing,', () {
      setUp(() async {
        api.pairingWatches.last.states.add(null);
        await pumpEventQueue();
      });

      test('then the app stands as ever, unknown.', () {
        expect(backend.pairing.value, AppPairing.unknown);
      });

      test('then it claims nothing.', () {
        expect([
          for (final call in api.calls) call.first,
        ], isNot(contains('claimPairing')));
      });
    });
  });

  group(
    'Given the desktop app running on Windows with "token-1" kept, its pairing started, and its chat list open (S446),',
    () {
      late List<Object> refusals;

      setUp(() async {
        await startOnWindows(MemoryTokens('token-1'));
        refusals = [];
        final listening = backend.watchChats().listen(
          (_) {},
          onError: refusals.add,
        );
        addTearDown(listening.cancel);
        await pumpEventQueue();
      });

      test('when the server has yet to say where it stands, '
          'then the app holds its calls and streams.', () {
        expect(api.paired, isFalse);
      });

      test('when the server says it stands paired, '
          'then the app lets its calls and streams go.', () async {
        await serverSays(wire.PairingStand.paired);

        expect(api.paired, isTrue);
      });

      test('when the server is from before pairing, '
          'then the app lets its calls and streams go, as ever.', () async {
        api.pairingWatches.last.states.add(null);
        await pumpEventQueue();

        expect(api.paired, isTrue);
      });

      test('when the server says it stands paired, then held after a reset, '
          'then the app holds its calls and streams again.', () async {
        await serverSays(wire.PairingStand.paired);
        await serverSays(wire.PairingStand.held);

        expect(api.paired, isFalse);
      });

      test(
        'when the server refuses the chat list for its token, '
        'then the list opens again once the server says it stands paired, telling no refusal.',
        () async {
          api.refuseList();
          await pumpEventQueue();
          final before = api.lists.length;
          await serverSays(wire.PairingStand.paired);

          expect(
            {
              'opened before': before,
              'opened': api.lists.length,
              'refusals': refusals,
            },
            {'opened before': 1, 'opened': 2, 'refusals': <Object>[]},
          );
        },
      );
    },
  );
}
