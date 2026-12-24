import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../server_start_test.dart' show StartedServer;
import 'wifi_clients.dart';

// Phones paired with a compiled server, and your desktop's list of them,
// for the tests that unpair one (S574).

/// The phones [server] lists for your desktop's app, whose token is
/// [desktop].
Future<List<PairedPhone>> phonesOn(StartedServer server, String desktop) =>
    onApi(
      server,
      desktop,
      (client) async => (await client.pairing.phones().first).phones!,
    );

/// Unpairs the phone paired last as [model] on [server], as your desktop's
/// app, whose token is [desktop], does from the list.
Future<void> unpairOnDesktop(
  StartedServer server,
  String desktop,
  String model,
) async {
  final phone = (await phonesOn(
    server,
    desktop,
  )).lastWhere((phone) => phone.model == model);
  await onApi(server, desktop, (client) => client.pairing.unpair(phone.id));
}

/// Unpairs every phone [server] lists, as your desktop's app, whose token is
/// [desktop], does: none is paired from then on.
Future<void> unpairEvery(StartedServer server, String desktop) async {
  for (final phone in await phonesOn(server, desktop)) {
    await onApi(server, desktop, (client) => client.pairing.unpair(phone.id));
  }
}

/// A stream an app holds open until the test ends: whether it ended
/// ([hasEnded]), and its end ([ended]).
final class HeldStream {
  HeldStream._();

  final _ended = Completer<void>();

  Future<void> get ended => _ended.future;
  bool get hasEnded => _ended.isCompleted;

  /// Opens [stream], once it told [what] first.
  static Future<HeldStream> open(Stream<Object?> stream, String what) async {
    final held = HeldStream._();
    final heard = Completer<void>();
    stream.listen(
      (_) {
        if (!heard.isCompleted) heard.complete();
      },
      onError: (Object _) {},
      onDone: held._ended.complete,
    );
    await untilDone(heard.future, what);
    return held;
  }
}

/// Pairs a phone, a [model], with [server] on the Wi-Fi, whose listener's
/// key is [key], by a code your app made, naming [endpointId], when it has
/// one; it stays away, no stream of it open. Its token.
Future<String> pairAway(
  StartedServer server,
  String key, {
  required String model,
  String? endpointId,
  String at = '127.0.0.1',
}) async {
  final qr = await onApi(
    server,
    await server.appToken,
    (client) => client.pairing.code(),
  );
  // At 127.0.0.1, as through Anywhere: with no phone paired and no panel
  // open, your network isn't let in yet (S573).
  final claimed = await onWifi(
    server,
    key,
    null,
    (client) => client.pairing.claimWithKeys(
      model == 'iPhone' ? DevicePlatform.iOS : DevicePlatform.android,
      qr.code,
      endpointId: endpointId,
      model: model,
    ),
  );
  if (at != '127.0.0.1') {
    await server.untilSaid('wifi: your network reaches this server on port');
  }
  return claimed.token;
}

/// A phone paired and connected on the Wi-Fi, its pairing.watch and its
/// machine.watch open until the test ends ([machine]).
final class WatchingPhone {
  WatchingPhone._(this.token, this.app, this.client);

  final String token;

  /// Its paired app's id, which your desktop unpairs it by.
  final int app;

  /// Its client, carrying its token.
  final Client client;

  /// How it stands, as it hears it, in order.
  final stands = <PairingStand>[];

  late final HeldStream machine;

  /// Pairs one, a [model], with [server], whose listener's key is [key], and
  /// opens its watches at the machine's address [at], once both told it
  /// something.
  static Future<WatchingPhone> pair(
    StartedServer server,
    String key, {
    required String model,
    String at = '127.0.0.1',
  }) async {
    final token = await pairAway(server, key, model: model, at: at);
    final listed = await phonesOn(server, await server.appToken);
    final phone = WatchingPhone._(
      token,
      listed.last.id,
      await wifiClient(server.wifiPort!, key, token: token, at: at),
    );
    addTearDown(phone.client.close);
    phone.client.pairing
        .watch(null, model: model)
        .listen(
          (state) => phone.stands.add(state.stand),
          onError: (Object _) {},
        );
    phone.machine = await HeldStream.open(
      phone.client.machine.watch(),
      'the machine\'s first reading',
    );
    await until(
      () => phone.stands.isNotEmpty,
      what: 'the phone to hear how it stands',
    );
    return phone;
  }
}
