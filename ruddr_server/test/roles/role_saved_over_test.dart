import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../projects/support/folders.dart';
import '../team/support/team_support.dart' show agentError, failureOf;

/// A role or a team template saved over the text it was read as, never over
/// another (A569): one whose file changed since is refused, and its file
/// stays as it is.
void main() {
  late String root;
  late Roles roles;

  setUp(() async {
    root = await scratchFolder('ruddr');
    roles = Roles(directory: '$root/roles', teams: '$root/teams');
  });

  Future<void> write(String path, String text) async {
    final file = File('$root/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }

  group(
    'Given your reviewer, read before an agent wrote its file again,',
    () {
      late RoleTemplate read;

      setUp(() async {
        await write(
          'roles/reviewer.md',
          '---\nagent: codex\n---\nYou review.\n',
        );
        read = await roles.template('reviewer', TemplatePlace.yours);
        await write(
          'roles/reviewer.md',
          '---\nagent: codex\n---\nYou review, twice.\n',
        );
      });

      group('when it is saved with instructions of yours,', () {
        late Object? failure;

        setUp(() async {
          failure = await failureOf(
            () => roles.write(read.copyWith(body: 'You review slowly.')),
          );
        });

        test('then it is refused, as one that changed.', () {
          expect(
            failure,
            agentError(
              AgentErrorKind.changed,
              'role reviewer changed since it was read',
            ),
          );
        });

        test('then its file holds what the agent wrote.', () async {
          expect(
            await File('$root/roles/reviewer.md').readAsString(),
            '---\nagent: codex\n---\nYou review, twice.\n',
          );
        });
      });

      test(
        'when it is saved with what the agent wrote, as a save sent again is, '
        'then it is taken as it stands.',
        () async {
          final saved = await roles.write(
            read.copyWith(body: 'You review, twice.'),
          );

          expect(saved.body, 'You review, twice.');
        },
      );

      test(
        'when an app from before versions saves it with instructions of yours, '
        'then its file holds yours.',
        () async {
          await roles.write(
            read.copyWith(body: 'You review slowly.', version: null),
          );

          expect(
            await File('$root/roles/reviewer.md').readAsString(),
            '---\nagent: codex\n---\nYou review slowly.\n',
          );
        },
      );
    },
  );

  group('Given your reviewer, read, its file deleted since,', () {
    late RoleTemplate read;

    setUp(() async {
      await write('roles/reviewer.md', '---\nagent: codex\n---\nYou review.\n');
      read = await roles.template('reviewer', TemplatePlace.yours);
      await File('$root/roles/reviewer.md').delete();
    });

    group('when it is saved with instructions of yours,', () {
      late Object? failure;

      setUp(() async {
        failure = await failureOf(
          () => roles.write(read.copyWith(body: 'You review slowly.')),
        );
      });

      test('then it is refused, as one that changed.', () {
        expect(
          failure,
          agentError(
            AgentErrorKind.changed,
            'role reviewer changed since it was read',
          ),
        );
      });

      test('then it has no file still.', () async {
        expect(await File('$root/roles/reviewer.md').exists(), isFalse);
      });
    });

    test(
      'when it is saved as one with no file, '
      'then its file holds it again.',
      () async {
        await roles.write(
          read.copyWith(body: 'You review slowly.', version: ''),
        );

        expect(
          await File('$root/roles/reviewer.md').readAsString(),
          '---\nagent: codex\n---\nYou review slowly.\n',
        );
      },
    );
  });

  group('Given your reviewer, read, its file as it was,', () {
    late RoleTemplate read;

    setUp(() async {
      await write('roles/reviewer.md', '---\nagent: codex\n---\nYou review.\n');
      read = await roles.template('reviewer', TemplatePlace.yours);
    });

    test(
      'when it is saved with a line of yours, and that save with another, '
      'then its file holds both.',
      () async {
        final first = await roles.write(
          read.copyWith(body: 'You review.\nSlowly.'),
        );
        await roles.write(first.copyWith(body: 'You review.\nSlowly.\nTwice.'));

        expect(
          await File('$root/roles/reviewer.md').readAsString(),
          '---\nagent: codex\n---\nYou review.\nSlowly.\nTwice.\n',
        );
      },
    );

    test(
      'when two devices save it at once, each its own instructions, '
      'then the second is refused, and its file holds the first\'s.',
      () async {
        final (_, second) = await (
          roles.write(read.copyWith(body: 'You review on the PC.')),
          failureOf(
            () => roles.write(read.copyWith(body: 'You review on the phone.')),
          ),
        ).wait;

        expect(
          (
            second: (second as AgentException?)?.kind,
            file: await File('$root/roles/reviewer.md').readAsString(),
          ),
          (
            second: AgentErrorKind.changed,
            file: '---\nagent: codex\n---\nYou review on the PC.\n',
          ),
        );
      },
    );
  });

  group('Given an implementer an agent just wrote,', () {
    setUp(() async {
      await write(
        'roles/implementer.md',
        '---\nagent: claude\n---\nYou implement.\n',
      );
    });

    group('when a new role of its name is saved,', () {
      late Object? failure;

      setUp(() async {
        failure = await failureOf(
          () => roles.write(
            RoleTemplate(
              role: AgentRole(name: 'implementer', agent: AgentKind.codex),
              body: '',
              version: '',
            ),
          ),
        );
      });

      test('then it is refused, as one that changed.', () {
        expect(
          failure,
          agentError(
            AgentErrorKind.changed,
            'role implementer changed since it was read',
          ),
        );
      });

      test('then the agent\'s stays.', () async {
        expect(
          await File('$root/roles/implementer.md').readAsString(),
          '---\nagent: claude\n---\nYou implement.\n',
        );
      });
    });
  });

  group(
    'Given your team build, listed before an agent added a navigator to it,',
    () {
      const withNavigator =
          '---\n'
          'coordinator:\n'
          '  role: coordinator\n'
          'members:\n'
          '  - role: implementer\n'
          '  - role: navigator\n'
          '---\n'
          'Builds the app.\n';
      late TeamTemplate listed;

      setUp(() async {
        await write(
          'teams/build.md',
          '---\n'
              'coordinator:\n'
              '  role: coordinator\n'
              'members:\n'
              '  - role: implementer\n'
              '---\n'
              'Builds the app.\n',
        );
        listed = (await roles.teamTemplates()).single;
        await write('teams/build.md', withNavigator);
      });

      group('when it is saved without its implementer,', () {
        late Object? failure;

        setUp(() async {
          failure = await failureOf(
            () => roles.writeTeam(listed.copyWith(members: [])),
          );
        });

        test('then it is refused, as one that changed.', () {
          expect(
            failure,
            agentError(
              AgentErrorKind.changed,
              'team template build changed since it was read',
            ),
          );
        });

        test('then its file holds both members.', () async {
          expect(
            await File('$root/teams/build.md').readAsString(),
            withNavigator,
          );
        });
      });
    },
  );
}
