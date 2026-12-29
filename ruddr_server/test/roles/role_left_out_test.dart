import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

/// What a role's agents leave out (S121, S124, S386, SPEC §19): four keys
/// of its file's frontmatter, beside `agent`, `model` and `effort`, which
/// its file keeps when the app writes it.
void main() {
  const reviewer =
      '---\n'
      'agent: codex\n'
      'skills-off: dataviz\n'
      'connectors: off\n'
      'features-off: plugins, image_generation, multi_agent\n'
      '---\n'
      'You review the change.\n';

  const lean =
      '---\n'
      'agent: claude\n'
      'model: opus\n'
      'skills-off: dataviz, pdf\n'
      'tools-off: Workflow, Artifact\n'
      'connectors: off\n'
      '---\n'
      'You implement the task.\n';

  group(
    'Given an implementer\'s file leaving out dataviz and pdf, Workflow and Artifact, and the connectors,',
    () {
      group('when it is read,', () {
        late RoleFile file;

        setUpAll(() {
          file = parseRole('implementer', lean);
        });

        test('then its role names the two skills and the two tools.', () {
          expect(
            [file.role.skillsOff, file.role.toolsOff],
            [
              ['dataviz', 'pdf'],
              ['Workflow', 'Artifact'],
            ],
          );
        });

        test('then its role leaves the connectors out.', () {
          expect(file.role.connectorsOff, isTrue);
        });

        test(
          'then its role and body written again are the file as it was.',
          () {
            expect(roleText(file.role, file.body), lean);
          },
        );
      });
    },
  );

  group(
    'Given a reviewer\'s file on Codex leaving out dataviz, the connectors, and the features plugins, image_generation and multi_agent,',
    () {
      group('when it is read,', () {
        late RoleFile file;

        setUpAll(() {
          file = parseRole('reviewer', reviewer);
        });

        test('then its role names the three features.', () {
          expect(file.role.featuresOff, [
            'plugins',
            'image_generation',
            'multi_agent',
          ]);
        });

        test(
          'then its role and body written again are the file as it was, the features comma-separated.',
          () {
            expect(roleText(file.role, file.body), reviewer);
          },
        );
      });

      test(
        'when the app reads it over the wire, '
        'then what it gets names the three features, for it to carry into what it writes.',
        () {
          final role = parseRole('reviewer', reviewer).role;

          final read = AgentRole.fromJson(
            jsonDecode(jsonEncode(role.toJsonForProtocol()))
                as Map<String, Object?>,
          );

          expect(read.featuresOff, [
            'plugins',
            'image_generation',
            'multi_agent',
          ]);
        },
      );
    },
  );

  test(
    'Given a role file whose features-off has spaces and an empty name, '
    'when it is read, '
    'then its role names each feature trimmed.',
    () {
      final file = parseRole(
        'reviewer',
        '---\nagent: codex\nfeatures-off: " plugins ,, apps ,"\n---\n',
      );

      expect(file.role.featuresOff, ['plugins', 'apps']);
    },
  );

  group(
    'Given a scout\'s file on Antigravity leaving out write_file(reports/prices,2026.csv) and mcp(github/*), agy\'s own rules, the first holding a comma in its target (S386),',
    () {
      const scout =
          '---\n'
          'agent: antigravity\n'
          'tools-off: write_file(reports/prices,2026.csv), mcp(github/*)\n'
          '---\n'
          'You scout.\n';

      group('when it is read,', () {
        late RoleFile file;

        setUpAll(() {
          file = parseRole('scout', scout);
        });

        test('then its role names the two rules, each whole.', () {
          expect(file.role.toolsOff, [
            'write_file(reports/prices,2026.csv)',
            'mcp(github/*)',
          ]);
        });

        test(
          'then its role and body written again are the file as it was.',
          () {
            expect(roleText(file.role, file.body), scout);
          },
        );
      });
    },
  );

  test(
    'Given a role file with none of the four keys, '
    'when it is read, '
    'then its role leaves out nothing.',
    () {
      final file = parseRole(
        'implementer',
        '---\nagent: claude\n---\nYou implement the task.\n',
      );

      expect(
        [
          file.role.skillsOff,
          file.role.toolsOff,
          file.role.connectorsOff,
          file.role.featuresOff,
        ],
        [null, null, null, null],
      );
    },
  );

  group(
    'Given your reviewer\'s file on Codex leaving out dataviz, the connectors, and the features plugins, image_generation and multi_agent,',
    () {
      late String folder;
      late Roles roles;

      setUpAll(() async {
        final made = await Directory.systemTemp.createTemp('roles.');
        addTearDown(() => made.delete(recursive: true));
        folder = made.path;
        await File('$folder/reviewer.md').writeAsString(reviewer);
        roles = Roles(directory: folder);
      });

      test(
        'when the app saves it on gpt-6-luna with new instructions, its role naming none of the four keys, '
        'then its file keeps them.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'reviewer',
                agent: AgentKind.codex,
                model: 'gpt-6-luna',
                place: TemplatePlace.yours,
              ),
              body: 'You review it.',
            ),
          );

          expect(
            await File('$folder/reviewer.md').readAsString(),
            '---\n'
            'agent: codex\n'
            'model: gpt-6-luna\n'
            'skills-off: dataviz\n'
            'connectors: off\n'
            'features-off: plugins, image_generation, multi_agent\n'
            '---\n'
            'You review it.\n',
          );
        },
      );
    },
  );

  test(
    'Given a role file whose skills-off has spaces and an empty name, and whose connectors are on, '
    'when it is read, '
    'then its role names each skill trimmed, and keeps the connectors.',
    () {
      final file = parseRole(
        'implementer',
        '---\nagent: claude\nskills-off: " dataviz ,, pdf ,"\n'
            'connectors: on\n---\n',
      );

      expect(
        [file.role.skillsOff, file.role.connectorsOff],
        [
          ['dataviz', 'pdf'],
          null,
        ],
      );
    },
  );

  group(
    'Given your implementer\'s file leaving out dataviz and pdf, Workflow and Artifact, and the connectors,',
    () {
      late String folder;
      late Roles roles;

      setUpAll(() async {
        final made = await Directory.systemTemp.createTemp('roles.');
        addTearDown(() => made.delete(recursive: true));
        folder = made.path;
        await File('$folder/implementer.md').writeAsString(lean);
        roles = Roles(directory: folder);
      });

      test(
        'when the app saves it on sonnet with new instructions, its role naming none of the three keys, '
        'then its file keeps them.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'implementer',
                agent: AgentKind.claude,
                model: 'sonnet',
                place: TemplatePlace.yours,
              ),
              body: 'You implement it.',
            ),
          );

          expect(
            await File('$folder/implementer.md').readAsString(),
            '---\n'
            'agent: claude\n'
            'model: sonnet\n'
            'skills-off: dataviz, pdf\n'
            'tools-off: Workflow, Artifact\n'
            'connectors: off\n'
            '---\n'
            'You implement it.\n',
          );
        },
      );
    },
  );

  test(
    'Given a role naming the two skills, the two tools and the connectors, '
    'when the app reads it over the wire, '
    'then what it gets names the same, for it to carry into what it writes.',
    () {
      final role = parseRole('implementer', lean).role;

      final read = AgentRole.fromJson(
        jsonDecode(jsonEncode(role.toJsonForProtocol()))
            as Map<String, Object?>,
      );

      expect(
        [read.skillsOff, read.toolsOff, read.connectorsOff],
        [
          ['dataviz', 'pdf'],
          ['Workflow', 'Artifact'],
          true,
        ],
      );
    },
  );

  group(
    'Given your implementer\'s file leaving out pdf, Workflow and the connectors,',
    () {
      late String folder;
      late Roles roles;

      setUp(() async {
        final made = await Directory.systemTemp.createTemp('roles.');
        addTearDown(() => made.delete(recursive: true));
        folder = made.path;
        await File('$folder/implementer.md').writeAsString(
          '---\nagent: claude\nskills-off: pdf\ntools-off: Workflow\n'
          'connectors: off\n---\nYou implement the task.\n',
        );
        roles = Roles(directory: folder);
      });

      test(
        'when Roles and teams duplicates it as implementer-copy, reading it over the wire and writing what it read under the new name, '
        'then the copy leaves out the same three.',
        () async {
          final reply = await roles.template(
            'implementer',
            TemplatePlace.yours,
          );
          final read = RoleTemplate.fromJson(
            jsonDecode(jsonEncode(reply.toJsonForProtocol()))
                as Map<String, Object?>,
          );
          await roles.write(
            read.copyWith(
              role: read.role.copyWith(
                name: 'implementer-copy',
                place: TemplatePlace.yours,
                path: null,
                replaced: false,
              ),
              version: '',
            ),
          );

          final copied = (await roles.read('implementer-copy')).role;
          expect(
            [copied.skillsOff, copied.toolsOff, copied.connectorsOff],
            [
              ['pdf'],
              ['Workflow'],
              true,
            ],
          );
        },
      );

      test(
        'when Roles and teams saves it, '
        'then its name goes out as written, for its running agents to be looked at.',
        () async {
          final written = roles.written.first;

          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'implementer',
                agent: AgentKind.claude,
                place: TemplatePlace.yours,
              ),
              body: 'You implement it.',
            ),
          );

          expect(await written, 'implementer');
        },
      );
    },
  );
}
