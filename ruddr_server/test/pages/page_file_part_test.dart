import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/pages/headless_chromium.dart';
import 'package:test/test.dart';

import '../chats/support/pictures_kept.dart' show photoOf;
import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/tools_here.dart';
import '../team/support/team_support.dart';

/// The bytes of [part], as text.
String textOf(PageFilePart part) => utf8.decode(
  part.bytes.buffer.asUint8List(
    part.bytes.offsetInBytes,
    part.bytes.lengthInBytes,
  ),
);

/// A part of a file a page's version keeps (L557): what a video in a page
/// is read by, so it plays on from where you click on its bar.
void main() {
  withServerpod('A part of a page\'s file', (sessionBuilder, _) {
    group(
      'Given release.md, which shows clip.mp4, "0123456789", beside it, opened as a page,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'release.md',
            '# The release\n\n![The clip](clip.mp4)\n',
          );
          await writeIn(repository, 'clip.mp4', '0123456789');
          await world.pages.open(
            coordinator.token,
            file: '$repository/release.md',
            topic: 'release',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          'when bytes 2 to 5 of v1\'s clip.mp4 are asked, '
          'then those come, of its ten.',
          () async {
            final part = await world.pages.filePart(
              pageId,
              1,
              'clip.mp4',
              (first: 2, last: 5),
            );

            expect((textOf(part!), part.size), ('2345', 10));
          },
        );

        test(
          'when the last bytes of the page v1 draws of release.md are asked, '
          'then there is no part of it, as it comes whole.',
          () async {
            final part = await world.pages.filePart(
              pageId,
              1,
              'release.md.html',
              (first: null, last: 3),
            );

            expect(part, isNull);
          },
        );

        test(
          'when a part of other.mp4, which v1 never kept, is asked, '
          'then it is refused.',
          () async {
            await expectLater(
              world.pages.filePart(
                pageId,
                1,
                'other.mp4',
                (first: 0, last: null),
              ),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'release v1 keeps no file other.mp4',
                ),
              ),
            );
          },
        );
      },
    );

    test(
      'Given a page that shows photo.jpg, 1,600 by 1,200, which its agent made, opened as v1, '
      'when the app reads v1\'s photo.jpg, '
      'then it comes whole, every byte as its agent wrote it (S795).',
      () async {
        final world = await DecisionWorld.start(sessionBuilder);
        final repository = await gitRepository(name: 'atlas');
        final coordinator = await world.coordinatorInRepository(repository);
        final photo = photoOf(1600, 1200);
        await File('$repository/photo.jpg').writeAsBytes(photo);
        await writeIn(repository, 'design.html', '<img src="photo.jpg">');
        await world.pages.open(
          coordinator.token,
          file: '$repository/design.html',
          topic: 'design',
        );
        final page = (await world.pageRowsOf(coordinator)).single;

        final read = await world.pages.file(page.id!, 1, 'photo.jpg');

        expect(Uint8List.sublistView(read), photo);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);

  group(
    'Given a page that holds a minute of sound, sent as the app sends a page\'s files, open in this machine\'s Chromium,',
    () {
      late ChromiumTab tab;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('page_sound');
        addTearDown(() => folder.delete(recursive: true));
        await File('${folder.path}/index.html').writeAsString(
          '<!doctype html><audio controls preload="metadata" src="minute.wav"></audio>',
        );
        await File(
          '${folder.path}/minute.wav',
        ).writeAsBytes(_silence(const Duration(minutes: 1)));
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          final name = request.uri.pathSegments.last;
          final file = File('${folder.path}/$name');
          if (await file.exists()) {
            await answerPageFile(
              request,
              name,
              whole: () async => file.openRead(),
              part: (range) => partOfFile(file, range),
            );
          } else {
            request.response.statusCode = HttpStatus.notFound;
          }
          await request.response.close();
        });
        final browser = await HeadlessChromium.launch(
          toolHere(Tool.chromium) ??
              (throw StateError('a page\'s sound needs Chromium')),
          home: Platform.environment['HOME']!,
        );
        addTearDown(browser.stop);
        tab = await browser.tab();
        await tab.open(
          Uri.parse('http://127.0.0.1:${server.port}/index.html'),
          dark: false,
        );
      });

      test(
        'when it is moved to its 40th second, '
        'then it stands there, on a bar a minute long.',
        () async {
          final at = await tab.evaluate('''(async () => {
            const sound = document.querySelector('audio');
            if (sound.readyState < 1) {
              await new Promise((had) => sound.onloadedmetadata = had);
            }
            const moved = new Promise((had) => sound.onseeked = had);
            sound.currentTime = 40;
            await moved;
            return [sound.currentTime, sound.duration];
          })()''');

          expect(at, [40, 60]);
        },
      );
    },
  );
}

/// [length] of silence as a WAV: one channel of 16 bits, 16,000 times a
/// second.
Uint8List _silence(Duration length) {
  const rate = 16000;
  final size = length.inSeconds * rate * 2;
  final header = ByteData(44)
    ..setUint32(4, 36 + size, Endian.little)
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(40, size, Endian.little);
  return Uint8List(44 + size)
    ..setAll(0, header.buffer.asUint8List())
    ..setAll(0, ascii.encode('RIFF'))
    ..setAll(8, ascii.encode('WAVEfmt '))
    ..setAll(36, ascii.encode('data'));
}
