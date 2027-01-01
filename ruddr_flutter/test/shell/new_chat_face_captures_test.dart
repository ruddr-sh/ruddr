import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../phone/new_chat_face_test.dart' show openNewChatDrawing;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import '../support/threads.dart' show restOn;
import 'new_chat_face_test.dart' show headerFace, openNewChat;

// Captures of another face for a new chat (A177), for the coordinator:
// design page 40, the polish page's 6, at rest, on hover and after a click
// on the desktop, its drawing the top 300 px of the window, and the new
// chat on the phone, each from the page's seeds, a7kq then a2wz.

void main() {
  group(
    'Given Search open, and a new chat opened with +, its face drawn from the seed "a7kq", then "a2wz", in the light theme,',
    () {
      testWidgets('when the window is captured, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        setDesktopDrawingSize(tester);
        await openNewChat(
          tester,
          FakeBackend(chats: ChatState.atRest),
          seeds: ['a7kq', 'a2wz'],
        );

        final size = await captureWindow(tester, 'face.rest.light');

        expect(size, desktopDrawing);
      });

      testWidgets(
        'when the pointer rests on its avatar and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          setDesktopDrawingSize(tester);
          await openNewChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
            seeds: ['a7kq', 'a2wz'],
          );
          await restOn(tester, headerFace);

          final size = await captureWindow(tester, 'face.hover.light');

          expect(size, desktopDrawing);
        },
      );

      testWidgets('when its avatar is clicked and the window is captured, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        setDesktopDrawingSize(tester);
        await openNewChat(
          tester,
          FakeBackend(chats: ChatState.atRest),
          seeds: ['a7kq', 'a2wz'],
        );
        await tester.tap(headerFace);
        await settle(tester);

        final size = await captureWindow(tester, 'face.spun.light');

        expect(size, desktopDrawing);
      });
    },
  );

  testWidgets(
    'Given Home on the phone, faces drawn from the seed "a7kq", then "a2wz", in the light theme, '
    'when + opens a new chat and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openNewChatDrawing(tester, seeds: ['a7kq', 'a2wz']);

      final size = await captureWindow(tester, 'face.phone.light');

      expect(size, phoneDrawing);
    },
  );
}
