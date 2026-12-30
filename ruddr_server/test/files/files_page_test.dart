import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/content_types.dart';
import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pages/markdown_page.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';
import '../support/sessions.dart';

/// README.md as app's commit holds it: its heading and a paragraph.
const committed =
    '# Sled\n'
    '\n'
    'It slows down.\n';

/// README.md as it stands in app, changed since: its heading, another
/// paragraph, and sled.png, beside it, shown.
const readme =
    '# Sled\n'
    '\n'
    'It slows down on ice.\n'
    '\n'
    '![The sled](sled.png)\n';

/// A PNG's signature, as a picture starts.
const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

/// A picture one byte larger than Files reads as text
/// ([FilesService.mostBytes]): its signature, then the length of its
/// header, then nothing.
final picture = Uint8List(FilesService.mostBytes + 1)
  ..setAll(0, [...signature, 0x00, 0x00, 0x00, 0x0d]);

/// A Markdown file in Files opens as it reads (S433; docs.md, A Markdown
/// file in Files): the server draws a worktree's Markdown file as a page's
/// version draws its file, and gives what the page loads by a relative
/// address, as a picture beside it, from that worktree alone, typed by its
/// path as the app types a page's files.
void main() {
  withServerpod('Files\' page of a Markdown file', (sessionBuilder, endpoints) {
    group(
      'Given app, its commit on main holding README.md, "# Sled", "It slows down.", and lib/sled.dart, '
      'and README.md changed since in app to "# Sled", "It slows down on ice.", showing sled.png, '
      'and sled.png, a picture beside README.md, one byte larger than Files reads as text, '
      'and secret.png, a picture beside app, outside it, with out.png in app a link to it, '
      'and a chat started in app,',
      () {
        late FilesWorld world;
        late String app;
        late int projectId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository(name: 'app');
          await commitChanges(
            app,
            'docs: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'README.md': committed,
              'lib/sled.dart': 'void brake() {}\n',
            },
          );
          await File('$app/README.md').writeAsString(readme);
          await File('$app/sled.png').writeAsBytes(picture);
          final secret = '${Directory(app).parent.path}/secret.png';
          await File(secret).writeAsBytes(signature);
          await Link('$app/out.png').create(secret);
          projectId = world.projectOf(await world.chatIn(app));
        });

        group('when the app asks for README.md\'s page,', () {
          late String page;

          setUpAll(() async {
            page = await endpoints.files.page(
              asOwner(sessionBuilder),
              projectId,
              app,
              'README.md',
              hasLetters: true,
            );
          });

          test(
            'then it is the page markdownPage draws of README.md as it stands, changed, as a page\'s version draws its file.',
            () {
              expect(page, markdownPage(readme));
            },
          );

          test('then the page loads sled.png by its relative address.', () {
            expect(page, contains('<img src="sled.png" alt="The sled" />'));
          });
        });

        test(
          'when the app asks for lib/sled.dart\'s page, '
          'then it is refused, as no Markdown file.',
          () async {
            await expectLater(
              endpoints.files.page(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/sled.dart',
              ),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  'lib/sled.dart is no Markdown file: Ruddr draws a doc as it '
                  'reads, and shows code as its lines',
                ),
              ),
            );
          },
        );

        test(
          'when the app asks for sled.png, which README.md\'s page loads, '
          'then it gets its bytes, all of them, typed by its path as a PNG picture.',
          () async {
            final bytes = await endpoints.files.pageFile(
              asOwner(sessionBuilder),
              projectId,
              app,
              'sled.png',
            );

            expect(
              [
                bytes.buffer.asUint8List(
                  bytes.offsetInBytes,
                  bytes.lengthInBytes,
                ),
                contentTypeOf('sled.png').mimeType,
              ],
              [picture, 'image/png'],
            );
          },
        );

        test(
          'when the app asks for the last 4 bytes of sled.png, '
          'then it gets those, of all it has.',
          () async {
            final part = await endpoints.files.pageFilePart(
              asOwner(sessionBuilder),
              projectId,
              app,
              'sled.png',
              null,
              4,
            );

            expect(
              (part.bytes.lengthInBytes, part.size),
              (4, picture.length),
            );
          },
        );

        test(
          'when the app asks for a part of ../secret.png, a path that climbs out of app, '
          'then it is refused.',
          () async {
            await expectLater(
              endpoints.files.pageFilePart(
                asOwner(sessionBuilder),
                projectId,
                app,
                '../secret.png',
                0,
                null,
              ),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  '"../secret.png" isn\'t a path in a worktree: a file is named '
                  'from its top, as lib/main.dart, never absolute or through ..',
                ),
              ),
            );
          },
        );

        test(
          'when the app asks for ../secret.png, a path that climbs out of app, '
          'then it is refused.',
          () async {
            await expectLater(
              endpoints.files.pageFile(
                asOwner(sessionBuilder),
                projectId,
                app,
                '../secret.png',
              ),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  '"../secret.png" isn\'t a path in a worktree: a file is named '
                  'from its top, as lib/main.dart, never absolute or through ..',
                ),
              ),
            );
          },
        );

        test(
          'when the app asks for out.png, a link that leads out of app, '
          'then it is refused.',
          () async {
            await expectLater(
              endpoints.files.pageFile(
                asOwner(sessionBuilder),
                projectId,
                app,
                'out.png',
              ),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  'out.png is no file of $app',
                ),
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
