import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:serverpod_client/serverpod_client.dart'
    show SerializationManager;

import '../support/anywhere_ways.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/keychains.dart';
import '../support/local_servers.dart';
import '../support/pc_tls.dart';

/// A push behind the app reads its call's words from the PC the phone
/// paired with on the Wi-Fi (A309; SPEC §24): at the first of its ways in
/// that answers, over the push isolate's own https, which takes that PC's
/// key alone. The PC is a server on a scratch loopback port, over https
/// with a certificate made for these tests.
/// Search's decision's call as the server sends it.
Object? searchDecisionSent(Map<String, Object?> _) => jsonDecode(
  SerializationManager.encode(
    wire.CallView(
      id: 42,
      type: wire.CallType.decision,
      chatId: ChatState.search.id.value,
      decisionId: DecisionsPage.search.id.value,
      at: CallsPage.at,
      chatName: 'Search',
      avatarSeed: 'search',
      title: 'Search: empty state',
    ),
  ),
);

void main() {
  // The push handler makes its https its isolate's own: each test puts
  // back the one before.
  setUp(reachLoopback);

  test(
    "Given the test PC over https holding Search's decision's call, answering at its tailnet's way in, 127.0.0.1, and not at its Wi-Fi's, 127.0.0.2, and the phone keeping both with its key, the Wi-Fi's first, "
    "when a push behind the app reads the call's words, "
    'then they are its chat and kind over its title.',
    () async {
      final [port, nowhere] = await freePorts(2);
      await fakeRuddr(
        port,
        secure: testPcSecurity(),
        calls: {'/calls/read': searchDecisionSent},
      );
      final keep = MemoryTokens(
        'phone-token',
        PairedPc(
          addresses: const ['127.0.0.2', '127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        ),
      );

      final api = await apiBehind(
        keep: keep,
        built: Uri.parse('http://127.0.0.1:$nowhere/'),
      );
      addTearDown(() => api.client.close());
      final call = await readCallBehind(
        CallsPage.searchDecision.item,
        api: api,
        keep: keep,
      );
      final words = pushedWords(CallsPage.searchDecision.item, call);

      expect(words, (title: 'Search · Decision', body: 'Search: empty state'));
    },
  );

  test(
    "Given a build that names no server, and the test PC over https at 127.0.0.1 holding Search's decision's call, the phone keeping it with its key, "
    "when a push behind the app reads the call's words, "
    'then they are its chat and kind over its title.',
    () async {
      final [port] = await freePorts(1);
      await fakeRuddr(
        port,
        secure: testPcSecurity(),
        calls: {'/calls/read': searchDecisionSent},
      );
      final keep = MemoryTokens(
        'phone-token',
        PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        ),
      );

      final api = await apiBehind(keep: keep, built: null);
      addTearDown(() => api.client.close());
      final call = await readCallBehind(
        CallsPage.searchDecision.item,
        api: api,
        keep: keep,
      );
      final words = pushedWords(CallsPage.searchDecision.item, call);

      expect(words, (title: 'Search · Decision', body: 'Search: empty state'));
    },
  );

  test(
    'Given a build that names no server, and the phone keeping the test PC at 127.0.0.1, whose token a reset forgot, the PC giving "new-token" for the code C1, '
    'when its push brings the code C1 behind the app, '
    'then the phone keeps "new-token" with the test PC.',
    () async {
      final [port] = await freePorts(1);
      await fakeRuddr(
        port,
        secure: testPcSecurity(),
        calls: {
          '/pairing/claimWithKeys': (arguments) => arguments['code'] == 'C1'
              ? wire.PairingToken(token: 'new-token').toJson()
              : null,
        },
      );
      final pc = PairedPc(
        addresses: const ['127.0.0.1'],
        port: port,
        key: testPcKey,
        name: 'Studio-PC',
      );
      final keep = MemoryTokens('old-token', pc);
      await keep.clear();

      final api = await apiBehind(keep: keep, built: null);
      addTearDown(() => api.client.close());
      await pairBehind('C1', api: api, keep: keep);

      expect((await keep.read(), keep.pc), ('new-token', pc));
    },
  );

  test(
    "Given an iPhone's build that names no server, and the phone keeping the test PC at 127.0.0.1, whose token a reset forgot, "
    'when its push brings the code C1 behind the app, '
    'then its claim names the phone an iPhone, as its platform is (S548).',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final [port] = await freePorts(1);
      final claimed = <Object?>[];
      await fakeRuddr(
        port,
        secure: testPcSecurity(),
        calls: {
          '/pairing/claimWithKeys': (arguments) {
            claimed.add(arguments['platform']);
            return wire.PairingToken(token: 'new-token').toJson();
          },
        },
      );
      final keep = MemoryTokens(
        'old-token',
        PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        ),
      );
      await keep.clear();

      final api = await apiBehind(keep: keep, built: null);
      addTearDown(() => api.client.close());
      await pairBehind('C1', api: api, keep: keep);

      expect(claimed, [wire.DevicePlatform.iOS.toJson()]);
    },
  );

  test(
    "Given a build that names no server, the phone keeping the test PC at 127.0.0.1, whose token a reset forgot, and its key, RFC 8032's second, whose EndpointId is PUAXw-hD…, "
    'when its push brings the code C1 behind the app, '
    "then its claim names the phone's EndpointId (A331).",
    () async {
      final [port] = await freePorts(1);
      final named = <Object?>[];
      await fakeRuddr(
        port,
        secure: testPcSecurity(),
        calls: {
          '/pairing/claimWithKeys': (arguments) {
            named.add(arguments['endpointId']);
            return wire.PairingToken(token: 'new-token').toJson();
          },
        },
      );
      final keep = MemoryTokens(
        'old-token',
        PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        ),
        await phoneKeyOf(
          '4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb',
        ),
      );
      await keep.clear();

      final api = await apiBehind(keep: keep, built: null);
      addTearDown(() => api.client.close());
      await pairBehind('C1', api: api, keep: keep);

      expect(named, ['PUAXw-hDiVqStwqnTRt-vJyYLM8uxJaMwM1V8Sr0Zgw']);
    },
  );

  test(
    "Given the test PC over https at 127.0.0.1 holding Search's decision's call, and the phone keeping it with another key, "
    "when a push behind the app reads the call's words, "
    'then they are its kind alone.',
    () async {
      final [port, nowhere] = await freePorts(2);
      await fakeRuddr(
        port,
        secure: testPcSecurity(),
        calls: {'/calls/read': searchDecisionSent},
      );
      final keep = MemoryTokens(
        'phone-token',
        PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: otherPcKey,
          name: 'Studio-PC',
        ),
      );

      final api = await apiBehind(
        keep: keep,
        built: Uri.parse('http://127.0.0.1:$nowhere/'),
      );
      addTearDown(() => api.client.close());
      final call = await readCallBehind(
        CallsPage.searchDecision.item,
        api: api,
        keep: keep,
      );
      final words = pushedWords(CallsPage.searchDecision.item, call);

      expect(words, (title: 'Decision', body: null));
    },
  );

  test(
    "Given the phone keeping the PC Studio-PC, answering at its one way in, which never answers a pairing's claim, "
    "when a push's code pairs the phone behind the app, within a second, "
    "then it ends long before the claim's own wait would, the phone keeping no token.",
    () async {
      final [port] = await freePorts(1);
      await fakeRuddr(
        port,
        secure: testPcSecurity(),
        calls: {'/pairing/claimWithKeys': (_) => Completer<Object?>().future},
      );
      final keep = MemoryTokens(
        null,
        PairedPc(
          addresses: const ['127.0.0.1'],
          port: port,
          key: testPcKey,
          name: 'Studio-PC',
        ),
      );

      await withServerBehind(
        (api) => pairBehind('KTF4QX', api: api, keep: keep),
        keep: keep,
        built: () => null,
        anywhere: StandInAnywhere(behind: port, reaches: false),
        within: const Duration(seconds: 1),
      ).timeout(_wellBeforeTheClaimsWait);

      expect(await keep.read(), isNull);
    },
  );
}

/// Well before a claim's own wait ends, Serverpod's client's 20 s.
const _wellBeforeTheClaimsWait = Duration(seconds: 5);
