import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

/// When a role's agents start fresh (S125, SPEC §19; agents.md, In the
/// role's file): `starts-fresh:`, `never`, `on-skills-change` or
/// `between-units`, which a file without it reads as never, and which its
/// file keeps when the app writes it knowing none.
void main() {
  const reviewer =
      '---\n'
      'agent: codex\n'
      'skills-off: dataviz\n'
      'starts-fresh: on-skills-change\n'
      '---\n'
      'You review the change.\n';

  group(
    'Given a reviewer\'s file on Codex starting its agents fresh on a skills change,',
    () {
      group('when it is read,', () {
        late RoleFile file;

        setUpAll(() {
          file = parseRole('reviewer', reviewer);
        });

        test('then its role starts fresh on a skills change.', () {
          expect(file.role.startsFresh, StartsFresh.onSkillsChange);
        });

        test(
          'then its role and body written again are the file as it was.',
          () {
            expect(roleText(file.role, file.body), reviewer);
          },
        );
      });

      test(
        'when the app reads it over the wire, '
        'then what it gets starts fresh on a skills change, for it to carry into what it writes.',
        () {
          final role = parseRole('reviewer', reviewer).role;

          final read = AgentRole.fromJson(
            jsonDecode(jsonEncode(role.toJsonForProtocol()))
                as Map<String, Object?>,
          );

          expect(read.startsFresh, StartsFresh.onSkillsChange);
        },
      );
    },
  );

  test(
    'Given an implementer\'s file starting its agents fresh between units, '
    'when it is read and written again, '
    'then its role starts fresh between units, and its file is as it was.',
    () {
      const text =
          '---\n'
          'agent: claude\n'
          'starts-fresh: between-units\n'
          '---\n'
          'You implement the task.\n';

      final file = parseRole('implementer', text);

      expect(
        [file.role.startsFresh, roleText(file.role, file.body)],
        [StartsFresh.betweenUnits, text],
      );
    },
  );

  test(
    'Given a role file saying it never starts fresh, '
    'when it is read and written again, '
    'then its role never starts fresh, and its file still says so.',
    () {
      const text =
          '---\n'
          'agent: codex\n'
          'starts-fresh: never\n'
          '---\n'
          'You review the change.\n';

      final file = parseRole('reviewer', text);

      expect(
        [file.role.startsFresh, roleText(file.role, file.body)],
        [StartsFresh.never, text],
      );
    },
  );

  test(
    'Given a role file without starts-fresh, '
    'when it is read, '
    'then its role says nothing of it, which is never.',
    () {
      final file = parseRole(
        'implementer',
        '---\nagent: claude\n---\nYou implement the task.\n',
      );

      expect(file.role.startsFresh, isNull);
    },
  );

  test(
    'Given a role file whose starts-fresh is "Between-Units", in capitals, '
    'when it is read, '
    'then its role starts fresh between units.',
    () {
      final file = parseRole(
        'implementer',
        '---\nagent: claude\nstarts-fresh: Between-Units\n---\n',
      );

      expect(file.role.startsFresh, StartsFresh.betweenUnits);
    },
  );

  test(
    'Given a role file whose starts-fresh is "sometimes", which no Ruddr says, '
    'when it is read, '
    'then its role says nothing of it, which is never.',
    () {
      final file = parseRole(
        'implementer',
        '---\nagent: claude\nstarts-fresh: sometimes\n---\n',
      );

      expect(file.role.startsFresh, isNull);
    },
  );

  group(
    'Given your reviewer\'s file on Codex leaving out dataviz and starting its agents fresh on a skills change,',
    () {
      late String folder;
      late Roles roles;

      setUp(() async {
        final made = await Directory.systemTemp.createTemp('roles.');
        addTearDown(() => made.delete(recursive: true));
        folder = made.path;
        await File('$folder/reviewer.md').writeAsString(reviewer);
        roles = Roles(directory: folder);
      });

      test(
        'when the app saves it on gpt-6-luna with new instructions, its role saying nothing of when it starts fresh, '
        'then its file still starts fresh on a skills change.',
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
            'starts-fresh: on-skills-change\n'
            '---\n'
            'You review it.\n',
          );
        },
      );

      test(
        'when an app that can\'t read when it starts fresh saves it, its role saying unknown, '
        'then its file still starts fresh on a skills change.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'reviewer',
                agent: AgentKind.codex,
                place: TemplatePlace.yours,
                startsFresh: StartsFresh.unknown,
              ),
              body: 'You review the change.',
            ),
          );

          expect(await File('$folder/reviewer.md').readAsString(), reviewer);
        },
      );

      test(
        'when the app saves it starting fresh between units, '
        'then its file starts fresh between units.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'reviewer',
                agent: AgentKind.codex,
                place: TemplatePlace.yours,
                startsFresh: StartsFresh.betweenUnits,
              ),
              body: 'You review the change.',
            ),
          );

          expect(
            await File('$folder/reviewer.md').readAsString(),
            '---\n'
            'agent: codex\n'
            'skills-off: dataviz\n'
            'starts-fresh: between-units\n'
            '---\n'
            'You review the change.\n',
          );
        },
      );
    },
  );
}
