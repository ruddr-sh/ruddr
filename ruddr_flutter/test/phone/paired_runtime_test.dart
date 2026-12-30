import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart'
    show PhoneMove, PhoneWays;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/change.dart' show RanBuild;
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/phone_model.dart';
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/kept_at_start.dart';
import 'package:ruddr_flutter/src/shell/kept_sends.dart';
import 'package:ruddr_flutter/src/shell/page_edits_kept.dart';
import 'package:ruddr_flutter/src/shell/send_to.dart';
import 'package:ruddr_flutter/src/shell/search_engine.dart';

import '../shell/changes_at_start_test.dart' show bakedAsset, l80, l81;
import '../support/fake_api.dart';
import '../support/anywhere_ways.dart' show testServerId;
import '../support/calls.dart';
import '../support/iroh.dart' show until;
import '../support/keychains.dart';
import '../support/local_servers.dart';
import '../support/paired_runtime.dart';
import '../support/pc_tls.dart';

// The phone's paired runtime (A382's map, §4; A387): a launch that holds
// no token reaches nothing outside the phone, whether or not it keeps a
// PC; a paired one starts its push, its look at its PC and its watch; and
// a runtime ended, by its PC's reset or by a pairing left with nothing
// paired, turns FCM's auto-init off again, so that the next launch
// reaches nothing either, keeps none of what its work under way brings
// back late, and deletes the phone's push token and its installation at
// Firebase, so that Google forgets the phone (L497).

/// The phone's roots as the app launches them on [platform], its keychain
/// [keep], its build naming no server, reaching [outside], each root
/// starting from what [kept] reads, one unpaired calling [unpaired]; the
/// runtime its root holds then ends with the test.
Future<PhoneRuntimes> launch(
  TargetPlatform platform,
  TokenKeep keep,
  Outside outside, {
  KeptAtStart? kept,
  void Function()? unpaired,
}) async {
  final runtimes = await PhoneRuntimes.launch(
    keep: keep,
    built: null,
    platform: platform,
    starts: outside.starts,
    kept: (kept ?? KeptAtStart()).read,
    unpaired: unpaired,
  );
  addTearDown(() async => runtimes.root.runtime?.end());
  // What it started goes on behind its window (A614), through FCM's channel
  // and the watch, and its look at the PC's ways in, until none answered and
  // Anywhere is dialled.
  if (runtimes.root.runtime case final runtime?) {
    await until(
      () =>
          runtime.ways.server.foundAtStart.value != null ||
          outside.anywhere.reached.isNotEmpty,
      what: 'the look at its ways in',
    );
  }
  await pumpEventQueue();
  return runtimes;
}

/// Opens [screen] from [runtimes]' unpaired root, as Pair with your PC's
/// Scan or Type it does, and gives the providers of the pairing's root
/// that takes its place.
Future<ProviderContainer> openPairing(
  PhoneRuntimes runtimes,
  PairScreen screen,
) async {
  final unpaired = ProviderContainer(overrides: runtimes.root.overrides);
  addTearDown(unpaired.dispose);
  unpaired.read(pairingOpensProvider)!(screen);
  // An unpaired root has no runtime, and one a reset left has its ended
  // one.
  await until(
    () => runtimes.root.runtime?.ended == false,
    what: 'the pairing\'s root',
  );
  final pairing = ProviderContainer(overrides: runtimes.root.overrides);
  addTearDown(pairing.dispose);
  return pairing;
}

/// Goes Back from Scan or Type it in the pairing [pairing] holds the
/// providers of, as their Back does.
void goBack(ProviderContainer pairing) =>
    pairing.read(pairScreenProvider.notifier).leave();

/// Tells [pairing]'s root that the phone rests on Pair with your PC, as the
/// phone's shell does once Scan or Type it has gone, and lets what it does
/// then be done.
Future<void> restOnPairing(ProviderContainer pairing) async {
  pairing.read(pairingRestsProvider)!();
  await pumpEventQueue();
}

/// Leaves the pairing [pairing] holds the providers of with nothing
/// paired: Back, then the phone resting on Pair with your PC again, its
/// runtime ended and an unpaired root in its place.
Future<void> leavePairing(
  PhoneRuntimes runtimes,
  ProviderContainer pairing,
) async {
  goBack(pairing);
  await restOnPairing(pairing);
  await until(() => runtimes.root.runtime == null, what: 'the unpaired root');
}

/// Waits for [runtime] to end whole once what it heard ended it, as its
/// PC's reset: its push's end done, Google's forgetting with it.
Future<void> untilEnded(PairedRuntime runtime) async {
  await until(() => runtime.ended, what: 'the runtime to end');
  await runtime.end();
}

/// Tells the phone's pairing's watch, the last one [outside]'s API holds,
/// that its pairing stands as [stand], as its PC says once it reset it
/// (open), or once another device took it (held); and waits for the
/// paired runtime [runtimes] showed to end whole.
Future<void> pairingNowStands(
  PhoneRuntimes runtimes,
  Outside outside,
  wire.PairingStand stand,
) async {
  final runtime = runtimes.root.runtime!;
  outside.api.pairingWatches.last.states.add(wire.PairingState(stand: stand));
  await untilEnded(runtime);
}

/// Search's decision's gone, as FCM brings it (S112).
final searchDecisionGone = {...CallsPage.searchDecision.item.data, 'gone': '1'};

/// flutter_local_notifications' channel to its native side.
const notificationsChannel = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

/// What the app asked of FCM's auto-init, in order: on, then off.
List<String> autoInits(Outside outside) => [
  for (final call in outside.firebase.calls)
    if (call.startsWith('Messaging#setAutoInitEnabled')) call,
];

/// What the app asked of Firebase as Google forgets the phone, in order:
/// FCM's auto-init off, then its push token's and its installation's
/// deletes.
List<String> forgetting(Outside outside) => [
  for (final call in outside.firebase.calls)
    if (call == 'Messaging#setAutoInitEnabled false' ||
        call == 'Messaging#deleteToken' ||
        call == 'Installations#delete')
      call,
];

/// The push token's and the installation's deletes the app asked of
/// Firebase, in order.
List<String> deletes(Outside outside) => [
  for (final call in outside.firebase.calls)
    if (call == 'Messaging#deleteToken' || call == 'Installations#delete') call,
];

void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    FlutterSecureStorage.setMockInitialValues({});
    reachLoopback();
  });

  group('Given an Android phone that holds no token and keeps no PC,', () {
    late Outside outside;

    setUp(() async {
      standPhone(TargetPlatform.android, messenger);
      outside = await Outside.stand(messenger);
    });

    test(
      'when the app launches, '
      'then nothing reaches outside the phone: no call to FCM, no look, no dial and no watch.',
      () async {
        await launch(TargetPlatform.android, MemoryTokens(), outside);

        expect(outside.reached, Outside.nothing);
      },
    );
  });

  group(
    'Given an Android phone that holds no token and keeps Studio-PC, as after its PC reset its pairing,',
    () {
      late Outside outside;
      late PhoneRuntimes runtimes;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens(null, outside.studio),
          outside,
        );
      });

      test(
        'when the app launches, '
        'then nothing reaches outside the phone: no call to FCM, no look at Studio-PC, no dial and no watch.',
        () {
          expect(outside.reached, Outside.nothing);
        },
      );

      test('when the app launches, '
          'then Pair with your PC names Studio-PC.', () {
        expect(runtimes.root.backend.pairedPc.value?.name, 'Studio-PC');
      });
    },
  );

  group('Given an iPhone that holds no token and keeps no PC,', () {
    late Outside outside;

    setUp(() async {
      standPhone(TargetPlatform.iOS, messenger);
      outside = await Outside.stand(messenger);
    });

    test(
      'when the app launches, '
      'then nothing reaches outside the phone: no call to FCM, no look, no dial and no watch.',
      () async {
        await launch(TargetPlatform.iOS, MemoryTokens(), outside);

        expect(outside.reached, Outside.nothing);
      },
    );
  });

  group(
    'Given an iPhone that holds no token and keeps Studio-PC, as after its PC reset its pairing,',
    () {
      late Outside outside;

      setUp(() async {
        standPhone(TargetPlatform.iOS, messenger);
        outside = await Outside.stand(messenger);
      });

      test(
        'when the app launches, '
        'then nothing reaches outside the phone: no call to FCM, no look at Studio-PC, no dial and no watch.',
        () async {
          await launch(
            TargetPlatform.iOS,
            MemoryTokens(null, outside.studio),
            outside,
          );

          expect(outside.reached, Outside.nothing);
        },
      );
    },
  );

  group(
    'Given an Android phone paired with Studio-PC, whose ways in don\'t answer, FCM\'s auto-init off,',
    () {
      late Outside outside;
      late PhoneRuntimes runtimes;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens('token-1', outside.studio),
          outside,
        );
      });

      group(
        "when FCM brings Search's decision's gone while the app is in front,",
        () {
          late CallItem heard;

          setUp(() async {
            final app = ProviderContainer(overrides: runtimes.root.overrides);
            addTearDown(app.dispose);
            final gone = app.read(pushProvider)!.gone.first;
            await outside.firebase.bringInFront(searchDecisionGone);
            heard = await gone.timeout(const Duration(seconds: 10));
          });

          test(
            "then the app's push gives it, Search's decision, whose notification goes.",
            () {
              expect(heard, CallsPage.searchDecision.item);
            },
          );
        },
      );

      test(
        'when the app launches, '
        'then FCM\'s auto-init is turned on, and its target isn\'t asked for: its watch names none (L497).',
        () {
          expect(
            [
              for (final call in outside.firebase.calls)
                if (call.startsWith('Messaging#setAutoInitEnabled') ||
                    call == 'Messaging#getToken')
                  call,
            ],
            ['Messaging#setAutoInitEnabled true'],
          );
        },
      );

      test('when the app launches, '
          'then it looks for Studio-PC at its ways in.', () {
        expect(outside.looks, greaterThan(0));
      });

      test(
        'when the app launches, '
        'then neither its push token nor its installation at Firebase is deleted (L497).',
        () {
          expect(deletes(outside), isEmpty);
        },
      );

      test(
        'when the app launches, '
        'then its pairing\'s watch opens, carrying its token and naming no push target (L497).',
        () {
          expect(
            [
              for (final watch in outside.api.pairingWatches)
                (watch.target, watch.token),
            ],
            [(null, 'token-1')],
          );
        },
      );
    },
  );

  group(
    'Given an iPhone paired with Studio-PC, whose ways in don\'t answer, FCM\'s auto-init off,',
    () {
      late Outside outside;
      late PhoneRuntimes runtimes;

      setUp(() async {
        standPhone(TargetPlatform.iOS, messenger);
        outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.iOS,
          MemoryTokens('token-1', outside.studio),
          outside,
        );
      });

      group(
        "when FCM brings Search's decision's gone while the app is in front,",
        () {
          late CallItem heard;

          setUp(() async {
            final app = ProviderContainer(overrides: runtimes.root.overrides);
            addTearDown(app.dispose);
            final gone = app.read(pushProvider)!.gone.first;
            await outside.firebase.bringInFront(searchDecisionGone);
            heard = await gone.timeout(const Duration(seconds: 10));
          });

          test(
            "then the app's push gives it, Search's decision, whose notification goes.",
            () {
              expect(heard, CallsPage.searchDecision.item);
            },
          );
        },
      );

      test(
        'when the app launches, '
        'then FCM\'s auto-init is turned on, and its target isn\'t asked for: its watch names none (L497).',
        () {
          expect(
            [
              for (final call in outside.firebase.calls)
                if (call.startsWith('Messaging#setAutoInitEnabled') ||
                    call == 'Messaging#getToken')
                  call,
            ],
            ['Messaging#setAutoInitEnabled true'],
          );
        },
      );

      test('when the app launches, '
          'then it looks for Studio-PC at its ways in.', () {
        expect(outside.looks, greaterThan(0));
      });

      test(
        'when the app launches, '
        'then neither its push token nor its installation at Firebase is deleted (L497).',
        () {
          expect(deletes(outside), isEmpty);
        },
      );

      test(
        'when the app launches, '
        'then its pairing\'s watch opens, carrying its token and naming no push target (L497).',
        () {
          expect(
            [
              for (final watch in outside.api.pairingWatches)
                (watch.target, watch.token),
            ],
            [(null, 'token-1')],
          );
        },
      );
    },
  );

  test(
    'Given an Android phone paired with Studio-PC, its runner answering that it is a Pixel 9, '
    'when the app launches, '
    "then its pairing's watch tells Studio-PC it is a Pixel 9 (S574).",
    () async {
      standPhone(TargetPlatform.android, messenger);
      messenger.setMockMethodCallHandler(
        phoneModelChannel,
        (call) async => call.method == 'model' ? 'Pixel 9' : null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(phoneModelChannel, null),
      );
      final outside = await Outside.stand(messenger);

      await launch(
        TargetPlatform.android,
        MemoryTokens('token-1', outside.studio),
        outside,
      );

      expect(
        [for (final watch in outside.api.pairingWatches) watch.model],
        ['Pixel 9'],
      );
    },
  );

  test(
    'Given an iPhone paired with Studio-PC, '
    'when the app launches, '
    "then its pairing's watch tells Studio-PC it is an iPhone (S574).",
    () async {
      standPhone(TargetPlatform.iOS, messenger);
      final outside = await Outside.stand(messenger);

      await launch(
        TargetPlatform.iOS,
        MemoryTokens('token-1', outside.studio),
        outside,
      );

      expect(
        [for (final watch in outside.api.pairingWatches) watch.model],
        ['iPhone'],
      );
    },
  );

  group(
    'Given an Android phone paired with Studio-PC, which keeps "B it is." of yours to its chat 4 while Studio-PC is out of reach, launched,',
    () {
      late Outside outside;
      late KeptSendsFile sends;
      late PhoneRuntimes runtimes;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('kept-sends.');
        addTearDown(() => folder.delete(recursive: true));
        sends = KeptSendsFile(File('${folder.path}/sends.json'));
        await sends.write(
          KeptSends('pairing-1', [
            KeptSend(
              sendId: 'w1-4',
              at: DateTime(2026, 11, 6, 14, 30),
              words: 'B it is.',
              to: const ToChat(ChatId(4), shown: 'B it is.'),
            ),
          ]),
        );
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens('token-1', outside.studio),
          outside,
          kept: KeptAtStart(sends: sends),
          unpaired: sends.forget,
        );
      });

      test(
        'when its root is read, '
        'then it starts with "B it is." to send, the phone keeping it still (A515).',
        () async {
          final root = ProviderContainer(overrides: runtimes.root.overrides);
          addTearDown(root.dispose);

          final started = root.read(keptSendsAtStartProvider)!;

          expect(
            (
              started.sends.map((send) => send.words).join(' / '),
              sends.file.existsSync(),
            ),
            ('B it is.', true),
          );
        },
      );

      test(
        'when Studio-PC resets its pairing, and the phone rests on Pair with your PC, '
        'then the phone keeps nothing of it (A515).',
        () async {
          final paired = ProviderContainer(overrides: runtimes.root.overrides);
          addTearDown(paired.dispose);

          await pairingNowStands(runtimes, outside, wire.PairingStand.open);
          await restOnPairing(paired);
          await until(
            () => runtimes.root.runtime == null,
            what: 'the unpaired root',
          );
          await sends.written;

          expect(sends.file.existsSync(), isFalse);
        },
      );
    },
  );

  test(
    'Given an Android phone paired with Studio-PC, which keeps your change to a page as Android ended Ruddr, '
    'when Ruddr is launched again, '
    'then its root starts with that change.',
    () async {
      final folder = await Directory.systemTemp.createTemp('page-edits.');
      addTearDown(() => folder.delete(recursive: true));
      final file = File('${folder.path}/page_edits.json');
      await PageEditsFile(file).write({
        'page 7': (
          edits: MarkdownEdits.of(
            1,
            'High at ten.\n',
          ).replaced(1, 1, ['High at nine.']),
          text: 'High at ten.\n',
        ),
      });
      standPhone(TargetPlatform.android, messenger);
      final outside = await Outside.stand(messenger);

      final runtimes = await launch(
        TargetPlatform.android,
        MemoryTokens('token-1', outside.studio),
        outside,
        kept: KeptAtStart(pageEdits: PageEditsFile(file)),
      );
      final root = ProviderContainer(overrides: runtimes.root.overrides);
      addTearDown(root.dispose);
      final kept = root.read(pageEditsAtStartProvider)['page 7'];

      expect(kept?.edits.changes, const [
        MarkdownEdit(from: 1, to: 1, lines: ['High at nine.']),
      ]);
    },
  );

  group('Given an Android phone paired with Studio-PC, launched,', () {
    late Outside outside;
    late MemoryTokens keep;
    late PhoneRuntimes runtimes;

    setUp(() async {
      standPhone(TargetPlatform.android, messenger);
      outside = await Outside.stand(messenger);
      keep = MemoryTokens('token-1', outside.studio);
      runtimes = await launch(TargetPlatform.android, keep, outside);
    });

    group('when its PC resets its pairing,', () {
      setUp(() => pairingNowStands(runtimes, outside, wire.PairingStand.open));

      test(
        'then FCM\'s auto-init, turned on at the launch, is turned off again, which FCM keeps for the next launch.',
        () {
          expect(autoInits(outside), [
            'Messaging#setAutoInitEnabled true',
            'Messaging#setAutoInitEnabled false',
          ]);
        },
      );

      test(
        'then its push token, then its installation at Firebase, are deleted once FCM\'s auto-init is off (L497).',
        () {
          expect(forgetting(outside), [
            'Messaging#setAutoInitEnabled false',
            'Messaging#deleteToken',
            'Installations#delete',
          ]);
        },
      );

      test('then the phone owes Google no forgetting.', () {
        expect(keep.forgettingOwed, isFalse);
      });
    });

    group('when another device takes its PC\'s pairing,', () {
      setUp(() => pairingNowStands(runtimes, outside, wire.PairingStand.held));

      test(
        'then its push token, then its installation at Firebase, are deleted once FCM\'s auto-init is off (L497).',
        () {
          expect(forgetting(outside), [
            'Messaging#setAutoInitEnabled false',
            'Messaging#deleteToken',
            'Installations#delete',
          ]);
        },
      );
    });

    group('when its PC resets its pairing while Google can\'t be reached,', () {
      setUp(() async {
        outside.firebase.reachable = false;
        await pairingNowStands(runtimes, outside, wire.PairingStand.open);
      });

      test('then the phone owes Google its forgetting (L497).', () {
        expect(keep.forgettingOwed, isTrue);
      });
    });

    group(
      'when its PC resets its pairing while Google can\'t be reached, and the app launches again once it can,',
      () {
        setUp(() async {
          outside.firebase.reachable = false;
          await pairingNowStands(runtimes, outside, wire.PairingStand.open);
          outside.forget();
          outside.firebase.reachable = true;
          await launch(TargetPlatform.android, keep, outside);
          await until(
            () => !keep.forgettingOwed,
            what: 'the forgetting owed to be done',
          );
        });

        test(
          'then its push token, then its installation at Firebase, are deleted at that launch (L497).',
          () {
            expect(deletes(outside), [
              'Messaging#deleteToken',
              'Installations#delete',
            ]);
          },
        );

        test(
          'then nothing else reaches outside the phone at that launch: no look at Studio-PC, no dial and no watch.',
          () {
            expect(
              [
                outside.looks,
                outside.anywhere.reached.length,
                outside.api.pairingWatches.length,
              ],
              [0, 0, 0],
            );
          },
        );
      },
    );

    group(
      'when its PC resets its pairing while Google can\'t be reached, and a pairing opens on Scan and starts before the app launches again,',
      () {
        setUp(() async {
          outside.firebase.reachable = false;
          await pairingNowStands(runtimes, outside, wire.PairingStand.open);
          outside.forget();
          outside.firebase.reachable = true;
          final pairing = await openPairing(runtimes, PairScreen.scan);
          await pairing.read(pairingStartsProvider)();
        });

        test('then nothing of Firebase is deleted as it starts (L497).', () {
          expect(deletes(outside), isEmpty);
        });

        test(
          'then the phone still owes Google its forgetting: opening Scan clears none of it (L497).',
          () {
            expect(keep.forgettingOwed, isTrue);
          },
        );
      },
    );

    group(
      'when its PC resets its pairing while Google can\'t be reached, then a pairing opens on Scan and the code its PC pushed pairs the phone,',
      () {
        setUp(() async {
          outside.firebase.reachable = false;
          await pairingNowStands(runtimes, outside, wire.PairingStand.open);
          final pairing = await openPairing(runtimes, PairScreen.scan);
          await pairing.read(pairingStartsProvider)();
          outside.api.claimAnswers.add('token-2');
          await runtimes.root.backend.pairWith('KTF4QX');
        });

        test(
          'then the phone owes Google no forgetting: the push token and the installation are the new pairing\'s (L497).',
          () {
            expect(keep.forgettingOwed, isFalse);
          },
        );
      },
    );

    group(
      'when its PC resets its pairing, Google\'s delete of its push token then in flight, and a pairing opens on Scan, the code its PC pushed pairs the phone, and its PC says it\'s paired,',
      () {
        setUp(() async {
          outside.firebase.holdingDeletes = true;
          addTearDown(() {
            outside.firebase.holdingDeletes = false;
            for (final delete in outside.firebase.heldDeletes) {
              if (!delete.isCompleted) delete.complete();
            }
          });
          outside.api.pairingWatches.last.states.add(
            wire.PairingState(stand: wire.PairingStand.open),
          );
          await until(
            () => outside.firebase.heldDeletes.isNotEmpty,
            what: 'the push token\'s delete',
          );
          final pairing = await openPairing(runtimes, PairScreen.scan);
          await pairing.read(pairingStartsProvider)();
          outside.api.claimAnswers.add('token-2');
          await runtimes.root.backend.pairWith('KTF4QX');
          await until(
            () => outside.api.pairingWatches.last.token == 'token-2',
            what: 'the watch with the new token',
          );
          outside.api.pairingWatches.last.states.add(
            wire.PairingState(stand: wire.PairingStand.paired),
          );
          await until(
            () => runtimes.root.backend.pairing.value == AppPairing.paired,
            what: 'the phone paired',
          );
        });

        test(
          'then its pairing\'s watch opens with its new token at once, naming no push target (L497).',
          () {
            final watch = outside.api.pairingWatches.last;
            expect([watch.token, watch.target], ['token-2', null]);
          },
        );

        test(
          'then it stands paired, showing its chats, while the delete is still in flight (L497).',
          () {
            expect(outside.firebase.heldDeletes.single.isCompleted, isFalse);
          },
        );
      },
    );

    group('when its PC resets its pairing, and the app launches again,', () {
      setUp(() async {
        await pairingNowStands(runtimes, outside, wire.PairingStand.open);
        outside.forget();
        await launch(TargetPlatform.android, keep, outside);
      });

      test(
        'then nothing reaches outside the phone at that launch: no call to FCM, no look at Studio-PC, no dial and no watch.',
        () {
          expect(outside.reached, Outside.nothing);
        },
      );
    });
  });

  group(
    'Given an Android phone paired with Studio-PC, launched, whose keychain stops before it forgets a token, as an app that stops then,',
    () {
      late Outside outside;
      late SlowKeychain keep;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        keep = SlowKeychain('token-1', outside.studio)..holdingClears = true;
        await launch(TargetPlatform.android, keep, outside);
      });

      group('when its PC resets its pairing,', () {
        setUp(() async {
          outside.api.pairingWatches.last.states.add(
            wire.PairingState(stand: wire.PairingStand.open),
          );
          await until(() => keep.clears == 1, what: 'the token\'s clear');
        });

        test(
          'then the phone owes Google its forgetting, from before its token goes (L497).',
          () async {
            expect(await keep.owesForgetting(), isTrue);
          },
        );
      });
    },
  );

  group(
    'Given an Android phone paired with Studio-PC that owes Google its forgetting, as a reset left it as the app stopped,',
    () {
      late Outside outside;
      late MemoryTokens keep;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        keep = MemoryTokens('token-1', outside.studio)..forgettingOwed = true;
      });

      test(
        'when the app launches, '
        'then the phone owes Google no forgetting, and nothing of Firebase is deleted (L497).',
        () async {
          await launch(TargetPlatform.android, keep, outside);

          expect([keep.forgettingOwed, deletes(outside)], [false, isEmpty]);
        },
      );
    },
  );

  test(
    'Given an Android phone paired with Studio-PC, which answers on none of its ways, Anywhere included, '
    'when the app launches, and stands in front until it says that its PC is out of reach, '
    'then it says so since before its window opened.',
    () async {
      standPhone(TargetPlatform.android, messenger);
      final never = Completer<void>();
      final outside = await Outside.stand(messenger, dialsAnswer: never.future);
      outside.api.isThere = false;
      final silent = (await stalledServer(0)).port;
      final studio = PairedPc(
        addresses: const ['127.0.0.1'],
        port: silent,
        key: testPcKey,
        name: 'Studio-PC',
      );

      final runtimes = await launch(
        TargetPlatform.android,
        MemoryTokens('token-1', studio),
        outside,
      );
      final windowOpens = DateTime.now();
      final reach = runtimes.root.runtime!.backend.reach..inFront = true;
      await until(() => reach.value.lost, what: 'its PC out of reach');

      expect(reach.value.since!.isBefore(windowOpens), isTrue);
    },
  );

  group(
    'Given an Android phone paired with Studio-PC, launched, reaching it through Anywhere, its ways in not answering,',
    () {
      late Outside outside;
      late PairedRuntime runtime;
      late int looks;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        final behind = (await fakeRuddr(0, secure: testPcSecurity())).port;
        outside = await Outside.stand(messenger, anywhereReaches: behind);
        final runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens('token-1', outside.studio),
          outside,
        );
        runtime = runtimes.root.runtime!;
        await until(
          () => runtime.ways.server.address == PhoneWays.anywhere,
          what: 'Anywhere to answer',
        );
        looks = outside.looks;
      });

      test("when the phone's network changes, "
          'then it asks its ways in again (A435).', () async {
        outside.moves.add(PhoneMove.network);
        await until(() => outside.looks > looks, what: 'a look');

        expect(outside.looks - looks, 1);
      });

      test(
        "when the phone's network changes, "
        'then Anywhere is dialled at its next look, whatever a relay said (A441).',
        () async {
          outside.moves.add(PhoneMove.network);
          await pumpEventQueue();

          expect(outside.anywhere.triedNow, 1);
        },
      );

      test(
        'when you ask it to try again, '
        'then Anywhere is dialled at its next look, whatever a relay said (A441).',
        () {
          runtime.backend.reach.tryNow();

          expect(outside.anywhere.triedNow, 1);
        },
      );

      test("when its runtime ended and the phone's network changes, "
          'then nothing asks its ways in (A435).', () async {
        await runtime.end();

        outside.moves.add(PhoneMove.network);
        await pumpEventQueue();

        expect(
          (looks: outside.looks - looks, heard: outside.moves.hasListener),
          (looks: 0, heard: false),
        );
      });
    },
  );

  group('Given an iPhone paired with Studio-PC, launched,', () {
    late Outside outside;
    late MemoryTokens keep;
    late PhoneRuntimes runtimes;

    setUp(() async {
      standPhone(TargetPlatform.iOS, messenger);
      outside = await Outside.stand(messenger);
      keep = MemoryTokens('token-1', outside.studio);
      runtimes = await launch(TargetPlatform.iOS, keep, outside);
    });

    group('when its PC resets its pairing,', () {
      setUp(() => pairingNowStands(runtimes, outside, wire.PairingStand.open));

      test(
        'then FCM\'s auto-init, turned on at the launch, is turned off again, which FCM keeps for the next launch.',
        () {
          expect(autoInits(outside), [
            'Messaging#setAutoInitEnabled true',
            'Messaging#setAutoInitEnabled false',
          ]);
        },
      );

      test(
        'then its push token, then its installation at Firebase, are deleted once FCM\'s auto-init is off (L497).',
        () {
          expect(forgetting(outside), [
            'Messaging#setAutoInitEnabled false',
            'Messaging#deleteToken',
            'Installations#delete',
          ]);
        },
      );
    });

    group('when its PC resets its pairing, and the app launches again,', () {
      setUp(() async {
        await pairingNowStands(runtimes, outside, wire.PairingStand.open);
        outside.forget();
        await launch(TargetPlatform.iOS, keep, outside);
      });

      test(
        'then nothing reaches outside the phone at that launch: no call to FCM, no look at Studio-PC, no dial and no watch.',
        () {
          expect(outside.reached, Outside.nothing);
        },
      );
    });
  });

  group(
    'Given an Android phone that holds no token, launched, its pairing opened on Scan and started by its first outside work, as a QR\'s read,',
    () {
      late Outside outside;
      late MemoryTokens keep;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        keep = MemoryTokens();
        runtimes = await launch(TargetPlatform.android, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.scan);
        await pairing.read(pairingStartsProvider)();
      });

      group('when the pairing is left with nothing paired,', () {
        setUp(() => leavePairing(runtimes, pairing));

        test(
          'then FCM\'s auto-init, turned on as the pairing started, is turned off again, which FCM keeps for the next launch.',
          () {
            expect(autoInits(outside), [
              'Messaging#setAutoInitEnabled true',
              'Messaging#setAutoInitEnabled false',
            ]);
          },
        );
      });

      group(
        'when the pairing is left with nothing paired, and the app launches again,',
        () {
          setUp(() async {
            final left = runtimes.root.runtime!;
            await leavePairing(runtimes, pairing);
            await untilEnded(left);
            outside.forget();
            await launch(TargetPlatform.android, keep, outside);
          });

          test(
            'then nothing reaches outside the phone at that launch: no call to FCM, no look, no dial and no watch.',
            () {
              expect(outside.reached, Outside.nothing);
            },
          );
        },
      );
    },
  );

  group(
    'Given an iPhone that holds no token, launched, its pairing opened on Scan and started by its first outside work, as a QR\'s read,',
    () {
      late Outside outside;
      late MemoryTokens keep;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;

      setUp(() async {
        standPhone(TargetPlatform.iOS, messenger);
        outside = await Outside.stand(messenger);
        keep = MemoryTokens();
        runtimes = await launch(TargetPlatform.iOS, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.scan);
        await pairing.read(pairingStartsProvider)();
      });

      group('when the pairing is left with nothing paired,', () {
        setUp(() => leavePairing(runtimes, pairing));

        test(
          'then FCM\'s auto-init, turned on as the pairing started, is turned off again, which FCM keeps for the next launch.',
          () {
            expect(autoInits(outside), [
              'Messaging#setAutoInitEnabled true',
              'Messaging#setAutoInitEnabled false',
            ]);
          },
        );
      });

      group(
        'when the pairing is left with nothing paired, and the app launches again,',
        () {
          setUp(() async {
            final left = runtimes.root.runtime!;
            await leavePairing(runtimes, pairing);
            await untilEnded(left);
            outside.forget();
            await launch(TargetPlatform.iOS, keep, outside);
          });

          test(
            'then nothing reaches outside the phone at that launch: no call to FCM, no look, no dial and no watch.',
            () {
              expect(outside.reached, Outside.nothing);
            },
          );
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched, its first pairing opened on Scan and started while its notifications still set up,',
    () {
      late Outside outside;
      late Completer<void> setUpEnds;
      late PhoneRuntimes runtimes;
      late ProviderContainer first;
      late Future<void> startingFirst;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        final settingUp = Completer<void>();
        setUpEnds = Completer<void>();
        messenger.setMockMethodCallHandler(notificationsChannel, (call) async {
          if (call.method != 'initialize') return null;
          if (!settingUp.isCompleted) {
            settingUp.complete();
            await setUpEnds.future.timeout(const Duration(seconds: 10));
          }
          return true;
        });
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens(),
          outside,
        );
        first = await openPairing(runtimes, PairScreen.scan);
        startingFirst = first.read(pairingStartsProvider)();
        await settingUp.future.timeout(const Duration(seconds: 10));
      });

      group(
        'when it is left, a second pairing opens on Type it and starts, and the first\'s notifications then end setting up,',
        () {
          setUp(() async {
            await leavePairing(runtimes, first);
            final second = await openPairing(runtimes, PairScreen.type);
            await second.read(pairingStartsProvider)();
            setUpEnds.complete();
            await startingFirst;
          });

          test(
            'then FCM\'s auto-init stays on, as the second pairing turned it on.',
            () {
              expect(outside.firebase.autoInit, isTrue);
            },
          );
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched, its notifications failing to set up, its pairing opened on Scan,',
    () {
      late Outside outside;
      late ProviderContainer pairing;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        messenger.setMockMethodCallHandler(notificationsChannel, (call) async {
          if (call.method == 'initialize') {
            throw PlatformException(code: 'unavailable');
          }
          return null;
        });
        final runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens(),
          outside,
        );
        pairing = await openPairing(runtimes, PairScreen.scan);
      });

      group('when its first outside work starts it,', () {
        setUp(() => pairing.read(pairingStartsProvider)());

        test(
          'then FCM\'s auto-init, turned on as it started, is turned off again, which FCM keeps for the next launch.',
          () {
            expect(autoInits(outside), [
              'Messaging#setAutoInitEnabled true',
              'Messaging#setAutoInitEnabled false',
            ]);
          },
        );

        test('then the pairing goes on without push: its app hears none.', () {
          expect(pairing.read(pushProvider), isNull);
        });
      });
    },
  );

  group(
    'Given an Android phone that holds no token, launched, its pairing started on Type it, its backend\'s start waiting on the keychain\'s read,',
    () {
      late SlowKeychain keep;
      late FakePush push;
      late ProviderContainer pairing;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        keep = SlowKeychain();
        push = FakePush(first: 'fcm-target');
        final runtimes = await PhoneRuntimes.launch(
          keep: keep,
          built: null,
          platform: TargetPlatform.android,
          starts: (
            push: (_, _) => HeldPushStarts(push),
            anywhere: (_) => outside.anywhere,
            api: (_) => outside.api,
            moves: () => const Stream.empty(),
          ),
        );
        addTearDown(() async => runtimes.root.runtime?.end());
        pairing = await openPairing(runtimes, PairScreen.type);
        keep.holdingReads = true;
        await pairing.read(pairingStartsProvider)();
        await until(
          () => keep.heldReads.isNotEmpty,
          what: 'the keychain\'s read',
        );
      });

      group('when Back is taken, and the keychain\'s read then answers,', () {
        setUp(() async {
          goBack(pairing);
          for (final read in keep.heldReads) {
            read.complete();
          }
          await pumpEventQueue();
        });

        test('then nothing hears the targets FCM gives from then on.', () {
          expect(push.tokensHeard, isFalse);
        });
      });
    },
  );

  group(
    'Given an Android phone that holds no token, launched, Type it\'s address typed, and its read of the PC\'s key there under way,',
    () {
      late Outside outside;
      late MemoryTokens keep;
      late ProviderContainer pairing;
      late Future<String?> reads;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
        keep = MemoryTokens();
        final runtimes = await launch(TargetPlatform.android, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.type);
        await pairing.read(pairingStartsProvider)();
        reads = runtimes.root.backend.keyAt('127.0.0.1', port);
      });

      group(
        'when Back is taken, the read then ends, and the phone rests on Pair with your PC,',
        () {
          setUp(() async {
            goBack(pairing);
            await reads.then((_) {}, onError: (Object _) {});
            await restOnPairing(pairing);
          });

          test(
            'then nothing is claimed, and the phone keeps no token.',
            () async {
              expect(
                {
                  'claims': [
                    for (final call in outside.api.calls)
                      if (call.first == 'claimPairingAt') call,
                  ],
                  'token': await keep.read(),
                },
                {'claims': isEmpty, 'token': null},
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched, Scan\'s QR read, its PC answering at none of its ways in but through Anywhere, and its dial there under way,',
    () {
      late Outside outside;
      late MemoryTokens keep;
      late Completer<void> dialAnswers;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;
      late Future<void> pairs;

      setUp(() async {
        dialAnswers = Completer<void>();
        standPhone(TargetPlatform.android, messenger);
        final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
        outside = await Outside.stand(
          messenger,
          dialsAnswer: dialAnswers.future,
          anywhereReaches: port,
        );
        outside.api.claimAnswers.add(
          wire.PairingToken(token: 'token-late', endpointId: testServerId),
        );
        keep = MemoryTokens();
        runtimes = await launch(TargetPlatform.android, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.scan);
        await pairing.read(pairingStartsProvider)();
        pairs = runtimes.root.backend.pairOnWiFi(
          outside.studioQr(endpointId: testServerId, ticket: 'ticket-1'),
        );
        await until(
          () => outside.anywhere.reached.isNotEmpty,
          what: 'the dial through Anywhere',
        );
      });

      group(
        'when Back is taken, the dial then reaches the PC, and the phone rests on Pair with your PC,',
        () {
          setUp(() async {
            goBack(pairing);
            dialAnswers.complete();
            await pairs.then((_) {}, onError: (Object _) {});
            await restOnPairing(pairing);
          });

          test('then no claim is made.', () {
            expect([
              for (final call in outside.api.calls)
                if (call.first == 'claimPairingAt') call,
            ], isEmpty);
          });

          test('then the phone keeps no token.', () async {
            expect(await keep.read(), isNull);
          });

          test('then an unpaired root takes the pairing\'s place.', () {
            expect(runtimes.root.runtime, isNull);
          });
        },
      );
    },
  );

  group(
    'Given an iPhone that holds no token, launched, Scan\'s QR read, its PC answering at none of its ways in but through Anywhere, and its dial there under way,',
    () {
      late Outside outside;
      late MemoryTokens keep;
      late Completer<void> dialAnswers;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;
      late Future<void> pairs;

      setUp(() async {
        dialAnswers = Completer<void>();
        standPhone(TargetPlatform.iOS, messenger);
        final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
        outside = await Outside.stand(
          messenger,
          dialsAnswer: dialAnswers.future,
          anywhereReaches: port,
        );
        outside.api.claimAnswers.add(
          wire.PairingToken(token: 'token-late', endpointId: testServerId),
        );
        keep = MemoryTokens();
        runtimes = await launch(TargetPlatform.iOS, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.scan);
        await pairing.read(pairingStartsProvider)();
        pairs = runtimes.root.backend.pairOnWiFi(
          outside.studioQr(endpointId: testServerId, ticket: 'ticket-1'),
        );
        await until(
          () => outside.anywhere.reached.isNotEmpty,
          what: 'the dial through Anywhere',
        );
      });

      group(
        'when Back is taken, the dial then reaches the PC, and the phone rests on Pair with your PC,',
        () {
          setUp(() async {
            goBack(pairing);
            dialAnswers.complete();
            await pairs.then((_) {}, onError: (Object _) {});
            await restOnPairing(pairing);
          });

          test('then no claim is made.', () {
            expect([
              for (final call in outside.api.calls)
                if (call.first == 'claimPairingAt') call,
            ], isEmpty);
          });

          test('then the phone keeps no token.', () async {
            expect(await keep.read(), isNull);
          });

          test('then an unpaired root takes the pairing\'s place.', () {
            expect(runtimes.root.runtime, isNull);
          });
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched, Scan\'s QR read, its PC answering at its Wi-Fi\'s way in, and its claim there under way,',
    () {
      late MemoryTokens keep;
      late Completer<String> claimAnswers;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;
      late Future<void> pairs;

      setUp(() async {
        claimAnswers = Completer<String>();
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
        outside.api.claimAnswers.add(claimAnswers.future);
        keep = MemoryTokens();
        runtimes = await launch(TargetPlatform.android, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.scan);
        await pairing.read(pairingStartsProvider)();
        pairs = runtimes.root.backend.pairOnWiFi(studioAt(port));
        await until(
          () => outside.api.calls.any((call) => call.first == 'claimPairingAt'),
          what: 'the claim at the Wi-Fi\'s way in',
        );
      });

      group(
        'when Back is taken, the claim then answers with its token, and the phone rests on Pair with your PC,',
        () {
          setUp(() async {
            goBack(pairing);
            claimAnswers.complete('token-late');
            await pairs.then((_) {}, onError: (Object _) {});
            await restOnPairing(pairing);
          });

          test('then the phone keeps no token.', () async {
            expect(await keep.read(), isNull);
          });

          test('then an unpaired root takes the pairing\'s place.', () {
            expect(runtimes.root.runtime, isNull);
          });
        },
      );
    },
  );

  group(
    'Given an iPhone that holds no token, launched, Scan\'s QR read, its PC answering at its Wi-Fi\'s way in, and its claim there under way,',
    () {
      late MemoryTokens keep;
      late Completer<String> claimAnswers;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;
      late Future<void> pairs;

      setUp(() async {
        claimAnswers = Completer<String>();
        standPhone(TargetPlatform.iOS, messenger);
        final outside = await Outside.stand(messenger);
        final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
        outside.api.claimAnswers.add(claimAnswers.future);
        keep = MemoryTokens();
        runtimes = await launch(TargetPlatform.iOS, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.scan);
        await pairing.read(pairingStartsProvider)();
        pairs = runtimes.root.backend.pairOnWiFi(studioAt(port));
        await until(
          () => outside.api.calls.any((call) => call.first == 'claimPairingAt'),
          what: 'the claim at the Wi-Fi\'s way in',
        );
      });

      group(
        'when Back is taken, the claim then answers with its token, and the phone rests on Pair with your PC,',
        () {
          setUp(() async {
            goBack(pairing);
            claimAnswers.complete('token-late');
            await pairs.then((_) {}, onError: (Object _) {});
            await restOnPairing(pairing);
          });

          test('then the phone keeps no token.', () async {
            expect(await keep.read(), isNull);
          });

          test('then an unpaired root takes the pairing\'s place.', () {
            expect(runtimes.root.runtime, isNull);
          });
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched, Scan\'s QR read, its claim at its Wi-Fi\'s way in answered, and its keychain still keeping the token,',
    () {
      late SlowKeychain keep;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;
      late Future<void> pairs;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        final port = (await fakeRuddr(0, secure: testPcSecurity())).port;
        outside.api.claimAnswers.add('token-late');
        keep = SlowKeychain();
        runtimes = await launch(TargetPlatform.android, keep, outside);
        pairing = await openPairing(runtimes, PairScreen.scan);
        await pairing.read(pairingStartsProvider)();
        keep.holdingWrites = true;
        pairs = runtimes.root.backend.pairOnWiFi(studioAt(port));
        await until(
          () => keep.heldWrites.isNotEmpty,
          what: 'the keychain\'s write',
        );
      });

      group(
        'when Back is taken, the keychain then keeps it, and the phone rests on Pair with your PC,',
        () {
          setUp(() async {
            goBack(pairing);
            for (final write in keep.heldWrites) {
              write.complete();
            }
            await pairs.then((_) {}, onError: (Object _) {});
            await restOnPairing(pairing);
          });

          test(
            'then the phone keeps no token, as its next launch would find one.',
            () async {
              expect(await keep.read(), isNull);
            },
          );

          test('then an unpaired root takes the pairing\'s place.', () {
            expect(runtimes.root.runtime, isNull);
          });
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched, DuckDuckGo the search engine it keeps,',
    () {
      late SearchEngineFile engines;
      late PhoneRuntimes runtimes;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('kept-at-start.');
        addTearDown(() => folder.delete(recursive: true));
        engines = SearchEngineFile(File('${folder.path}/search_engine.json'));
        await engines.write(SearchEngine.duckDuckGo);
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens(),
          outside,
          kept: KeptAtStart(searchEngine: engines),
        );
      });

      group(
        'when Bing is chosen, as the search engine\'s menu keeps it, and Scan opens a pairing,',
        () {
          late ProviderContainer pairing;

          setUp(() async {
            await engines.write(SearchEngine.bing);
            pairing = await openPairing(runtimes, PairScreen.scan);
          });

          test(
            'then the pairing\'s root starts from Bing, not from the launch\'s DuckDuckGo.',
            () {
              expect(
                pairing.read(searchEngineAtStartProvider),
                SearchEngine.bing,
              );
            },
          );
        },
      );
    },
  );
  group(
    'Given an Android phone that holds no token, launched, DuckDuckGo the search engine its file keeps, the file slow to take what\'s written,',
    () {
      late Completer<void> takes;
      late SlowSearchEngineFile engines;
      late PhoneRuntimes runtimes;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('kept-at-start.');
        addTearDown(() => folder.delete(recursive: true));
        final file = File('${folder.path}/search_engine.json');
        await SearchEngineFile(file).write(SearchEngine.duckDuckGo);
        takes = Completer<void>();
        engines = SlowSearchEngineFile(file, takes.future);
        addTearDown(() async {
          if (!takes.isCompleted) takes.complete();
          await engines.written;
        });
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens(),
          outside,
          kept: KeptAtStart(searchEngine: engines),
        );
      });

      group(
        'when Bing is chosen in its root, as the search engine\'s menu chooses it, and Scan opens a pairing before the file took it,',
        () {
          late ProviderContainer pairing;

          setUp(() async {
            // The root's own overrides carry the file, as the launch's
            // KeptAtStart gives it to each root.
            final unpaired = ProviderContainer(
              overrides: runtimes.root.overrides,
            );
            addTearDown(unpaired.dispose);
            unpaired
                .read(searchEngineProvider.notifier)
                .choose(SearchEngine.bing);
            pairing = await openPairing(runtimes, PairScreen.scan);
          });

          test(
            'then the pairing\'s root starts from Bing, as the launch holds it.',
            () {
              expect(
                pairing.read(searchEngineAtStartProvider),
                SearchEngine.bing,
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched, Type it open, its push still starting as an address on a PC that answers is typed,',
    () {
      late ServerSocket pc;
      late Completer<Push?> pushStarts;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;
      late Future<void> looking;
      var connections = 0;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        connections = 0;
        pc = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(pc.close);
        pc.listen((connection) {
          connections++;
          connection.destroy();
        });
        pushStarts = Completer<Push?>();
        final starting = Completer<void>();
        runtimes = await PhoneRuntimes.launch(
          keep: MemoryTokens(),
          built: null,
          platform: TargetPlatform.android,
          starts: (
            push: (_, _) => SlowPushStarts(starting, pushStarts.future),
            anywhere: (_) => outside.anywhere,
            api: (_) => outside.api,
            moves: () => const Stream.empty(),
          ),
        );
        addTearDown(() async => runtimes.root.runtime?.end());
        pairing = await openPairing(runtimes, PairScreen.type);
        final backend = runtimes.root.backend;
        // As Type it reads the typed address's key: once its pairing
        // started.
        looking = () async {
          await pairing.read(pairingStartsProvider)();
          await backend.keyAt('127.0.0.1', pc.port);
        }();
        await starting.future.timeout(const Duration(seconds: 10));
      });

      group(
        'when Back is taken, the phone rests on Pair with your PC, and the push\'s start then ends,',
        () {
          setUp(() async {
            await leavePairing(runtimes, pairing);
            pushStarts.complete(null);
            await looking.timeout(const Duration(seconds: 10));
          });

          test('then nothing connects to the typed PC.', () {
            expect(connections, 0);
          });
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token, launched as its build changed, What\'s new holding L81, which it hadn\'t shown,',
    () {
      late PhoneRuntimes runtimes;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('kept-builds.');
        addTearDown(() => folder.delete(recursive: true));
        final builds = BuildsFile(File('${folder.path}/builds.json'));
        await builds.write(
          KeptBuilds(
            builds: [
              RanBuild(
                build: 'b1',
                firstRan: DateTime.utc(2026, 11, 12),
                files: [l80.file],
              ),
            ],
          ),
        );
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens(),
          outside,
          kept: KeptAtStart(
            changes: () => KnownChanges.load(
              build: 'b2',
              asset: bakedAsset([l80, l81]),
              kept: builds,
              now: DateTime.utc(2026, 11, 13),
              platform: TargetPlatform.android,
            ),
          ),
        );
      });

      group('when Scan opens a pairing,', () {
        late ProviderContainer pairing;

        setUp(() async {
          pairing = await openPairing(runtimes, PairScreen.scan);
        });

        test(
          'then the pairing\'s root, which shows Home once paired, still holds L81 for What\'s new.',
          () {
            expect(
              [
                for (final change in pairing.read(changesAtStartProvider).news)
                  change.file,
              ],
              [l81.file],
            );
          },
        );
      });
    },
  );
  group(
    'Given an Android phone that holds no token, launched, a first pairing started on Scan and left, FCM not yet answering the off its end asked for,',
    () {
      late Outside outside;
      late PhoneRuntimes runtimes;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        outside = await Outside.stand(messenger);
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens(),
          outside,
        );
        final first = await openPairing(runtimes, PairScreen.scan);
        await first.read(pairingStartsProvider)();
        outside.firebase.holdingAutoInit = true;
        await leavePairing(runtimes, first);
      });

      group(
        'when a second pairing opens on Type it and starts, and FCM then answers each ask,',
        () {
          late List<String> beforeFcmAnswered;

          setUp(() async {
            final second = await openPairing(runtimes, PairScreen.type);
            final starting = second.read(pairingStartsProvider)();
            await pumpEventQueue();
            beforeFcmAnswered = autoInits(outside);
            outside.firebase.holdingAutoInit = false;
            while (outside.firebase.heldAutoInits.isNotEmpty) {
              outside.firebase.heldAutoInits.removeAt(0).complete();
              await pumpEventQueue();
            }
            await starting.timeout(const Duration(seconds: 10));
          });

          test(
            'then the second\'s on is asked only once FCM answered the first\'s off.',
            () {
              expect(beforeFcmAnswered, [
                'Messaging#setAutoInitEnabled true',
                'Messaging#setAutoInitEnabled false',
              ]);
            },
          );

          test('then FCM\'s auto-init ends on, for the second pairing.', () {
            expect(outside.firebase.autoInit, isTrue);
          });
        },
      );
    },
  );
  group(
    'Given an Android phone that holds no token, launched, Scan open, its push still starting as the QR of a PC that answers is read,',
    () {
      late ServerSocket pc;
      late Completer<Push?> pushStarts;
      late PhoneRuntimes runtimes;
      late ProviderContainer pairing;
      late Future<void> pairs;
      var connections = 0;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        connections = 0;
        pc = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(pc.close);
        pc.listen((connection) {
          connections++;
          connection.destroy();
        });
        pushStarts = Completer<Push?>();
        final starting = Completer<void>();
        runtimes = await PhoneRuntimes.launch(
          keep: MemoryTokens(),
          built: null,
          platform: TargetPlatform.android,
          starts: (
            push: (_, _) => SlowPushStarts(starting, pushStarts.future),
            anywhere: (_) => outside.anywhere,
            api: (_) => outside.api,
            moves: () => const Stream.empty(),
          ),
        );
        addTearDown(() async => runtimes.root.runtime?.end());
        pairing = await openPairing(runtimes, PairScreen.scan);
        final backend = runtimes.root.backend;
        // As Scan pairs by the QR it read: once its pairing started.
        pairs = () async {
          await pairing.read(pairingStartsProvider)();
          await backend.pairOnWiFi(studioAt(pc.port));
        }();
        await starting.future.timeout(const Duration(seconds: 10));
      });

      group(
        'when Back is taken, the phone rests on Pair with your PC, and the push\'s start then ends,',
        () {
          setUp(() async {
            await leavePairing(runtimes, pairing);
            pushStarts.complete(null);
            await pairs
                .then((_) {}, onError: (Object _) {})
                .timeout(const Duration(seconds: 10));
          });

          test('then nothing connects to the PC.', () {
            expect(connections, 0);
          });
        },
      );
    },
  );

  group(
    'Given an Android phone paired with Studio-PC, launched as its build changed, its What\'s new due with L81, which you then closed,',
    () {
      late FakeApi api;
      late PhoneRuntimes runtimes;
      late PairedRuntime launched;

      setUp(() async {
        standPhone(TargetPlatform.android, messenger);
        final outside = await Outside.stand(messenger);
        api = outside.api;
        final changes = KnownChanges(
          build: 'b2',
          own: const [l81],
          news: const [l81],
          ran: [
            RanBuild(
              build: 'b2',
              firstRan: DateTime.utc(2026, 11, 13),
              files: [l81.file],
            ),
          ],
        );
        runtimes = await launch(
          TargetPlatform.android,
          MemoryTokens('token-1', outside.studio),
          outside,
          kept: KeptAtStart(changes: () async => changes),
        );
        launched = runtimes.root.runtime!;
        final app = ProviderContainer(overrides: runtimes.root.overrides);
        addTearDown(app.dispose);
        // What What's new's sheet tells as it opens by itself and closes.
        app.read(changesProvider.notifier)
          ..opening()
          ..shown();
      });

      group(
        'when its PC resets its pairing, the phone rests on Pair with your PC, and a pairing opens on Scan and works,',
        () {
          late ProviderContainer pairing;

          setUp(() async {
            api.pairingWatches.last.states.add(
              wire.PairingState(stand: wire.PairingStand.open),
            );
            await until(() => launched.ended, what: 'the reset\'s end');
            final reset = ProviderContainer(overrides: runtimes.root.overrides);
            addTearDown(reset.dispose);
            await restOnPairing(reset);
            await until(
              () => runtimes.root.runtime == null,
              what: 'the unpaired root',
            );
            pairing = await openPairing(runtimes, PairScreen.scan);
            await pairing
                .read(pairingStartsProvider)()
                .timeout(const Duration(seconds: 10));
            api.claimAnswers.add('token-2');
            await runtimes.root.backend.pairWith('KTF4QX');
            api.pairingWatches.last.states.add(
              wire.PairingState(stand: wire.PairingStand.paired),
            );
            await pumpEventQueue();
          });

          test(
            'then What\'s new stays closed in the pairing\'s root, once shown in the launch.',
            () {
              expect(
                pairing.read(changesProvider).whatsNew,
                WhatsNewStage.done,
              );
            },
          );
        },
      );
    },
  );
}

/// Studio-PC's QR, its Wi-Fi's way in the loopback's [port], where a
/// server answers as the PC.
PairingQr studioAt(int port) => PairingQr(
  addresses: const ['127.0.0.1'],
  port: port,
  code: 'KTF4QX',
  key: testPcKey,
  name: 'Studio-PC',
);

/// A paired runtime's push that starts as [push], with nothing of FCM's.
final class HeldPushStarts implements PushStarts {
  HeldPushStarts(this.push);

  final FakePush push;

  @override
  Future<CallItem?> startedBy() async => null;

  @override
  Future<Push?> start() async => push;

  @override
  Future<void> end() async {}

  @override
  Future<void> forgetOwed() async {}
}

/// A paired runtime's push whose start tells [starting], then ends once
/// [ends] does, as one whose notifications set up slowly.
final class SlowPushStarts implements PushStarts {
  SlowPushStarts(this.starting, this.ends);

  final Completer<void> starting;
  final Future<Push?> ends;

  @override
  Future<CallItem?> startedBy() async => null;

  @override
  Future<Push?> start() {
    starting.complete();
    return ends;
  }

  @override
  Future<void> end() async {}

  @override
  Future<void> forgetOwed() async {}
}

/// A search engine's file that takes what's written to it only once
/// [takes] completes, as a device slow to write does.
class SlowSearchEngineFile extends SearchEngineFile {
  SlowSearchEngineFile(super.file, this.takes);

  final Future<void> takes;

  @override
  Future<void> write(SearchEngine engine) async {
    await takes;
    await super.write(engine);
  }
}
