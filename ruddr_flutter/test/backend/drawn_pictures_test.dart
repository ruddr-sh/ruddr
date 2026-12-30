import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/device_pictures.dart';

// The small pictures the server draws, a page's and an artifact's: one shows
// again at once, as you scroll back to it, and all of them stay within the room
// the device's pictures have, the one shown longest ago going first (A729).

/// The server, which draws every page a picture of [size] bytes, and tells
/// which it was asked for ([asked]).
class _Draws {
  _Draws({required this.size});

  final int size;
  final asked = <String>[];

  Future<Uint8List?> draw(String page) async {
    asked.add(page);
    return Uint8List(size);
  }
}

/// Shows [page]'s picture as [pictures] has it or [server] draws it, until what
/// it returns is called.
Future<void Function()> _show(
  DevicePictures pictures,
  _Draws server,
  String page,
) async {
  final (:bytes, :left) = pictures.drawn(page, () => server.draw(page));
  await bytes;
  return left;
}

/// Shows it, and leaves it.
Future<void> _showAndLeave(
  DevicePictures pictures,
  _Draws server,
  String page,
) async => (await _show(pictures, server, page))();

void main() {
  group('Given a device with room for two pictures of 1 KB, '
      "and the quay's, the berth's and the tide's shown and left in turn,", () {
    late _Draws server;
    late DevicePictures pictures;

    setUp(() async {
      server = _Draws(size: 1024);
      pictures = DevicePictures(mostHeld: 2 * 1024);
      await _showAndLeave(pictures, server, 'quay');
      await _showAndLeave(pictures, server, 'berth');
      await _showAndLeave(pictures, server, 'tide');
      server.asked.clear();
    });

    test("when the quay's shows again, "
        'then the server is asked for it again (A729).', () async {
      await _show(pictures, server, 'quay');

      expect(server.asked, ['quay']);
    });

    test("when the berth's shows again, "
        'then it is there at once (A729).', () {
      final shown = pictures.drawn('berth', () => server.draw('berth'));

      expect(shown.bytes, isA<Uint8List>());
    });
  });

  test("Given a device with room for one picture of 1 KB, "
      "and the quay's on the screen while the berth's and the tide's were shown and left, "
      'when you scroll it away and back, '
      'then it is there at once (A729).', () async {
    final server = _Draws(size: 1024);
    final pictures = DevicePictures(mostHeld: 1024);
    final scrollsAway = await _show(pictures, server, 'quay');
    await _showAndLeave(pictures, server, 'berth');
    await _showAndLeave(pictures, server, 'tide');

    scrollsAway();
    final back = pictures.drawn('quay', () => server.draw('quay'));

    expect(back.bytes, isA<Uint8List>());
  });

  test("Given the quay's picture scrolled away before the server drew it, "
      'when it is drawn and you scroll back, '
      'then it is there at once (A729).', () async {
    final server = _Draws(size: 1024);
    final drawn = Completer<Uint8List?>();
    final pictures = DevicePictures();
    final (:bytes, :left) = pictures.drawn('quay', () => drawn.future);
    left();

    drawn.complete(Uint8List(1024));
    await bytes;
    final back = pictures.drawn('quay', () => server.draw('quay'));

    expect(back.bytes, isA<Uint8List>());
  });

  test("Given a device with room for one picture of 1 KB, "
      "and the quay's shown and left, "
      'when you put a picture of your own of 1 KB in a box, '
      "then the server is asked for the quay's again (A729).", () async {
    final server = _Draws(size: 1024);
    final pictures = DevicePictures(mostHeld: 1024);
    await _showAndLeave(pictures, server, 'quay');
    server.asked.clear();

    pictures.keep('belt', (bytes: Uint8List(1024), whole: null));
    await _show(pictures, server, 'quay');

    expect(server.asked, ['quay']);
  });

  test("Given the quay's picture on the screen as the device's pairing ended, "
      'when it leaves the screen and another server draws its own quay, '
      'then that one is asked for it (A729).', () async {
    final pictures = DevicePictures();
    final leaves = await _show(pictures, _Draws(size: 1024), 'quay');
    pictures.forget();
    final another = _Draws(size: 1024);

    leaves();
    await _show(pictures, another, 'quay');

    expect(another.asked, ['quay']);
  });
}
