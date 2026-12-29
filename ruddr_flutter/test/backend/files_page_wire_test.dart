import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';

// A Markdown file of Files' on the wire (A269; docs.md, *A Markdown file
// in Files*): its page as the server draws it, and the files it loads
// beside it (S433's files.page and files.pageFile); and your changes saved,
// on the text as you opened it, and what the server says saved and didn't
// (S408's files.save).

/// kestrel's main worktree, and its doc.
const kestrel = '/scratch/kestrel';
const doc = 'docs/notes.md';

/// The doc as you opened it, and your lines 3 and 5 of it.
const opened = '# Notes\n\nThe sled brakes on ice.\n\n- Grip first.\n';
const line3 = MarkdownEdit(from: 3, to: 3, lines: ['The sled brakes on snow.']);
const line5 = MarkdownEdit(from: 5, to: 5, lines: ['- Grip always.']);

void main() {
  group(
    "Given the server's Files for project 3 drawing docs/notes.md, which names its sled.png beside it,",
    () {
      late FakeApi api;
      late ServerBackend backend;
      const drawn = '<!doctype html>\n<title>Notes</title>\n';

      setUp(() {
        api = FakeApi()
          ..filesPages[(3, kestrel, doc)] = drawn
          ..filesPageFiles[(3, kestrel, 'docs/sled.png')] =
              ByteData.sublistView(utf8.encode('a picture of a sled'));
        backend = ServerBackend(api, wait: (_) => Duration.zero);
      });

      test('when its page is read, '
          "then it is the server's drawing of it (A269; S433).", () async {
        final page = await backend.filesPage(const ProjectId(3), kestrel, doc);

        expect(page, drawn);
      });

      test('when sled.png is read for its page, '
          'then its bytes are the server\'s (A269; S433).', () async {
        final bytes = await backend.filesPageFile(
          const ProjectId(3),
          kestrel,
          'docs/sled.png',
        );

        expect(utf8.decode(bytes), 'a picture of a sled');
      });

      test('when a part of sled.png is read for its page, '
          'then it is the server\'s (L557).', () async {
        api.fileParts[('docs/sled.png', 2, 8)] = wire.PageFilePart(
          bytes: ByteData.sublistView(utf8.encode('picture')),
          size: 19,
          mark: '"13-a"',
        );

        final part = await backend.filesPageFilePart(
          const ProjectId(3),
          kestrel,
          'docs/sled.png',
          (first: 2, last: 8),
        );

        expect(
          (utf8.decode(part!.bytes), part.size, part.mark),
          ('picture', 19, '"13-a"'),
        );
      });

      test(
        'when a file it hasn\'t is read for its page, '
        'then the read is refused, as it\'s no longer there (A269; S433).',
        () async {
          final read = backend.filesPageFile(
            const ProjectId(3),
            kestrel,
            'docs/ice.png',
          );

          await expectLater(
            read,
            throwsA(
              isA<Refused>().having(
                (refused) => refused.reason,
                'reason',
                'It\'s no longer there.',
              ),
            ),
          );
        },
      );
    },
  );

  group(
    "Given the server's Files for project 3, saving line 3 of docs/notes.md and leaving line 5 out, its agent having changed it,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..filesSaved = wire.MarkdownSaved(
            saved: [
              wire.MarkdownChange(
                from: 3,
                to: 3,
                lines: ['The sled brakes on snow.'],
              ),
            ],
            refused: [
              wire.MarkdownChange(from: 5, to: 5, lines: ['- Grip always.']),
            ],
          );
      });

      group(
        'when your lines 3 and 5 are saved on its text as you opened it,',
        () {
          late MarkdownSaved saved;

          setUp(() async {
            saved = await ServerBackend(api, wait: (_) => Duration.zero)
                .filesSave(
                  const ProjectId(3),
                  kestrel,
                  doc,
                  opened: opened,
                  changes: const [line3, line5],
                );
          });

          test('then files.save takes that text and both changes (A269).', () {
            expect(
              [
                for (final call in api.calls)
                  if (call.first == 'filesSave')
                    [
                      ...call.take(5),
                      [
                        for (final wire.MarkdownChange(:from, :to, :lines)
                            in call[5] as List<wire.MarkdownChange>)
                          [from, to, lines],
                      ],
                    ],
              ],
              [
                [
                  'filesSave',
                  3,
                  kestrel,
                  doc,
                  opened,
                  [
                    [
                      3,
                      3,
                      ['The sled brakes on snow.'],
                    ],
                    [
                      5,
                      5,
                      ['- Grip always.'],
                    ],
                  ],
                ],
              ],
            );
          });

          test(
            "then line 3 saved, line 5 didn't, and no version was written (A269).",
            () {
              expect(
                [saved.version, saved.saved, saved.refused],
                [
                  null,
                  [(from: 3, to: 3)],
                  [(from: 5, to: 5)],
                ],
              );
            },
          );
        },
      );
    },
  );

  test(
    "Given the server's Files refusing a save of docs/notes.md, as one with no text, "
    'when your line 3 is saved, '
    'then the save is refused in its words (A269).',
    () async {
      final api = FakeApi()
        ..filesSaveRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'docs/notes.md has no text to save',
        );

      final save = ServerBackend(api, wait: (_) => Duration.zero).filesSave(
        const ProjectId(3),
        kestrel,
        doc,
        opened: opened,
        changes: const [line3],
      );

      await expectLater(
        save,
        throwsA(
          isA<Refused>().having(
            (refused) => refused.reason,
            'reason',
            'docs/notes.md has no text to save.',
          ),
        ),
      );
    },
  );
}
