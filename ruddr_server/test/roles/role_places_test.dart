import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../team/support/team_support.dart' show agentError, failureOf;

/// Roles and team templates in two places (S101; agents.md, Templates):
/// the project's own, in its repository's `.agents/`, and yours
/// everywhere, in Ruddr's folders; in its project, the project's takes the
/// place of yours of the same name, and moving one moves its file.
void main() {
  /// A scratch folder holding [files], by their paths in it, deleted after
  /// the group or test.
  Future<String> folderWith(Map<String, String> files) async {
    final folder = await Directory.systemTemp.createTemp('places.');
    addTearDown(() => folder.delete(recursive: true));
    for (final MapEntry(key: path, value: text) in files.entries) {
      final file = File('${folder.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }
    return folder.path;
  }

  group(
    'Given your implementer on Claude and your reviewer, and a project whose repository has its own implementer on Codex,',
    () {
      late String root;
      late Roles roles;

      setUpAll(() async {
        root = await folderWith({
          'roles/implementer.md':
              '---\nagent: claude\nmodel: opus\n---\n'
              'You implement.\n',
          'roles/reviewer.md': '---\nagent: codex\n---\nYou review.\n',
          'project/.agents/roles/implementer.md':
              '---\nagent: codex\nmodel: gpt-6-terra\n---\nYou implement '
              'here.\n',
        });
        roles = Roles(directory: '$root/roles', teams: '$root/teams');
      });

      group('when the project\'s roles are listed,', () {
        late List<AgentRole> listed;

        setUpAll(() async {
          listed = await roles.list(project: '$root/project');
        });

        test(
          'then each is there by name, the project\'s implementer first, yours struck as the one it replaces.',
          () {
            expect(
              [
                for (final role in listed)
                  (role.name, role.place, role.agent, role.replaced),
              ],
              [
                (
                  'implementer',
                  TemplatePlace.project,
                  AgentKind.codex,
                  false,
                ),
                ('implementer', TemplatePlace.yours, AgentKind.claude, true),
                ('reviewer', TemplatePlace.yours, AgentKind.codex, false),
              ],
            );
          },
        );

        test('then each has the path of its file.', () {
          expect(
            [for (final role in listed) role.path],
            [
              '$root/project/.agents/roles/implementer.md',
              '$root/roles/implementer.md',
              '$root/roles/reviewer.md',
            ],
          );
        });
      });

      test(
        'when the implementer is read for the project, '
        'then it is the project\'s own, with its instructions.',
        () async {
          final read = await roles.read(
            'implementer',
            project: '$root/project',
          );

          expect(
            [read.role.agent, read.role.model, read.body],
            [AgentKind.codex, 'gpt-6-terra', 'You implement here.'],
          );
        },
      );

      test(
        'when the implementer is read with no project, '
        'then it is yours.',
        () async {
          final read = await roles.read('implementer');

          expect(
            [read.role.agent, read.role.model, read.body],
            [AgentKind.claude, 'opus', 'You implement.'],
          );
        },
      );

      test(
        'when the reviewer is read for the project, '
        'then it is yours, the project having none of its own.',
        () async {
          final read = await roles.read('reviewer', project: '$root/project');

          expect(
            [read.role.place, read.body],
            [TemplatePlace.yours, 'You review.'],
          );
        },
      );
    },
  );

  group(
    'Given your reviewer and a project with no roles of its own,',
    () {
      late String root;
      late Roles roles;

      setUp(() async {
        root = await folderWith({
          'roles/reviewer.md': '---\nagent: codex\n---\nYou review.\n',
          'project/README.md': 'A project.\n',
        });
        roles = Roles(directory: '$root/roles', teams: '$root/teams');
      });

      group('when the reviewer is moved to the project,', () {
        late RoleTemplate moved;

        setUp(() async {
          moved = await roles.move(
            'reviewer',
            from: TemplatePlace.yours,
            to: TemplatePlace.project,
            project: '$root/project',
          );
        });

        test(
          'then its file is in the project\'s repository, as it was, and no longer in yours.',
          () async {
            expect(
              [
                await File(
                  '$root/project/.agents/roles/reviewer.md',
                ).readAsString(),
                await File('$root/roles/reviewer.md').exists(),
              ],
              ['---\nagent: codex\n---\nYou review.\n', false],
            );
          },
        );

        test('then it reads as the project\'s, at its new path.', () {
          expect(
            [moved.role.place, moved.role.path, moved.body],
            [
              TemplatePlace.project,
              '$root/project/.agents/roles/reviewer.md',
              'You review.',
            ],
          );
        });
      });

      test(
        'when the reviewer is saved as the project\'s on Claude with new instructions, '
        'then the project has its file, and yours is as it was.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'reviewer',
                agent: AgentKind.claude,
                model: 'opus',
                effort: 'high',
                place: TemplatePlace.project,
              ),
              body: 'You review here.',
            ),
            project: '$root/project',
          );

          expect(
            [
              await File(
                '$root/project/.agents/roles/reviewer.md',
              ).readAsString(),
              await File('$root/roles/reviewer.md').readAsString(),
            ],
            [
              '---\nagent: claude\nmodel: opus\neffort: high\n---\n'
                  'You review here.\n',
              '---\nagent: codex\n---\nYou review.\n',
            ],
          );
        },
      );
    },
  );

  group(
    'Given your reviewer, and the project\'s own reviewer too,',
    () {
      late String root;
      late Roles roles;

      setUpAll(() async {
        root = await folderWith({
          'roles/reviewer.md': '---\nagent: codex\n---\nYou review.\n',
          'project/.agents/roles/reviewer.md':
              '---\nagent: claude\n---\nYou review here.\n',
        });
        roles = Roles(directory: '$root/roles', teams: '$root/teams');
      });

      group('when yours is moved to the project,', () {
        late Object? failure;

        setUpAll(() async {
          failure = await failureOf(
            () => roles.move(
              'reviewer',
              from: TemplatePlace.yours,
              to: TemplatePlace.project,
              project: '$root/project',
            ),
          );
        });

        test(
          'then it is refused: the project has a reviewer already.',
          () {
            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'reviewer is of the project\'s already: there is a role of '
                'that name there',
              ),
            );
          },
        );

        test('then both files are as they were.', () async {
          expect(
            [
              await File('$root/roles/reviewer.md').readAsString(),
              await File(
                '$root/project/.agents/roles/reviewer.md',
              ).readAsString(),
            ],
            [
              '---\nagent: codex\n---\nYou review.\n',
              '---\nagent: claude\n---\nYou review here.\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given your team template build, with its coordinator and two members, and the project\'s own template build too,',
    () {
      late String root;
      late Roles roles;

      setUpAll(() async {
        root = await folderWith({
          'teams/build.md': '''
---
coordinator:
  role: coordinator
members:
  - name: app-implementer
    role: implementer
    model: opus
    effort: max
  - role: reviewer
    agent: codex
---
Builds the app.
''',
          'project/.agents/teams/build.md': '''
---
coordinator:
  role: coordinator
members:
  - role: implementer
---
Builds here.
''',
        });
        roles = Roles(directory: '$root/roles', teams: '$root/teams');
      });

      test(
        'when the project\'s team templates are listed, '
        'then the project\'s build comes first, yours struck.',
        () async {
          final listed = await roles.teamTemplates(project: '$root/project');

          expect(
            [
              for (final team in listed)
                (team.name, team.place, team.replaced, team.about),
            ],
            [
              ('build', TemplatePlace.project, false, 'Builds here.'),
              ('build', TemplatePlace.yours, true, 'Builds the app.'),
            ],
          );
        },
      );

      test(
        'when your team templates are listed, '
        'then build has its coordinator and each member as its file gives them.',
        () async {
          final build = (await roles.teamTemplates()).single;

          expect(
            [
              build.coordinator.role,
              for (final member in build.members)
                (
                  member.name,
                  member.role,
                  member.agent,
                  member.model,
                  member.effort,
                ),
            ],
            [
              'coordinator',
              ('app-implementer', 'implementer', null, 'opus', 'max'),
              (null, 'reviewer', AgentKind.codex, null, null),
            ],
          );
        },
      );
    },
  );

  group('Given no team templates,', () {
    late String root;
    late Roles roles;

    setUp(() async {
      root = await folderWith({'project/README.md': 'A project.\n'});
      roles = Roles(directory: '$root/roles', teams: '$root/teams');
    });

    test(
      'when the project\'s template review is saved, its coordinator on Claude in its role and one member named lead, '
      'then it reads back as saved, from the project\'s repository.',
      () async {
        await roles.writeTeam(
          TeamTemplate(
            name: 'review',
            coordinator: TeamTemplateAgent(
              role: 'coordinator',
              agent: AgentKind.claude,
              model: 'opus',
              effort: 'max',
            ),
            members: [
              TeamTemplateAgent(name: 'lead', role: 'reviewer', effort: 'high'),
            ],
            about: 'Reviews the change.',
            place: TemplatePlace.project,
          ),
          project: '$root/project',
        );

        final read = (await roles.teamTemplates(
          project: '$root/project',
        )).single;
        expect(
          [
            read.place,
            read.path,
            read.coordinator.agent,
            read.coordinator.model,
            read.coordinator.effort,
            for (final member in read.members)
              (member.name, member.role, member.effort),
            read.about,
          ],
          [
            TemplatePlace.project,
            '$root/project/.agents/teams/review.md',
            AgentKind.claude,
            'opus',
            'max',
            ('lead', 'reviewer', 'high'),
            'Reviews the change.',
          ],
        );
      },
    );

    test(
      'when a template whose member has no role is saved, '
      'then it is refused, and no file is written.',
      () async {
        final failure = await failureOf(
          () => roles.writeTeam(
            TeamTemplate(
              name: 'review',
              coordinator: TeamTemplateAgent(role: 'coordinator'),
              members: [TeamTemplateAgent(name: 'lead')],
              about: '',
            ),
          ),
        );

        expect(
          failure,
          agentError(
            AgentErrorKind.invalid,
            'each member of a team template has a role',
          ),
        );
        expect(await File('$root/teams/review.md').exists(), isFalse);
      },
    );
  });
}
