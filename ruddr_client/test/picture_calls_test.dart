import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/picture_calls.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import 'support/fake_servers.dart' show addTearDownOf;

/// The app's calls for a picture's bytes (S795), with a server from before
/// them, which knows neither, and over a connection that's cut or dead.
void main() {
  final gauge = Uint8List.fromList(List.generate(300000, (at) => at % 251));

  /// A server that hands each call to [answer] by its endpoint and method,
  /// and the calls of a device to it, which end after [silence] with none.
  Future<PictureCalls> callsTo(
    FutureOr<void> Function(String call, HttpRequest request) answer, {
    Duration silence = const Duration(seconds: 20),
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDownOf(server);
    server.listen((request) async {
      await answer(request.uri.path.substring(1), request);
    });
    final client = Client('http://127.0.0.1:${server.port}/');
    final calls = PictureCalls(() => client, silence: silence);
    addTearDown(() {
      calls.close();
      client.close();
    });
    return calls;
  }

  /// Answers [request] with [value], as Serverpod writes it.
  Future<void> says(HttpRequest request, Object? value) async {
    request.response.headers.contentType = ContentType.json;
    request.response.write(SerializationManager.encodeForProtocol(value));
    await request.response.close();
  }

  /// Refuses [request] with [error], as Serverpod writes it.
  Future<void> refuses(HttpRequest request, AgentException error) async {
    request.response.statusCode = HttpStatus.badRequest;
    request.response.write(Protocol().encodeWithType(error));
    await request.response.close();
  }

  group('Given a server from before S795,', () {
    late PictureCalls calls;
    late List<int> kept;

    setUp(() async {
      calls = await callsTo((call, request) async {
        final body = await utf8.decoder
            .bind(request)
            .join()
            .timeout(const Duration(seconds: 20));
        switch (call) {
          case 'drafts/putUp':
            final image = ChatImage.fromJson(
              (jsonDecode(body) as Map)['image'] as Map<String, dynamic>,
            );
            if (image.bytes.lengthInBytes == 0) {
              return refuses(
                request,
                AgentException(
                  kind: AgentErrorKind.invalid,
                  message: 'gauge.png is not a PNG, JPEG, GIF or WebP image',
                ),
              );
            }
            kept = Uint8List.sublistView(image.bytes);
            await says(request, '20261226T150000.000Z-${image.name}');
          case 'chat/image':
            await says(request, ByteData.sublistView(gauge));
          default:
            request.response.statusCode = HttpStatus.notFound;
            await request.response.close();
        }
      });
    });

    group('when the app puts gauge.png up,', () {
      late String id;

      setUp(() async {
        id = await calls.putUp('gauge.png', gauge);
      });

      test('then it goes by that server\'s own call, whole.', () {
        expect(kept, gauge);
      });

      test('then the app has the id that server gave it.', () {
        expect(id, '20261226T150000.000Z-gauge.png');
      });
    });

    test(
      'when the app reads a chat\'s picture 480 wide, '
      'then it has it whole, by that server\'s own call.',
      () async {
        final read = await calls.read(
          '20261111T150000.000Z-gauge.png',
          place: const PicturePlace.chat(17),
          width: 480,
        );

        expect([read.bytes, read.whole], [gauge, null]);
      },
    );
  });

  group(
    'Given a server from before S748, which keeps no picture of a draft,',
    () {
      late int heard;
      late PictureCalls calls;

      setUp(() async {
        heard = 0;
        calls = await callsTo((call, request) async {
          await _heard(request.forEach((some) => heard += some.length));
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        });
      });

      group('when the app puts gauge.png up,', () {
        late Object end;

        setUp(() async {
          end = await calls
              .putUp('gauge.png', gauge)
              .then<Object>((id) => id, onError: (Object error) => error);
        });

        test('then the app is told it lacks the call.', () {
          expect('$end', 'ServerLacks: drafts.putUp');
        });

        test('then none of its 300,000 bytes went.', () {
          expect(heard, lessThan(1000));
        });
      });
    },
  );

  test(
    'Given a server that has 100,000 of gauge.png\'s 300,000 bytes, '
    'when the app puts it up, '
    'then the other 200,000 go, and no more.',
    () async {
      final sent = BytesBuilder();
      final calls = await callsTo((call, request) async {
        if (call == 'pictureBytes/send') {
          await _heard(request.forEach(sent.add));
          await says(request, PictureUp(id: 'whole', got: gauge.length));
        } else {
          await _heard(request.drain<void>());
          await says(request, PictureUp(got: 100000));
        }
      });

      await calls.putUp('gauge.png', gauge);

      expect(sent.takeBytes(), Uint8List.sublistView(gauge, 100000));
    },
  );

  test(
    'Given gauge.png, whose key the app read already, '
    'when the app puts it up with that key, '
    'then the server is asked for it by that key, and its bytes go by it.',
    () async {
      final keys = <Object?>[];
      final calls = await callsTo((call, request) async {
        if (call == 'pictureBytes/send') {
          keys.add(request.uri.queryParameters['key']);
          await _heard(request.drain<void>());
          await says(request, PictureUp(id: 'whole', got: gauge.length));
        } else {
          final body = await utf8.decoder
              .bind(request)
              .join()
              .timeout(const Duration(seconds: 20));
          keys.add((jsonDecode(body) as Map)['key']);
          await says(request, PictureUp(got: 0));
        }
      });

      await calls.putUp('gauge.png', gauge, key: 'ab' * 10);

      expect(keys, ['ab' * 10, 'ab' * 10]);
    },
  );

  test(
    'Given a server whose connection is cut as gauge.png goes up, '
    'when the app puts it up, '
    'then it ends as a connection\'s end, to go on later.',
    () async {
      final calls = await callsTo((call, request) async {
        if (call == 'pictureBytes/send') {
          final socket = await request.response.detachSocket(
            writeHeaders: false,
          );
          socket.destroy();
        } else {
          await _heard(request.drain<void>());
          await says(request, PictureUp(got: 0));
        }
      });

      final end = await calls
          .putUp('gauge.png', gauge)
          .then<Object>((id) => id, onError: (Object error) => error);

      expect(end, isA<ServerpodClientNetworkException>());
    },
  );

  test(
    'Given a server that takes a picture\'s call and never answers, '
    'when the app reads one, and hears nothing for as long as it waits, '
    'then it ends as a connection\'s end.',
    () async {
      final calls = await callsTo(
        (_, _) {},
        silence: const Duration(milliseconds: 200),
      );

      final end = await calls
          .read(
            '20261226T150000.000Z-gauge.png',
            place: const PicturePlace.boxes(),
          )
          .then<Object>((read) => read, onError: (Object error) => error);

      expect(end, isA<ServerpodClientNetworkException>());
    },
  );
}

/// [body], a call's to a stand-in, heard to its end.
Future<void> _heard(Future<void> body) =>
    body.timeout(const Duration(seconds: 20));
