import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart'
    show machineProvider;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/local_servers.dart' show reachLoopback;
import '../support/pc_tls.dart' show testPcKey;

/// Where the phone's web views reach its PC's localhost links (S375; SPEC
/// §14: the proxy at 8743 listens on the tailnet alone; the coordinator's
/// ruling on A314, round 4): through the tailnet's way in only, never
/// through whichever way the phone's calls use now.
void main() {
  setUp(reachLoopback);

  /// The app on a phone whose calls and PC go by [ways], its build naming
  /// [built], its server's readings naming its proxy at [proxyPort], as
  /// main.dart wires it; once those readings are in.
  Future<ProviderContainer> phoneApp(
    PhoneWays ways, {
    required Uri? built,
    required int proxyPort,
  }) async {
    final app = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(
          FakeBackend(machine: Machine(proxyPort: proxyPort)),
        ),
        localhostHostProvider.overrideWith(
          (ref) => localhostHostOf(ref, kept: ways.kept, built: built),
        ),
      ],
    );
    addTearDown(app.dispose);
    final proxied = app.listen(localhostProxyProvider, (_, _) {});
    addTearDown(proxied.close);
    await app.read(machineProvider.future);
    return app;
  }

  group("Given the phone paired on the Wi-Fi with Studio-PC, at its Wi-Fi's 192.168.1.23 and its tailnet's 100.101.102.103, its calls going over the Wi-Fi, "
      'and its server reading its localhost proxy at 8743,', () {
    late PhoneWays ways;
    late ProviderContainer app;

    setUp(() async {
      ways = await PhoneWays.start(keep: MemoryTokens(), built: null);
      ways.paired(
        const PairedPc(
          addresses: ['192.168.1.23', '100.101.102.103'],
          port: 8744,
          key: testPcKey,
          name: 'Studio-PC',
        ),
        address: Uri.parse('https://192.168.1.23:8744/'),
      );
      app = await phoneApp(ways, built: null, proxyPort: 8743);
    });

    test(
      'when its web views ask where localhost is, '
      "then they go to the tailnet's 100.101.102.103:8743, not the Wi-Fi's.",
      () {
        final proxy = app.read(localhostProxyProvider).value;

        expect(proxy, (host: '100.101.102.103', port: 8743));
      },
    );

    test(
      'when its calls move to the tailnet, '
      "then its web views still send localhost to the tailnet's 100.101.102.103:8743.",
      () {
        ways.server.foundAt(Uri.parse('https://100.101.102.103:8744/'));
        final proxy = app.read(localhostProxyProvider).value;

        expect(proxy, (host: '100.101.102.103', port: 8743));
      },
    );

    test(
      "when it pairs again with Office-PC, whose tailnet's way in is 100.64.0.7, "
      "then its web views send localhost to Office-PC's 100.64.0.7:8743.",
      () {
        ways.paired(
          const PairedPc(
            addresses: ['192.168.1.40', '100.64.0.7'],
            port: 8744,
            key: testPcKey,
            name: 'Office-PC',
          ),
          address: Uri.parse('https://192.168.1.40:8744/'),
        );
        final proxy = app.read(localhostProxyProvider).value;

        expect(proxy, (host: '100.64.0.7', port: 8743));
      },
    );
  });

  test(
    "Given the phone paired on the Wi-Fi with Studio-PC, at its Wi-Fi's 192.168.1.23 alone, "
    'and its server reading its localhost proxy at 8743, '
    'when its web views ask where localhost is, '
    'then they go to a host that never answers, its localhost links out of reach, as when the tailnet is down.',
    () async {
      final ways = await PhoneWays.start(keep: MemoryTokens(), built: null);
      ways.paired(
        const PairedPc(
          addresses: ['192.168.1.23'],
          port: 8744,
          key: testPcKey,
          name: 'Studio-PC',
        ),
        address: Uri.parse('https://192.168.1.23:8744/'),
      );
      final app = await phoneApp(ways, built: null, proxyPort: 8743);

      final proxy = app.read(localhostProxyProvider).value;

      expect(proxy, (host: noTailnetHost, port: 8743));
    },
  );

  test(
    'Given a phone paired before A314, keeping the token "phone-token" and no PC, its build naming its server at pc.tailnet.ts.net, '
    'and its server reading its localhost proxy at 8743, '
    'when its web views ask where localhost is, '
    "then they go to the build's pc.tailnet.ts.net:8743.",
    () async {
      final ways = await PhoneWays.start(
        keep: MemoryTokens('phone-token'),
        built: null,
      );
      final app = await phoneApp(
        ways,
        built: Uri.parse('http://pc.tailnet.ts.net:8740/'),
        proxyPort: 8743,
      );

      final proxy = app.read(localhostProxyProvider).value;

      expect(proxy, (host: 'pc.tailnet.ts.net', port: 8743));
    },
  );
}
