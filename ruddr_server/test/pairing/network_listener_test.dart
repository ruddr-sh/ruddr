import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show MachineOs;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart'
    show StartedServer, acceptingAddresses, nonLoopbackAddresses;
import 'support/wifi_clients.dart';

/// On a Mac and on a Linux PC, the server answers your network itself (S573;
/// SPEC §14 and §15; phone.md, On your own Wi-Fi): the compiled server, its
/// system given, its Wi-Fi listener on every address the machine has while a
/// phone is paired or a Pair a phone panel is open, and on 127.0.0.1 alone
/// while neither holds, as it always is in WSL. Its calls go through real
/// sockets, at an address of this machine's that isn't loopback.
void main() {
  const opened = 'wifi: your network reaches this server on port';
  const closed = 'wifi: your network reaches this server no more';

  /// The compiled server, started as on [os], whose kernel is [kernel] on
  /// Linux, the test's streams taking its listener's key alone.
  Future<StartedServer> startOn(MachineOs os, {String? kernel}) async {
    final server = await startWithWifi(os: os, kernel: kernel);
    final port = server.wifiPort!;
    pinStreams(port, await keyServedOn(port));
    return server;
  }

  Future<StartedServer> startOnMac() => startOn(MachineOs.macOS);
  Future<StartedServer> startOnLinux() =>
      startOn(MachineOs.linux, kernel: linuxKernel);

  /// This machine's own IPv4 address on its network.
  Future<String> networkAddress() async => (await nonLoopbackAddresses())
      .firstWhere((address) => address.type == InternetAddressType.IPv4)
      .address;

  /// Whether [address] takes a connection on [server]'s Wi-Fi port.
  Future<bool> takesCalls(StartedServer server, String address) async =>
      (await acceptingAddresses([
        InternetAddress(address),
      ], server.wifiPort!)).isNotEmpty;

  /// A phone's token, claimed at [address] with [qr]'s code.
  Future<String> claimAt(StartedServer server, String address, PairingQr qr) =>
      onWifi(
        server,
        qr.key!,
        null,
        (client) => client.pairing.claim(DevicePlatform.android, qr.code),
        at: address,
      );

  /// The addresses [server]'s Wi-Fi port listens on now.
  Future<List<String>> wifiAddresses(StartedServer server) async => [
    for (final each in await server.listeningAddresses())
      if (each.endsWith(':${server.wifiPort}'))
        each.substring(0, each.lastIndexOf(':')),
  ];

  /// How [call] with [token], or none, fails on [server]'s Wi-Fi port, its
  /// key [key], at each of the machine's addresses [at].
  Future<List<Object?>> failuresAt(
    List<String> at,
    StartedServer server,
    String key,
    Future<Object?> Function(Client client) call, {
    String? token,
  }) async => [
    for (final address in at)
      await failureOf(() => onWifi(server, key, token, call, at: address)),
  ];

  /// How a phone's claim with [code] fails on [server]'s Wi-Fi port, its key
  /// [key], at [address], from the machine's address [from], or as it goes
  /// there by itself; null when it pairs.
  Future<Object?> claimFailure(
    StartedServer server,
    String key,
    String address,
    String code, {
    String? from,
  }) => failureOf(
    () => onWifi(
      server,
      key,
      null,
      (client) => client.pairing.claim(DevicePlatform.android, code),
      at: address,
      from: from,
    ),
  );

  /// Claims at [address] from the machine's address [from] with ten wrong
  /// codes, five for each code [panel] shows, which end it; then the QR it
  /// shows next.
  Future<PairingQr> claimWronglyTenTimes(
    StartedServer server,
    PairPanel panel,
    String address, {
    required String from,
  }) async {
    var qr = await panel.nextCode();
    for (var code = 0; code < 2; code++) {
      for (final wrong in [
        'AAA-AAA',
        'AAA-AAB',
        'AAA-AAC',
        'AAA-AAD',
        'AAA-AAE',
      ]) {
        await claimFailure(server, qr.key!, address, wrong, from: from);
      }
      qr = await panel.nextCode();
    }
    return qr;
  }

  /// A phone paired with [server] by its app's code alone, no panel open,
  /// its pairing.watch and its machine.watch open at the machine's [address]:
  /// how it stands, as it hears it, and the end of its machine.watch.
  Future<({List<PairingStand> stands, Future<void> ended})> watchingPhone(
    StartedServer server,
    String address,
  ) async {
    final token = await server.appToken;
    final qr = await onApi(server, token, (client) => client.pairing.code());
    // At 127.0.0.1, as through Anywhere: your network isn't let in yet.
    final phone = await claimAt(server, '127.0.0.1', qr);
    await server.untilSaid(opened);
    final client = wifiClient(
      server.wifiPort!,
      qr.key!,
      token: phone,
      at: address,
    );
    addTearDown(client.close);
    final stands = <PairingStand>[];
    client.pairing
        .watch(null)
        .listen((state) => stands.add(state.stand), onError: (Object _) {});
    final heard = Completer<void>();
    final end = Completer<void>();
    client.machine.watch().listen(
      (_) {
        if (!heard.isCompleted) heard.complete();
      },
      onError: (Object _) {},
      onDone: end.complete,
    );
    await untilDone(heard.future, 'the machine\'s first reading');
    await until(
      () => stands.isNotEmpty,
      what: 'the phone to hear how it stands',
    );
    return (stands: stands, ended: end.future);
  }

  /// That a claim was held off, its code untried.
  final isHeldOff = isA<AgentException>().having(
    (error) => error.message,
    'message',
    startsWith('too many wrong codes'),
  );

  /// What `ruddr.identify` answers at [address], over https with [key].
  Future<String> identifyAt(StartedServer server, String address, String key) =>
      onWifi(
        server,
        key,
        null,
        (client) => client.ruddr.identify(),
        at: address,
      );

  group('Given the server on a Mac, your desktop app paired and no phone,', () {
    late StartedServer server;
    late String network;
    late String token;

    setUp(() async {
      network = await networkAddress();
      server = await startOnMac();
      token = await server.appToken;
    });

    test(
      'when a connection is tried at the Mac\'s address on your network and at 127.0.0.1, '
      'then only 127.0.0.1 takes it.',
      () async {
        final taken = [
          await takesCalls(server, network),
          await takesCalls(server, '127.0.0.1'),
        ];

        expect(taken, [false, true]);
      },
    );

    test(
      'when Pair a phone opens, and shows a code, and closes with no phone paired, '
      'then nothing takes a connection at the Mac\'s address on your network, and 127.0.0.1 still does.',
      () async {
        final panel = PairPanel.open(server, token);
        await panel.nextCode();
        final whileOpen = await takesCalls(server, network);
        await panel.close();
        await server.untilSaid(closed);
        final taken = [
          await takesCalls(server, network),
          await takesCalls(server, '127.0.0.1'),
        ];

        expect(
          [whileOpen, taken],
          [
            true,
            [false, true],
          ],
        );
      },
    );
  });

  group('Given the server on a Mac, your desktop app paired and no phone,', () {
    late StartedServer server;
    late String network;
    late String token;

    setUpAll(() async {
      network = await networkAddress();
      server = await startOnMac();
      token = await server.appToken;
    });

    group('when Pair a phone opens and its first code comes,', () {
      late PairingQr qr;
      late String onNetwork;
      late String onLoopback;
      late List<String> listening;

      setUpAll(() async {
        qr = await PairPanel.open(server, token).nextCode();
        onNetwork = await identifyAt(server, network, qr.key!);
        onLoopback = await identifyAt(server, '127.0.0.1', qr.key!);
        listening = await server.listeningAddresses();
      });

      test('then its QR carries the listener\'s port.', () {
        expect(qr.port, server.wifiPort);
      });

      test(
        'then ruddr.identify answers at the Mac\'s address on your network, over https with the QR\'s key.',
        () {
          expect(onNetwork, 'ruddr');
        },
      );

      test(
        'then ruddr.identify answers on 127.0.0.1 too, where Anywhere passes its phones on.',
        () {
          expect(onLoopback, 'ruddr');
        },
      );

      test('then the API\'s port still listens on 127.0.0.1 alone.', () {
        expect(
          listening,
          unorderedEquals([
            '127.0.0.1:${server.port}',
            '0.0.0.0:${server.wifiPort}',
          ]),
        );
      });
    });
  });

  group(
    'Given the server on a Mac, and a phone that paired with it on your network by Pair a phone\'s code, the panel gone,',
    () {
      late StartedServer server;
      late String network;
      late PairingQr qr;
      late String phone;

      setUp(() async {
        network = await networkAddress();
        server = await startOnMac();
        final panel = PairPanel.open(server, await server.appToken);
        qr = await panel.nextCode();
        phone = await claimAt(server, network, qr);
        final paired = await panel.next();
        if (paired.kind != PhonePairingEventKind.paired) {
          throw StateError('The panel heard ${paired.kind}.');
        }
        await panel.close();
      });

      test(
        'when the phone opens machine.watch at the Mac\'s address on your network, '
        'then it hears the machine as it reads now.',
        () async {
          final first = await onWifi(
            server,
            qr.key!,
            phone,
            (client) => client.machine.watch().first,
            at: network,
          );

          expect(first.kind, MachineEventKind.reading);
        },
      );

      group('when the server restarts, and nothing opens Pair a phone,', () {
        late MachineEvent first;

        setUp(() async {
          final restarted = await server.restarted();
          addTearDown(restarted.stop);
          await restarted.untilSaid(opened);
          pinStreams(restarted.wifiPort!, qr.key!);
          first = await onWifi(
            restarted,
            qr.key!,
            phone,
            (client) => client.machine.watch().first,
            at: network,
          );
        });

        test(
          'then the phone\'s machine.watch at the Mac\'s address on your network hears the machine again.',
          () {
            expect(first.kind, MachineEventKind.reading);
          },
        );
      });
    },
  );

  group(
    'Given the server on a Mac, and a phone paired with it, its machine.watch and its pairing.watch open at the Mac\'s address on your network,',
    () {
      late StartedServer server;
      late String network;
      late Future<void> ended;
      late List<PairingStand> stands;

      setUpAll(() async {
        network = await networkAddress();
        server = await startOnMac();
        (:stands, :ended) = await watchingPhone(server, network);
      });

      group('when you reset the pairing,', () {
        late bool taken;

        setUpAll(() async {
          await onApi(server, null, (client) => client.pairing.reset());
          await untilDone(ended, 'the phone\'s machine.watch to end');
          await server.untilSaid(closed);
          taken = await takesCalls(server, network);
        });

        test('then the phone hears it\'s unpaired before its streams end.', () {
          expect(stands, [PairingStand.paired, PairingStand.held]);
        });

        test(
          'then nothing takes a connection at the Mac\'s address on your network.',
          () {
            expect(taken, isFalse);
          },
        );
      });
    },
  );

  group(
    'Given the server on a Mac, your desktop app paired with it, and another program listening on its Wi-Fi port at the Mac\'s address on your network,',
    () {
      late StartedServer server;
      late String network;
      late String token;
      late ServerSocket other;

      setUp(() async {
        network = await networkAddress();
        server = await startOnMac();
        token = await server.appToken;
        other = await ServerSocket.bind(network, server.wifiPort!);
        addTearDown(other.close);
      });

      group('when Pair a phone opens,', () {
        late Object? failure;
        late bool answers;

        setUp(() async {
          failure = await failureOf(PairPanel.open(server, token).next);
          answers = await takesCalls(server, '127.0.0.1');
        });

        test(
          'then it hears that the port couldn\'t be opened, and no code.',
          () {
            expect(
              failure,
              isA<AgentException>().having(
                (error) => error.message,
                'message',
                'a phone can\'t reach this server on your network: '
                    'port ${server.wifiPort} couldn\'t be opened there',
              ),
            );
          },
        );

        test(
          'then 127.0.0.1 still takes a connection, where Anywhere passes its phones on.',
          () {
            expect(answers, isTrue);
          },
        );
      });

      test(
        'when Pair a phone opens, and opens again once that program has ended, '
        'then ruddr.identify answers at the Mac\'s address on your network, with the key of the code it shows.',
        () async {
          await failureOf(PairPanel.open(server, token).next);
          await other.close();
          final qr = await PairPanel.open(server, token).nextCode();
          final identified = await identifyAt(server, network, qr.key!);

          expect(identified, 'ruddr');
        },
      );
    },
  );

  group(
    'Given the server on a Mac, your desktop app paired with it, and Pair a phone open,',
    () {
      late StartedServer server;
      late String network;
      late String token;
      late PairPanel panel;
      late PairingQr qr;

      setUpAll(() async {
        network = await networkAddress();
        server = await startOnMac();
        token = await server.appToken;
        panel = PairPanel.open(server, token);
        qr = await panel.nextCode();
      });

      /// How [call] with [token], or none, fails at the Mac's address on
      /// your network, then at its 127.0.0.1.
      Future<List<Object?>> failures(
        Future<Object?> Function(Client client) call, {
        String? token,
      }) => failuresAt(
        [network, '127.0.0.1'],
        server,
        qr.key!,
        call,
        token: token,
      );

      test(
        'when a client with no token calls changes.list from the Mac itself, by its address on your network and by 127.0.0.1, '
        'then both are refused as unauthenticated.',
        () async {
          final failed = await failures((client) => client.changes.list());

          expect(failed, [
            isA<ServerpodClientUnauthorized>(),
            isA<ServerpodClientUnauthorized>(),
          ]);
        },
      );

      test(
        'when a client with no token opens machine.watch from the Mac itself, by its address on your network and by 127.0.0.1, '
        'then both are refused as unauthenticated.',
        () async {
          final failed = await failures(
            (client) => client.machine.watch().first,
          );

          expect(failed, [
            isA<ServerpodClientUnauthorized>(),
            isA<ServerpodClientUnauthorized>(),
          ]);
        },
      );

      test(
        'when a client with no token makes the open claim from the Mac itself, by its address on your network and by 127.0.0.1, '
        'then both are refused as never taken there.',
        () async {
          final failed = await failures(
            (client) => client.pairing.claim(DevicePlatform.macOS, null),
          );

          expect(failed, [
            isA<ServerpodClientForbidden>(),
            isA<ServerpodClientForbidden>(),
          ]);
        },
      );

      test(
        'when your app\'s token calls pairing.reset from the Mac itself, by its address on your network and by 127.0.0.1, '
        'then both are refused as never taken there.',
        () async {
          final failed = await failures(
            (client) => client.pairing.reset(),
            token: token,
          );

          expect(failed, [
            isA<ServerpodClientForbidden>(),
            isA<ServerpodClientForbidden>(),
          ]);
        },
      );

      test(
        'when your app\'s token calls ruddr.savings from the Mac itself, by its address on your network and by 127.0.0.1, '
        'then both are refused as never taken there.',
        () async {
          final failed = await failures(
            (client) => client.ruddr.savings(7),
            token: token,
          );

          expect(failed, [
            isA<ServerpodClientForbidden>(),
            isA<ServerpodClientForbidden>(),
          ]);
        },
      );
    },
  );

  group(
    'Given the server on a Mac, Pair a phone open, and ten wrong claims made on your network from 127.0.0.2, which ended the codes shown meanwhile,',
    () {
      late StartedServer server;
      late String network;
      late PairingQr qr;

      setUpAll(() async {
        network = await networkAddress();
        server = await startOnMac();
        qr = await claimWronglyTenTimes(
          server,
          PairPanel.open(server, await server.appToken),
          network,
          from: '127.0.0.2',
        );
      });

      group(
        'when 127.0.0.2 claims with the code shown now, then the Mac\'s own address does,',
        () {
          late Object? heldOff;
          late Object? other;

          setUpAll(() async {
            heldOff = await claimFailure(
              server,
              qr.key!,
              network,
              qr.code,
              from: '127.0.0.2',
            );
            other = await claimFailure(server, qr.key!, network, qr.code);
          });

          test('then 127.0.0.2 is held off, its code untried.', () {
            expect(heldOff, isHeldOff);
          });

          test(
            'then the other address pairs, as wrong claims count against the address they came from.',
            () {
              expect(other, isNull);
            },
          );
        },
      );
    },
  );

  group(
    'Given the server on a Linux PC, your desktop app paired with it, and no phone,',
    () {
      late StartedServer server;
      late String network;
      late String token;

      setUp(() async {
        network = await networkAddress();
        server = await startOnLinux();
        token = await server.appToken;
      });

      test(
        'when Pair a phone opens, and shows a code, and closes with no phone paired, '
        'then the PC\'s address on your network takes a connection while it\'s open alone, and 127.0.0.1 still does after.',
        () async {
          final before = await takesCalls(server, network);
          final panel = PairPanel.open(server, token);
          await panel.nextCode();
          final whileOpen = await takesCalls(server, network);
          await panel.close();
          await server.untilSaid(closed);
          final after = [
            await takesCalls(server, network),
            await takesCalls(server, '127.0.0.1'),
          ];

          expect(
            [before, whileOpen, after],
            [
              false,
              true,
              [false, true],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the server on a Linux PC, and a phone paired with it, its machine.watch and its pairing.watch open at the PC\'s address on your network,',
    () {
      late StartedServer server;
      late String network;
      late Future<void> ended;
      late List<PairingStand> stands;

      setUpAll(() async {
        network = await networkAddress();
        server = await startOnLinux();
        (:stands, :ended) = await watchingPhone(server, network);
      });

      group('when you reset the pairing,', () {
        late bool taken;

        setUpAll(() async {
          await onApi(server, null, (client) => client.pairing.reset());
          await untilDone(ended, 'the phone\'s machine.watch to end');
          await server.untilSaid(closed);
          taken = await takesCalls(server, network);
        });

        test('then the phone hears it\'s unpaired before its streams end.', () {
          expect(stands, [PairingStand.paired, PairingStand.held]);
        });

        test(
          'then nothing takes a connection at the PC\'s address on your network.',
          () {
            expect(taken, isFalse);
          },
        );
      });
    },
  );

  group(
    'Given the server on a Linux PC, and your desktop app paired with it,',
    () {
      late StartedServer server;
      late String network;
      late String token;

      setUpAll(() async {
        network = await networkAddress();
        server = await startOnLinux();
        token = await server.appToken;
      });

      group(
        'when Pair a phone opens, a phone pairs by its code at the PC\'s address on your network, the panel closes, and the server restarts,',
        () {
          late Map<String, List<String>> listening;
          late String identified;
          late MachineEvent heard;

          setUpAll(() async {
            listening = {'at first': await wifiAddresses(server)};
            final panel = PairPanel.open(server, token);
            final qr = await panel.nextCode();
            listening['the panel open'] = await wifiAddresses(server);
            identified = await identifyAt(server, network, qr.key!);
            final phone = await claimAt(server, network, qr);
            await panel.next();
            await panel.close();
            listening['the panel closed'] = await wifiAddresses(server);
            final restarted = await server.restarted();
            addTearDown(restarted.stop);
            await restarted.untilSaid(opened);
            listening['restarted'] = await wifiAddresses(restarted);
            pinStreams(restarted.wifiPort!, qr.key!);
            heard = await onWifi(
              restarted,
              qr.key!,
              phone,
              (client) => client.machine.watch().first,
              at: network,
            );
          });

          test(
            'then it listens on all the PC\'s addresses from the panel\'s opening on, and on 127.0.0.1 alone before.',
            () {
              expect(listening, {
                'at first': ['127.0.0.1'],
                'the panel open': ['0.0.0.0'],
                'the panel closed': ['0.0.0.0'],
                'restarted': ['0.0.0.0'],
              });
            },
          );

          test(
            'then ruddr.identify answered at the PC\'s address on your network, over https with the QR\'s key.',
            () {
              expect(identified, 'ruddr');
            },
          );

          test(
            'then the phone\'s machine.watch heard the machine there after the restart.',
            () {
              expect(heard.kind, MachineEventKind.reading);
            },
          );
        },
      );
    },
  );

  group(
    'Given the server on a Linux PC, your desktop app paired with it, and Pair a phone open,',
    () {
      late StartedServer server;
      late String network;
      late String token;
      late PairPanel panel;

      setUpAll(() async {
        network = await networkAddress();
        server = await startOnLinux();
        token = await server.appToken;
        panel = PairPanel.open(server, token);
        await server.untilSaid(opened);
      });

      group(
        'when the PC itself, by its address on your network and by 127.0.0.1, tries a call and a stream with no token, the open claim, and with your app\'s token pairing.reset and ruddr.savings, '
        'and then claims by the first with ten wrong codes from 127.0.0.2, before 127.0.0.2 and it claim with the right one,',
        () {
          late Map<String, Object?> failures;

          setUpAll(() async {
            final key = await keyServedOn(server.wifiPort!);

            /// How [call] fails at each, with [token] or none.
            Future<List<Object?>> failure(
              Future<Object?> Function(Client client) call, {
              String? token,
            }) => failuresAt(
              [network, '127.0.0.1'],
              server,
              key,
              call,
              token: token,
            );

            failures = {
              'a call': await failure((client) => client.changes.list()),
              'a stream': await failure(
                (client) => client.machine.watch().first,
              ),
              'the open claim': await failure(
                (client) => client.pairing.claim(DevicePlatform.linux, null),
              ),
              'a reset': await failure(
                (client) => client.pairing.reset(),
                token: token,
              ),
              'the savings': await failure(
                (client) => client.ruddr.savings(7),
                token: token,
              ),
            };
            final qr = await claimWronglyTenTimes(
              server,
              panel,
              network,
              from: '127.0.0.2',
            );
            failures['127.0.0.2\'s claim'] = await claimFailure(
              server,
              key,
              network,
              qr.code,
              from: '127.0.0.2',
            );
            failures['its own claim'] = await claimFailure(
              server,
              key,
              network,
              qr.code,
            );
          });

          test('then its own claim alone goes, and pairs.', () {
            expect(failures, {
              'a call': [
                isA<ServerpodClientUnauthorized>(),
                isA<ServerpodClientUnauthorized>(),
              ],
              'a stream': [
                isA<ServerpodClientUnauthorized>(),
                isA<ServerpodClientUnauthorized>(),
              ],
              'the open claim': [
                isA<ServerpodClientForbidden>(),
                isA<ServerpodClientForbidden>(),
              ],
              'a reset': [
                isA<ServerpodClientForbidden>(),
                isA<ServerpodClientForbidden>(),
              ],
              'the savings': [
                isA<ServerpodClientForbidden>(),
                isA<ServerpodClientForbidden>(),
              ],
              '127.0.0.2\'s claim': isHeldOff,
              'its own claim': isNull,
            });
          });
        },
      );
    },
  );

  group(
    'Given the server in WSL, and your desktop app paired with it,',
    () {
      late StartedServer server;
      late String token;

      setUpAll(() async {
        server = await startWithWifi(kernel: wslKernel);
        token = await server.appToken;
      });

      group(
        'when Pair a phone opens, a phone pairs by its code, the panel closes, the server restarts, and the pairing is reset,',
        () {
          late Map<String, List<String>> listening;

          setUpAll(() async {
            listening = {'at first': await wifiAddresses(server)};
            final panel = PairPanel.open(server, token);
            final qr = await panel.nextCode();
            listening['the panel open'] = await wifiAddresses(server);
            await claimAt(server, '127.0.0.1', qr);
            await panel.next();
            listening['a phone paired'] = await wifiAddresses(server);
            await panel.close();
            listening['the panel closed'] = await wifiAddresses(server);
            final restarted = await server.restarted();
            addTearDown(restarted.stop);
            await restarted.untilSaid(wifiListens);
            listening['restarted'] = await wifiAddresses(restarted);
            await onApi(restarted, null, (client) => client.pairing.reset());
            listening['reset'] = await wifiAddresses(restarted);
          });

          test('then it listens on 127.0.0.1 alone all along.', () {
            expect(listening, {
              'at first': ['127.0.0.1'],
              'the panel open': ['127.0.0.1'],
              'a phone paired': ['127.0.0.1'],
              'the panel closed': ['127.0.0.1'],
              'restarted': ['127.0.0.1'],
              'reset': ['127.0.0.1'],
            });
          });
        },
      );
    },
  );
}
