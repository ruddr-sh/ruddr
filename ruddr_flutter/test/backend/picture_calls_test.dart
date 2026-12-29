import 'dart:async';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/picture.dart';

import '../support/local_servers.dart';

// Where the app asks the server for a picture, and how large (A585), over
// HTTP as it goes: the client's calls that carry the bytes have their own
// tests (ruddr_client/test/picture_calls_test.dart).

void main() {
  late ClientApi api;
  late List<Map<String, String>> asked;

  setUpAll(reachLoopback);

  setUp(() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    asked = [];
    server.listen((request) {
      asked.add(request.uri.queryParameters);
      request.response
        ..headers.set('x-picture-size', '1200x900')
        ..add([1, 2, 3]);
      unawaited(request.response.close());
    });
  });

  group("Given the belt's photo, 1200 by 900, in a message of chat 7,", () {
    group('when its bubble reads it for 480 by 240,', () {
      late Picture read;

      setUp(() async {
        read = await api.readPicture(
          'belt.png',
          const InChat(ChatId(7)),
          room: (width: 480, height: 240),
        );
      });

      test('then the server is asked for it there, that large.', () {
        expect(asked, [
          {'id': 'belt.png', 'chat': '7', 'width': '480', 'height': '240'},
        ]);
      });

      test('then the app knows how large the whole one is.', () {
        expect(read.whole, const Size(1200, 900));
      });
    });
  });

  test(
    "Given the belt's photo in a note on page 3, in a project's note n9 and in a box, "
    'when each is read whole, '
    'then the server is asked for each where it is, with no size.',
    () async {
      await api.readPicture('belt.png', const OnPage(PageId(3)));
      await api.readPicture('belt.png', const InNote('n9'));
      await api.readPicture('belt.png', const InBoxes());

      expect(asked, [
        {'id': 'belt.png', 'page': '3'},
        {'id': 'belt.png', 'note': 'n9'},
        {'id': 'belt.png'},
      ]);
    },
  );
}
