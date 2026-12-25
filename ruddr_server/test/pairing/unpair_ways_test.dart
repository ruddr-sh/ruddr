@Timeout(Duration(minutes: 6))
library;

import 'dart:io' show InternetAddressType;

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer, nonLoopbackAddresses;
import '../support/proxy_stand_in.dart';
import 'support/unpaired_phones.dart';
import 'support/wifi_clients.dart';

/// Unpairing a phone, over the ways it comes in (S574; phone.md, On your own
/// Wi-Fi; unpair/p1 B): the compiled server with its Wi-Fi listener on a free
/// port, your desktop app paired with it on its API's port, and phones paired
/// through the listener by your app's codes. Anywhere's own are in
/// unpair_anywhere_test.dart.
void main() {
  group('Given the server, your desktop app paired with it,', () {
    late StartedServer server;
    late String desktop;
    late String key;

    setUpAll(() async {
      server = await startWithWifi();
      desktop = await server.appToken;
      key = await keyServedOn(server.wifiPort!);
    });

    // Each test's own phones alone.
    setUp(() => unpairEvery(server, desktop));

    group(
      'and a Pixel 9 and an iPhone paired, each connected on the Wi-Fi,',
      () {
        late WatchingPhone pixel;
        late WatchingPhone iPhone;

        setUp(() async {
          pixel = await WatchingPhone.pair(server, key, model: 'Pixel 9');
          iPhone = await WatchingPhone.pair(server, key, model: 'iPhone');
        });

        group('when your desktop unpairs the Pixel 9,', () {
          late Object? refused;
          late Object? answered;
          late Object? desktopAnswered;
          late List<PairedPhone> listed;

          setUp(() async {
            await unpairOnDesktop(server, desktop, 'Pixel 9');
            await untilDone(
              pixel.machine.ended,
              'the Pixel 9\'s machine.watch to end',
            );
            refused = await failureOf(pixel.client.changes.list);
            answered = await failureOf(iPhone.client.changes.list);
            desktopAnswered = await failureOf(
              () => onApi(server, desktop, (client) => client.changes.list()),
            );
            listed = await phonesOn(server, desktop);
          });

          test(
            'then the Pixel 9 hears it\'s unpaired before its streams end.',
            () {
              expect(pixel.stands, [PairingStand.paired, PairingStand.held]);
            },
          );

          test('then its next call is refused as unauthenticated.', () {
            expect(refused, isA<ServerpodClientUnauthorized>());
          });

          test('then the iPhone and your desktop app are answered still.', () {
            expect([answered, desktopAnswered], [null, null]);
          });

          test('then the iPhone\'s streams go on.', () {
            expect(
              [iPhone.stands, iPhone.machine.hasEnded],
              [
                [PairingStand.paired],
                false,
              ],
            );
          });

          test('then your desktop lists the iPhone alone, here now.', () {
            expect(
              [for (final phone in listed) (phone.model, phone.here)],
              [('iPhone', true)],
            );
          });
        });

        group('when the Pixel 9 leaves, by its own call on the Wi-Fi,', () {
          late Object? left;
          late Object? refused;
          late Object? answered;

          setUp(() async {
            left = await failureOf(pixel.client.pairing.leave);
            await untilDone(
              pixel.machine.ended,
              'the Pixel 9\'s machine.watch to end',
            );
            refused = await failureOf(pixel.client.changes.list);
            answered = await failureOf(iPhone.client.changes.list);
          });

          test('then its call is answered.', () {
            expect(left, isNull);
          });

          test('then its next call is refused as unauthenticated.', () {
            expect(refused, isA<ServerpodClientUnauthorized>());
          });

          test('then the iPhone is answered still.', () {
            expect(answered, isNull);
          });
        });

        group(
          'when the Pixel 9 watches your account and asks for codes to pair another phone, the iPhone your account too, and your desktop unpairs the Pixel 9,',
          () {
            late HeldStream account;
            late HeldStream codes;
            late HeldStream iPhoneAccount;

            setUp(() async {
              account = await HeldStream.open(
                pixel.client.account.watch(),
                'the Pixel 9 to hear your account',
              );
              codes = await HeldStream.open(
                pixel.client.pairing.pairPhone(),
                'the Pixel 9\'s first code',
              );
              iPhoneAccount = await HeldStream.open(
                iPhone.client.account.watch(),
                'the iPhone to hear your account',
              );

              await unpairOnDesktop(server, desktop, 'Pixel 9');
              await untilDone(
                account.ended,
                'its watch of your account to end',
              );
              await untilDone(codes.ended, 'its codes to end');
            });

            test(
              'then the Pixel 9\'s have ended, and the iPhone\'s goes on.',
              () {
                expect(
                  [account.hasEnded, codes.hasEnded, iPhoneAccount.hasEnded],
                  [true, true, false],
                );
              },
            );
          },
        );

        group(
          'when the Pixel 9 asks for the list of your phones and to unpair the iPhone, on the Wi-Fi,',
          () {
            late List<Object?> refusals;
            late Object? answered;

            setUp(() async {
              refusals = [
                await failureOf(() => pixel.client.pairing.phones().first),
                await failureOf(() => pixel.client.pairing.unpair(iPhone.app)),
              ];
              answered = await failureOf(iPhone.client.changes.list);
            });

            test('then both are refused as never taken there.', () {
              expect(
                refusals,
                everyElement(isA<ServerpodClientForbidden>()),
              );
            });

            test('then the iPhone is answered still.', () {
              expect(answered, isNull);
            });
          },
        );

        test(
          'when the Pixel 9 asks to be paired in your desktop\'s place, on the Wi-Fi, then it is refused as never taken there (A537).',
          () async {
            final refusal = await failureOf(
              () => pixel.client.pairing.claimInstead(DevicePlatform.windows),
            );

            expect(refusal, isA<ServerpodClientForbidden>());
          },
        );

        group(
          'when the Pixel 9 asks for the list of your phones and to unpair the iPhone, on your tailnet,',
          () {
            late List<Object?> refusals;
            late Object? answered;

            setUp(() async {
              final tailnet = await onTailnet(server, pixel.token);
              refusals = [
                await failureOf(() => tailnet.pairing.phones().first),
                await failureOf(() => tailnet.pairing.unpair(iPhone.app)),
              ];
              answered = await failureOf(iPhone.client.changes.list);
            });

            test('then both are refused as your desktop\'s alone.', () {
              expect(
                refusals,
                everyElement(
                  isA<AgentException>().having(
                    (error) => (error.kind, error.message),
                    'its refusal',
                    (
                      AgentErrorKind.unauthorized,
                      'your phones are listed and unpaired on your desktop alone',
                    ),
                  ),
                ),
              );
            });

            test('then the iPhone is answered still.', () {
              expect(answered, isNull);
            });
          },
        );
      },
    );

    group(
      'and a Pixel 9 paired that is off, which your desktop unpaired meanwhile,',
      () {
        late String token;

        setUp(() async {
          token = await pairAway(server, key, model: 'Pixel 9');
          await unpairOnDesktop(server, desktop, 'Pixel 9');
        });

        test(
          'when it comes back on the Wi-Fi, '
          'then its first call is refused as unauthenticated.',
          () async {
            final refused = await failureOf(
              () => onWifi(
                server,
                key,
                token,
                (client) => client.changes.list(),
              ),
            );

            expect(refused, isA<ServerpodClientUnauthorized>());
          },
        );

        test(
          'when it comes back on your tailnet, '
          'then its first call is refused as unauthenticated.',
          () async {
            final tailnet = await onTailnet(server, token);

            final refused = await failureOf(tailnet.changes.list);

            expect(refused, isA<ServerpodClientUnauthorized>());
          },
        );
      },
    );
  });

  group(
    'Given the server, your desktop app paired with it and listing your phones, and a Pixel 9 paired and connected on the Wi-Fi,',
    () {
      late StartedServer server;
      late HeldStream list;
      late WatchingPhone pixel;

      setUpAll(() async {
        server = await startWithWifi();
        final desktop = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(await server.appToken);
        addTearDown(desktop.close);
        final key = await keyServedOn(server.wifiPort!);
        pixel = await WatchingPhone.pair(server, key, model: 'Pixel 9');
        list = await HeldStream.open(
          desktop.pairing.phones(),
          'your desktop\'s first list',
        );
      });

      group('when every pairing is reset from this machine,', () {
        late String said;

        setUpAll(() async {
          said = await onApi(
            server,
            null,
            (client) => client.pairing.reset(),
          );
          await untilDone(list.ended, 'your desktop\'s list to end');
          await untilDone(
            pixel.machine.ended,
            'the Pixel 9\'s machine.watch to end',
          );
        });

        test(
          'then both were unpaired, your desktop\'s list ended with the Pixel 9\'s streams.',
          () {
            expect(
              [
                said.startsWith('reset · 2 paired apps unpaired'),
                list.hasEnded,
                pixel.machine.hasEnded,
              ],
              [true, true, true],
            );
          },
        );
      });
    },
  );

  group(
    'Given the server on a Linux PC, your desktop app paired with it, and your one phone paired and connected at the PC\'s address on your network,',
    () {
      late StartedServer server;
      late WatchingPhone phone;

      setUpAll(() async {
        server = await startWithWifi(kernel: linuxKernel);
        await server.appToken;
        final key = await keyServedOn(server.wifiPort!);
        phone = await WatchingPhone.pair(
          server,
          key,
          model: 'Pixel 9',
          at: await networkAddress(),
        );
      });

      group('when it leaves,', () {
        late Object? left;

        setUpAll(() async {
          left = await failureOf(phone.client.pairing.leave);
          await server.untilSaid(
            'wifi: your network reaches this server no more',
          );
        });

        test(
          'then its call is answered before your network is shut out.',
          () {
            expect(left, isNull);
          },
        );
      });
    },
  );

  group(
    'Given the server, your desktop app paired with it, and a Pixel 9 paired and connected,',
    () {
      late StartedServer server;
      late DateTime connected;

      setUpAll(() async {
        server = await startWithWifi();
        await server.appToken;
        final key = await keyServedOn(server.wifiPort!);
        await WatchingPhone.pair(server, key, model: 'Pixel 9');
        connected = DateTime.now().toUtc();
      });

      group('when the server restarts,', () {
        late PairedPhone phone;
        late DateTime restarted;

        setUpAll(() async {
          final desktop = await server.appToken;
          final again = await server.restarted();
          addTearDown(again.stop);
          restarted = DateTime.now().toUtc();
          phone = (await phonesOn(again, desktop)).single;
        });

        test(
          'then the Pixel 9 is listed by its model, last here as the server stopped.',
          () {
            expect(
              [
                phone.model,
                phone.here,
                phone.lastHereAt!.isAfter(connected),
                phone.lastHereAt!.isBefore(restarted),
              ],
              ['Pixel 9', false, true, true],
            );
          },
        );
      });
    },
  );
}

/// A client of [server] through its tailnet, as `tailscale serve` passes its
/// calls on, with [token], a paired app's, closed as the test ends.
Future<Client> onTailnet(StartedServer server, String token) async {
  final tailnet = await ProxyStandIn.tailscaleServe(server.port);
  addTearDown(tailnet.close);
  final client = Client('http://127.0.0.1:${tailnet.port}/')
    ..authKeyProvider = PairedKey(token);
  addTearDown(client.close);
  return client;
}

/// This machine's own IPv4 address on its network.
Future<String> networkAddress() async => (await nonLoopbackAddresses())
    .firstWhere((address) => address.type == InternetAddressType.IPv4)
    .address;
