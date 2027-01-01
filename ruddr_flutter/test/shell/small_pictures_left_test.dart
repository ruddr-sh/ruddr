import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show PagePicture;
import 'package:ruddr_flutter/src/theme/theme.dart';

import '../support/fixtures.dart' show Projects;
import '../support/gone.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/pixels.dart';

// A page's small picture you scrolled away, as the window draws it: held within
// the room this device's pictures have, and nowhere else, Flutter's cache of
// decoded pictures among them; and drawn in its first frame as you scroll back
// (A729).

/// The server, which draws each page asked for a picture of its own, that the
/// device's pictures alone hold, in room for [mostHeld] bytes of them.
class _Draws extends FakeBackend {
  _Draws({required int mostHeld}) {
    pictures = DevicePictures(mostHeld: mostHeld);
  }

  /// The picture it drew last of each page, for as long as anything holds it.
  final drawn = <PageId, WeakReference<Object>>{};

  @override
  Future<Uint8List?> agentPagePicture(
    PageId id,
    int version, {
    required bool dark,
  }) async {
    final picture = _picture();
    drawn[id] = WeakReference(picture);
    return picture;
  }
}

/// A small picture, drawn anew.
Uint8List _picture() => Pixels(32, 20).png;

final _quay = _pageOn('quay', id: const PageId(71));
final _berth = _pageOn('berth', id: const PageId(72));

/// A page on [topic], in kestrel.
AgentPage _pageOn(String topic, {required PageId id}) => AgentPage(
  id: id,
  project: Projects.kestrel.id,
  topic: topic,
  chat: PagesPage.chat.id,
  file: 'index.html',
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14),
);

/// Shows the pictures of [pages] alone, as [server] draws them.
Future<void> _shows(
  WidgetTester tester,
  _Draws server,
  List<AgentPage> pages,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [backendProvider.overrideWithValue(server)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Column(
          children: [
            for (final page in pages)
              PagePicture(key: ValueKey(page.id), page: page, width: 160),
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => PaintingBinding.instance.imageCache.clear());

  testWidgets(
    "Given room for one small picture, and the quay's page's drawn on the screen, "
    "when it scrolls away and the berth's shows and scrolls away too, "
    "then nothing holds the quay's bytes, though Flutter has both decoded still (A729).",
    (tester) async {
      final server = _Draws(mostHeld: _picture().length);
      await _shows(tester, server, [_quay]);
      await tester.pump();
      await decodePictures(tester);

      await _shows(tester, server, [_berth]);
      await tester.pump();
      await decodePictures(tester);
      await _shows(tester, server, []);
      await tester.pumpAndSettle();
      await tester.runAsync(() => untilGone(server.drawn[_quay.id]!));

      expect(
        (
          held: server.drawn[_quay.id]!.target,
          decoded: PaintingBinding.instance.imageCache.currentSize,
        ),
        (held: null, decoded: 2),
      );
    },
  );

  testWidgets(
    "Given the quay's page's picture drawn on the screen and scrolled away, "
    'when you scroll back to it, '
    'then it is drawn in its first frame (A729).',
    (tester) async {
      final server = _Draws(mostHeld: _picture().length);
      await _shows(tester, server, [_quay]);
      await tester.pump();
      await decodePictures(tester);
      await _shows(tester, server, []);
      await tester.pumpAndSettle();

      await _shows(tester, server, [_quay]);

      expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    },
  );
}
