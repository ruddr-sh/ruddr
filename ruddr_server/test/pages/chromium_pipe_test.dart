import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/held_programs.dart';
import '../support/tools_here.dart';
import 'support/picture_colours.dart';
import 'support/shots.dart';

/// The browser that draws a page's pictures answers its own server alone
/// (S958): by a pipe between the two, with no port that another account of
/// the computer could ask, and it ends with that pipe.
void main() {
  group(
    'Given a version yellow in the light and blue in the dark, with an image that is slow to come, '
    'when it is pictured,',
    () {
      late List<int> ports;
      late Uint8List? light;
      late Uint8List? dark;

      setUpAll(() async {
        final shots = await Shots.of({
          'v1/files/index.html':
              '${pageIn(light: 'yellow', dark: 'blue')}<img src="held:picture">',
        });
        final picture = shots.pictures.of(
          '${shots.folder}/v1',
          'index.html',
          dark: false,
        );
        await until(
          () => shots.asked.isNotEmpty,
          what: 'the page to wait for its image',
        );
        ports = portsOf(shots.browsers.single);
        shots.letGo('picture');
        light = await untilDone(picture, 'its light picture');
        dark = await shots.pictures.kept('${shots.folder}/v1', dark: true);
      });

      test('then its browser listened on no port meanwhile.', () {
        expect(ports, isEmpty);
      });

      test('then it has its picture in the light and in the dark.', () {
        expect((colourOf(light!), colourOf(dark!)), ('yellow', 'blue'));
      });
    },
    // Its open files are read from /proc.
    testOn: 'linux',
  );

  test(
    'Given a server drawing a page, '
    'when it is killed with no warning, '
    'then its browser ends too.',
    () async {
      final home = await Directory(
        Platform.environment['HOME']!,
      ).createTemp('ruddr-shots-test-');
      addTearDown(() => home.delete(recursive: true));
      final server = await Process.start(Platform.resolvedExecutable, [
        await heldProgram('test/pages/support/draws_until_killed.dart'),
        toolHere(Tool.chromium) ??
            (throw StateError('the pictures\' tests need Chromium')),
        home.path,
      ]);
      addTearDown(() => server.kill(ProcessSignal.sigkill));
      await untilDone(
        server.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .firstWhere((line) => line == 'drawing'),
        'its browser to open a tab',
      );
      final before = browsersIn(home.path);

      server.kill(ProcessSignal.sigkill);
      await until(
        () => browsersIn(home.path).isEmpty,
        what: 'the browser to end',
      );

      expect(before, hasLength(1));
    },
  );
}
