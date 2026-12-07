import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

/// A role's members' lane and reviewer (agents-cli/p1 2; SPEC §19, Units):
/// its file's `lane:` and `reviewer:`, which its file keeps when the app
/// writes it knowing neither.
void main() {
  const implementer =
      '---\n'
      'agent: claude\n'
      'lane: standard\n'
      'reviewer: server-reviewer\n'
      '---\n'
      'You implement the task.\n';

  test(
    'Given an implementer\'s file naming the standard lane and the server-reviewer, '
    'when it is read and written again, '
    'then its role names them, and its file is as it was.',
    () {
      final file = parseRole('implementer', implementer);

      expect(
        [file.role.lane, file.role.reviewer, roleText(file.role, file.body)],
        ['standard', 'server-reviewer', implementer],
      );
    },
  );

  group(
    'Given your implementer\'s file naming the standard lane and the server-reviewer,',
    () {
      late String folder;
      late Roles roles;

      setUp(() async {
        final made = await Directory.systemTemp.createTemp('roles.');
        addTearDown(() => made.delete(recursive: true));
        folder = made.path;
        await File('$folder/implementer.md').writeAsString(implementer);
        roles = Roles(directory: folder);
      });

      test(
        'when an app from before saves it on opus with new instructions, its role naming neither, '
        'then its file still names the standard lane and the server-reviewer.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'implementer',
                agent: AgentKind.claude,
                model: 'opus',
                place: TemplatePlace.yours,
              ),
              body: 'You implement it.',
            ),
          );

          expect(
            await File('$folder/implementer.md').readAsString(),
            '---\n'
            'agent: claude\n'
            'model: opus\n'
            'lane: standard\n'
            'reviewer: server-reviewer\n'
            '---\n'
            'You implement it.\n',
          );
        },
      );
    },
  );
}
