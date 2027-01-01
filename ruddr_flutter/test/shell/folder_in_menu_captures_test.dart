import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'new_chat_test.dart' show chip, item, pathField;

// Captures of a new chat's Another folder… in its project's menu (L732):
// New project's field there, with the folders that complete the path typed.

/// Opens a new chat's project menu on a machine with [folders], chooses
/// Another folder…, and types [path] in it.
Future<void> _typeInMenu(
  WidgetTester tester,
  String path, {
  required Set<String> folders,
}) async {
  await pumpApp(
    tester,
    backend: FakeBackend(folders: folders),
    seeds: () => 'as56',
  );
  await tapPlus(tester);
  await settle(tester);
  await tester.tap(chip('No project'));
  await tester.pump();
  await settle(tester);
  await tester.tap(item('Another folder…'));
  await tester.pump();
  await settle(tester);
  await tester.enterText(pathField, path);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given a new chat's project menu on a machine with ~/code/kestrel and ~/code/kestrel_site, in the light theme, "
    'when ~/code/kes is typed in its Another folder… and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await _typeInMenu(
        tester,
        '~/code/kes',
        folders: {'~/code/kestrel', '~/code/kestrel_site'},
      );

      final size = await captureWindow(tester, 'folder-in-menu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new chat's project menu on a machine with ~/code/kestrel and ~/code/kestrel_site, in the dark theme, "
    'when ~/code/kes is typed in its Another folder… and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await _typeInMenu(
        tester,
        '~/code/kes',
        folders: {'~/code/kestrel', '~/code/kestrel_site'},
      );

      final size = await captureWindow(tester, 'folder-in-menu.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new chat's project menu on the phone, its PC with ~/code/kestrel and ~/code/kestrel_site, in the light theme, "
    'when ~/code/kes is typed in its Another folder… and the window captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await _typeInMenu(
        tester,
        '~/code/kes',
        folders: {'~/code/kestrel', '~/code/kestrel_site'},
      );

      final size = await captureWindow(tester, 'phone-folder-in-menu.light');

      expect(size, phoneDrawing);
    },
  );
}
