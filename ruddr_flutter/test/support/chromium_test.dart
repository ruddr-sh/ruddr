import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'chromium.dart';

/// A stand-in for Chromium at [folder]/chromium, as [script], a shell's
/// lines; its path.
String standIn(Directory folder, String script) {
  final file = File('${folder.path}/chromium')
    ..writeAsStringSync('#!/bin/sh\n$script');
  Process.runSync('chmod', ['+x', file.path]);
  return file.path;
}

/// How [Chromium.start] waits for its Chromium (L547): for its DevTools'
/// address or its end, whichever comes, with no limit of its own.
void main() {
  late Directory folder;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('ruddr-chromium-start-');
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  test(
    'Given a Chromium that gives its DevTools\' address only after 40 s, as a cold machine\'s first one took past 30, '
    'when a test starts it, '
    'then it waits, and the page it shows answers (L547).',
    () async {
      final slow = standIn(folder, 'sleep 40\nexec chromium "\$@"\n');

      final chromium = await Chromium.start(pixelRatio: 1, program: slow);
      final page = await chromium.show('<p id="shown">shown</p>');
      final shown = await page.evaluate(
        "document.getElementById('shown').textContent",
      );

      expect(shown, 'shown');
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'Given a Chromium that says "No usable sandbox!" and ends before it gives an address, '
    'when a test starts it, '
    'then the start fails, saying it ended and its last words (L547).',
    () async {
      final ending = standIn(
        folder,
        'echo "starting" >&2\necho "No usable sandbox!" >&2\nexit 1\n',
      );

      final started = Chromium.start(pixelRatio: 1, program: ending);

      await expectLater(
        started,
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('ended with 1 before its DevTools listened'),
              endsWith('starting\nNo usable sandbox!'),
            ),
          ),
        ),
      );
    },
  );
}
