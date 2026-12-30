import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../backups/support/backup_world.dart' show writeFiles;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../reviews/support/review_repos.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Where a link in a Markdown file leads in Files (A731; docs.md, *A Markdown
/// file in Files*): as in a review (`review_links_test`, which holds each kind of
/// address), but in the worktree as it stands now, among the files Files reads.
/// The docs are made up.
void main() {
  withServerpod('A link in Files\' Markdown', (sessionBuilder, endpoints) {
    late FilesWorld world;

    setUp(() async {
      world = await FilesWorld.start(sessionBuilder);
      RuddrServices.files = world.files;
      addTearDown(() => RuddrServices.files = null);
    });

    /// Where a link to [address] leads from docs/guide.md in [folder], or from
    /// the file at [from]: a path and a heading; null for nowhere.
    Future<(String, String?)?> leads(
      String folder,
      String address, {
      String from = 'docs/guide.md',
    }) async {
      final linked = await endpoints.files.linked(
        asOwner(sessionBuilder),
        world.projectOf(await world.chatIn(folder)),
        folder,
        from,
        address,
      );
      return linked == null ? null : (linked.path, linked.heading);
    }

    group(
      'Given harbor, whose commit holds docs/guide.md, docs/tides.md and notes/ropes.md, and ignores build/,',
      () {
        late String harbor;

        setUp(() async {
          harbor = await gitRepository(name: 'harbor');
          await commitChanges(
            harbor,
            'docs: Say how to moor',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              '.gitignore': 'build/\n.ruddr/\n',
              'docs/guide.md': '# Guide\n',
              'docs/tides.md': '# Tides\n',
              'notes/ropes.md': '# Ropes\n',
            },
          );
        });

        test(
          'when a link names a heading of docs/new knots.md, written since and not in git, '
          'then it leads to that file and that heading.',
          () async {
            await writeFiles(harbor, {'docs/new knots.md': '# Knots\n'});

            expect(
              await leads(harbor, 'new%20knots.md#Bowline'),
              ('docs/new knots.md', 'Bowline'),
            );
          },
        );

        test(
          'when a link names docs/tides.md, deleted since, '
          'then it leads nowhere.',
          () async {
            await File('$harbor/docs/tides.md').delete();

            expect(await leads(harbor, 'tides.md'), isNull);
          },
        );

        test(
          'when a link names shared/ropes.md, shared a link to notes, '
          'then it leads to notes/ropes.md.',
          () async {
            await Link('$harbor/shared').create('notes');

            expect(
              await leads(harbor, '../shared/ropes.md'),
              ('notes/ropes.md', null),
            );
          },
        );

        test(
          'when a link names out/ropes.md, out a link to a folder beside harbor, '
          'then it leads nowhere.',
          () async {
            final beside = '${Directory(harbor).parent.path}/beside';
            await writeFiles(beside, {'ropes.md': '# Ropes\n'});
            await Link('$harbor/out').create('../beside');

            expect(await leads(harbor, '../out/ropes.md'), isNull);
          },
        );

        test(
          'when a link names a file of build/, which git ignores, '
          'then it leads nowhere.',
          () async {
            await writeFiles(harbor, {'build/log.md': '# Log\n'});

            expect(await leads(harbor, '../build/log.md'), isNull);
          },
        );

        test(
          'when a link in a file of .ruddr/ names the one beside it, '
          'then it leads there, as Files reads both.',
          () async {
            await writeFiles(harbor, {
              '.ruddr/scratch/plan.md': '# Plan\n',
              '.ruddr/scratch/notes.md': '# Notes\n',
            });

            expect(
              await leads(harbor, 'notes.md', from: '.ruddr/scratch/plan.md'),
              ('.ruddr/scratch/notes.md', null),
            );
          },
        );

        test(
          'when a link is asked of in a file outside harbor, '
          'then it\'s refused.',
          () async {
            await expectLater(
              leads(harbor, 'tides.md', from: '../beside/ropes.md'),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  '"../beside/ropes.md" isn\'t a path in a worktree: a file is '
                  'named from its top, as lib/main.dart, never absolute or '
                  'through ..',
                ),
              ),
            );
          },
        );
      },
    );

    group(
      'Given harbor, a site of Docusaurus\'s whose 02-boats.md has been given the slug /of-boats since its commit,',
      () {
        late String harbor;

        setUp(() async {
          harbor = await gitRepository(name: 'harbor');
          await commitChanges(
            harbor,
            'docs: Lay the site out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'docusaurus.config.js': 'module.exports = {};\n',
              'docs/guide.md': '# Guide\n',
              'docs/02-boats.md': '# Boats\n',
            },
          );
          await writeFiles(harbor, {
            'docs/02-boats.md': '---\nslug: /of-boats\n---\n\n# Boats\n',
          });
        });

        test(
          'when a link names /docs/of-boats, '
          'then it leads to 02-boats.md.',
          () async {
            expect(
              await leads(harbor, '/docs/of-boats'),
              ('docs/02-boats.md', null),
            );
          },
        );

        test(
          'when a link names /docs/of-boats, then the slug is changed to /of-sails and a link names /docs/of-sails, '
          'then it leads to 02-boats.md too.',
          () async {
            await leads(harbor, '/docs/of-boats');
            await writeFiles(harbor, {
              'docs/02-boats.md': '---\nslug: /of-sails\n---\n\n# Boats\n',
            });

            expect(
              await leads(harbor, '/docs/of-sails'),
              ('docs/02-boats.md', null),
            );
          },
        );
      },
    );

    test(
      'Given sled, a folder in no repository, a site of Docusaurus\'s whose 02-runners.md has the slug /of-runners, '
      'when a link names /docs/of-runners, '
      'then it leads to 02-runners.md.',
      () async {
        final sled = await scratchFolder('sled');
        await writeFiles(sled, {
          'docusaurus.config.js': 'module.exports = {};\n',
          'docs/guide.md': '# Guide\n',
          'docs/02-runners.md': '---\nslug: /of-runners\n---\n\n# Runners\n',
        });

        expect(
          await leads(sled, '/docs/of-runners'),
          ('docs/02-runners.md', null),
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
