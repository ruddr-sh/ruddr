import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';

/// The roles a new chat can start in (SPEC §19): Markdown files in the
/// server's roles/ folder, shaped like hc templates, read at each call.
void main() {
  /// A roles folder holding [files], by name, deleted after the group.
  Future<String> rolesFolder(Map<String, String> files) async {
    final folder = await Directory.systemTemp.createTemp('roles.');
    addTearDown(() => folder.delete(recursive: true));
    for (final MapEntry(key: name, value: text) in files.entries) {
      await File('${folder.path}/$name').writeAsString(text);
    }
    return folder.path;
  }

  const coordinator = '''
---
agent: claude
model: opus
effort: max
---

You coordinate this chat's work.

Members write to you with `ruddr agent send coordinator`.
''';

  group(
    'Given a roles folder with a Claude role, a Codex role with no model or effort, and files that aren\'t roles,',
    () {
      late String folder;
      late List<String> logged;
      late Roles roles;

      setUpAll(() async {
        folder = await rolesFolder({
          'coordinator.md': coordinator,
          'reviewer.md': '---\r\nagent: "codex"\r\n---\r\nReview it.\r\n',
          'Notes.md': coordinator,
          'README.txt': 'Roles live here.',
          'no-frontmatter.md': 'You implement it.\n',
          'unclosed.md': '---\nagent: claude\nYou implement it.\n',
          'gemini.md': '---\nagent: gemini\n---\nYou implement it.\n',
          'nameless.md': '---\nmodel: opus\n---\nYou implement it.\n',
        });
        await Directory('$folder/drafts').create();
        logged = [];
        roles = Roles(directory: folder, log: logged.add);
      });

      group('when the roles are listed,', () {
        late List<AgentRole> listed;
        late List<String> leftOut;

        setUpAll(() async {
          listed = await roles.list();
          leftOut = List.of(logged)..sort();
        });

        test('then they are the two roles, by name, with what each runs.', () {
          expect(
            [
              for (final role in listed)
                (role.name, role.agent, role.model, role.effort),
            ],
            [
              ('coordinator', AgentKind.claude, 'opus', 'max'),
              ('reviewer', AgentKind.codex, null, null),
            ],
          );
        });

        test('then each file left out is logged once, with why.', () {
          expect(leftOut, [
            'left out Notes.md: a role is <name>.md, its name 1 to 32 of '
                'a-z 0-9 - _',
            'left out README.txt: a role is <name>.md, its name 1 to 32 of '
                'a-z 0-9 - _',
            'left out gemini.md: its agent is claude, codex, antigravity or '
                'grok, not gemini',
            'left out nameless.md: it names no agent',
            'left out no-frontmatter.md: no frontmatter: the file starts with '
                '---',
            'left out unclosed.md: its frontmatter has no closing ---',
          ]);
        });
      });

      test(
        'when the coordinator is read, '
        'then its body is the text after the frontmatter, trimmed.',
        () async {
          final read = await roles.read('coordinator');

          expect(
            read.body,
            'You coordinate this chat\'s work.\n\n'
            'Members write to you with `ruddr agent send coordinator`.',
          );
        },
      );

      test(
        'when a role with no file is read, '
        'then it is refused as invalid.',
        () async {
          await expectLater(
            roles.read('tester'),
            throwsA(_invalid('no role tester')),
          );
        },
      );

      test(
        'when a file that isn\'t a role is read, '
        'then it is refused as invalid, with why.',
        () async {
          await expectLater(
            roles.read('gemini'),
            throwsA(
              _invalid(
                'role gemini can\'t be read: its agent is claude, codex, '
                'antigravity or grok, not gemini',
              ),
            ),
          );
        },
      );

      test(
        'when a name that isn\'t a role\'s is read, '
        'then it is refused as invalid, and no file outside is read.',
        () async {
          await expectLater(
            roles.read('../coordinator'),
            throwsA(_invalid('not a role name: ../coordinator')),
          );
        },
      );
    },
  );

  group('Given a roles folder with the coordinator,', () {
    late String folder;
    late Roles roles;

    setUpAll(() async {
      folder = await rolesFolder({'coordinator.md': coordinator});
      roles = Roles(directory: folder);
    });

    group('when you edit its file, add a role and list them again,', () {
      late List<AgentRole> listed;
      late RoleFile read;

      setUpAll(() async {
        await roles.list();
        await File('$folder/coordinator.md').writeAsString(
          '---\nagent: codex\nmodel: gpt-6-astra\n---\nYou lead.\n',
        );
        await File(
          '$folder/tester.md',
        ).writeAsString('---\nagent: claude\n---\nYou test it.\n');
        await until(() async {
          listed = await roles.list();
          return listed.length == 2;
        }, what: 'the new role listed');
        read = await roles.read('coordinator');
      });

      test('then the list shows the edit and the new role.', () {
        expect(
          [for (final role in listed) (role.name, role.agent, role.model)],
          [
            ('coordinator', AgentKind.codex, 'gpt-6-astra'),
            ('tester', AgentKind.claude, null),
          ],
        );
      });

      test('then the role reads as edited.', () {
        expect(read.body, 'You lead.');
      });
    });
  });

  test(
    'Given a server whose roles folder is missing, '
    'when the roles are listed, '
    'then there are none.',
    () async {
      final folder = await rolesFolder({});

      final listed = await Roles(directory: '$folder/roles').list();

      expect(listed, isEmpty);
    },
  );

  withServerpod('The roles endpoint', (sessionBuilder, endpoints) {
    group(
      'Given the server\'s roles folder with the coordinator, and no model lists,',
      () {
        setUpAll(() async {
          final folder = await rolesFolder({'coordinator.md': coordinator});
          RuddrServices.roles = Roles(directory: folder);
          RuddrServices.models = ModelLists(path: '$folder/models.yaml');
          addTearDown(() {
            RuddrServices.roles = null;
            RuddrServices.models = null;
          });
        });

        test(
          'when the app lists the roles for New chat\'s chip, '
          'then it gets the coordinator, with what it runs.',
          () async {
            final listed = await endpoints.roles.list(asOwner(sessionBuilder));

            expect(
              [
                for (final role in listed)
                  (role.name, role.agent, role.model, role.effort),
              ],
              [('coordinator', AgentKind.claude, 'opus', 'max')],
            );
          },
        );
      },
    );

    group(
      'Given the server\'s roles folder with the coordinator, on opus, and model lists naming Claude\'s Opus claude-opus-5-5,',
      () {
        setUpAll(() async {
          RuddrServices.roles = Roles(
            directory: await rolesFolder({'coordinator.md': coordinator}),
          );
          final lists = await Directory.systemTemp.createTemp('models.');
          addTearDown(() => lists.delete(recursive: true));
          await File('${lists.path}/models.yaml').writeAsString(
            'claude:\n  models:\n    Opus: claude-opus-5-5\n  efforts: [max]\n',
          );
          RuddrServices.models = ModelLists(path: '${lists.path}/models.yaml');
          addTearDown(() {
            RuddrServices.roles = null;
            RuddrServices.models = null;
          });
        });

        test(
          'when the app lists the roles, '
          'then the coordinator\'s model comes by its name, as a chat\'s card shows it.',
          () async {
            final listed = await endpoints.roles.list(asOwner(sessionBuilder));

            expect([for (final role in listed) role.model], ['Opus']);
          },
        );
      },
    );
  });
}

Matcher _invalid(String message) => isA<AgentException>()
    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
    .having((e) => e.message, 'message', message);
