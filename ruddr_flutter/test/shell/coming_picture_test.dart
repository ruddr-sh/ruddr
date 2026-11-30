import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import 'message_images_test.dart' show shotOf;

// A picture read from the server keeps its empty frame and fades in as its
// bytes come (L258; loading.md, *While it's on its way*), as every place
// that draws one does, through one piece (ComingPicture): a message's
// image, a decision's capture and a page's picture.

void main() {
  group(
    'Given Search whose first message, yours, carried a screenshot, the server holding its bytes on their way,',
    () {
      late FakeBackend backend;
      final screen = searchScreen();

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThreadWithShot},
          images: {(ChatState.search.id, ChatState.searchShotId): screen},
        )..holdImages(),
      );

      testWidgets(
        'when the chat opens, its bytes come and half a fade passes, '
        'then the screenshot is fading in, in a frame the size it stood at while they were on their way, which it keeps once it has come.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await showChat(tester, ChatState.search.id);
          final empty = (
            shown: shotOf(screen).evaluate().length,
            frame: tester.getSize(find.byType(MessageShot)),
          );

          backend.letImageCome();
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = opacityOf(tester, shotOf(screen));
          await tester.pump(motionLimit);

          expect(
            (
              shownEmpty: empty.shown,
              fading: midway > 0 && midway < 1,
              come: opacityOf(tester, shotOf(screen)),
              frame: tester.getSize(find.byType(MessageShot)),
            ),
            (shownEmpty: 0, fading: true, come: 1.0, frame: empty.frame),
          );
        },
      );
    },
  );
}
