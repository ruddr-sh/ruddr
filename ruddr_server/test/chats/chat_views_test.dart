import 'dart:io';

import 'package:ruddr_server/src/chats/chat_views.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// The devices' views kept across a restart (A170, S614): what the next
/// start fills the chats for is what this one filled them for, the last
/// view of each kind of device, and none from before every app was unpaired.
void main() {
  /// A desktop's view, [height] high.
  ChatView desktop({required double height}) => ChatView(
    form: 'desktop',
    height: height,
    textWidth: 700,
    lineHeight: 20,
    glyphWidth: 7,
    bubbleExtra: 40,
    rowHeight: 25,
    cardHeight: 50,
  );

  /// A phone's view, [height] high: every piece taller than the desktop's
  /// and its lines shorter.
  ChatView phone({required double height}) => ChatView(
    form: 'phone',
    height: height,
    textWidth: 340,
    lineHeight: 24,
    glyphWidth: 7,
    bubbleExtra: 46,
    rowHeight: 30,
    cardHeight: 60,
  );

  late String path;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('views.');
    addTearDown(() => folder.delete(recursive: true));
    path = '${folder.path}/views.json';
  });

  /// The views as a server started now reads them.
  ChatViews started() {
    final views = ChatViews(path: path);
    addTearDown(views.close);
    return views;
  }

  test(
    "Given a desktop's view 1080 high connected, "
    "when a phone's view 900 high, which the desktop's holds, connects, "
    "and the server starts again and a desktop's view 700 high connects, "
    "then a fill fills the phone's 900, its view kept though it moved nothing (S614).",
    () {
      final before = started()..heard(desktop(height: 1080));

      before.heard(phone(height: 900));
      final after = started()..heard(desktop(height: 700));

      expect(after.view?.height, 900);
    },
  );

  test(
    "Given a desktop's view 1080 high and a phone's 1200 high connected, "
    'when every app is unpaired, '
    "and the desktop connects again before the phone's stream closes, "
    "then a fill fills the desktop's 1080, the phone's view gone (S614).",
    () {
      final views = started()..heard(desktop(height: 1080));
      final phoneStream = views.heard(phone(height: 1200));

      views.unpaired();
      views.heard(desktop(height: 1080));
      views.left(phoneStream);

      expect(views.view?.height, 1080);
    },
  );

  test(
    "Given a desktop's view 1080 high and a phone's 1200 high connected, "
    'when every app is unpaired, and the server starts again, '
    "and the desktop's view connects, "
    "then a fill fills the desktop's 1080, no view from before kept (S614).",
    () {
      final before = started()
        ..heard(desktop(height: 1080))
        ..heard(phone(height: 1200));

      before.unpaired();
      final after = started()..heard(desktop(height: 1080));

      expect(after.view?.height, 1080);
    },
  );
}
