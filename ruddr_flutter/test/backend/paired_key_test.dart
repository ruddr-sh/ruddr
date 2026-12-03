import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';

import '../support/local_servers.dart';

void main() {
  late ClientApi api;
  late List<String?> carried;

  setUpAll(reachLoopback);

  setUp(() async {
    final [port] = await freePorts(1);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    addTearDown(() => server.close(force: true));
    api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
    addTearDown(api.client.close);
    carried = [];
    server.listen((request) async {
      if (request.uri.path == '/devices/register') {
        carried.add(request.headers.value(HttpHeaders.authorizationHeader));
      } else {
        request.response.statusCode = HttpStatus.notFound;
      }
      await request.drain<void>();
      await request.response.close();
    });
  });

  test('Given the app holding the token "t1", '
      'when it registers the Android phone "fcm-1", '
      'then the server receives "Bearer t1".', () async {
    api.pairedToken = 't1';

    await api.registerDevice(wire.DevicePlatform.android, 'fcm-1');

    expect(carried, ['Bearer t1']);
  });

  test('Given the app whose token is still loading from its keychain, '
      'when it registers the Android phone "fcm-1" and the token "t1" loads, '
      'then the server receives "Bearer t1".', () async {
    final loading = Completer<String?>();
    api.pairedTokenLoading = loading.future;

    final registering = api.registerDevice(
      wire.DevicePlatform.android,
      'fcm-1',
    );
    loading.complete('t1');
    await registering;

    expect(carried, ['Bearer t1']);
  });

  test('Given the app holding no token, '
      'when it registers the Android phone "fcm-1", '
      'then the server receives no authorization header.', () async {
    await api.registerDevice(wire.DevicePlatform.android, 'fcm-1');

    expect(carried, [null]);
  });

  test('Given the app holding "t1", '
      'when it forgets it and registers the Android phone "fcm-1", '
      'then the server receives no authorization header.', () async {
    api.pairedToken = 't1';

    api.pairedToken = null;
    await api.registerDevice(wire.DevicePlatform.android, 'fcm-1');

    expect(carried, [null]);
  });
}
