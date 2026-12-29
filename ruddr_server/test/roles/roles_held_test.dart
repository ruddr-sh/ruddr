import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/looks.dart';

/// The roles and the team templates are listed as they were last read, and
/// read again as a file of theirs changes (S808): by an agent, by hand, or by
/// Roles and teams, whose own save the next list has.
void main() {
  late String root;

  /// Writes [agent]'s role [name] in [folder], one of [root]'s.
  Future<void> write(String folder, String name, String agent) async {
    final file = File('$root/$folder/$name.md');
    await file.parent.create(recursive: true);
    await file.writeAsString('---\nagent: $agent\n---\nYou work.\n');
  }

  /// The roles of [root], yours and atlas's own, let go of after the
  /// test; a watch hears every write there, unless [heard] says not.
  Roles rolesOf({bool heard = true}) {
    final roles = Roles(
      directory: '$root/roles',
      teams: '$root/teams',
      hearsWrites: (_) async => heard,
    );
    addTearDown(roles.close);
    return roles;
  }

  List<(String, AgentKind)> named(List<AgentRole> roles) => [
    for (final role in roles) (role.name, role.agent),
  ];

  setUp(() async {
    root = await scratchFolder('ruddr');
  });

  group(
    'Given your planner on Claude, and atlas\'s own tester on Codex, never listed,',
    () {
      late Roles roles;

      setUp(() async {
        await write('roles', 'planner', 'claude');
        await write('atlas/.agents/roles', 'tester', 'codex');
        roles = rolesOf();
      });

      test(
        'when two devices list atlas\'s at once, '
        'then each file is read once.',
        () async {
          final looks = Looks();

          await looks.during(
            () => Future.wait([
              roles.list(project: '$root/atlas'),
              roles.list(project: '$root/atlas'),
            ]),
          );

          expect(
            looks.files,
            unorderedEquals([
              '$root/roles/planner.md',
              '$root/atlas/.agents/roles/tester.md',
            ]),
          );
        },
      );
    },
  );

  group(
    'Given your planner on Claude, and atlas\'s own tester on Codex, listed,',
    () {
      late Roles roles;

      setUp(() async {
        await write('roles', 'planner', 'claude');
        await write('atlas/.agents/roles', 'tester', 'codex');
        roles = rolesOf();
        await roles.list(project: '$root/atlas');
      });

      test(
        'when they\'re listed again, '
        'then no file is looked at.',
        () async {
          final looks = Looks();

          await looks.during(() => roles.list(project: '$root/atlas'));

          expect(looks.paths, isEmpty);
        },
      );

      test(
        'when an agent has your planner run on Codex and brings atlas a writer, '
        'then they\'re listed so.',
        () async {
          await write('roles', 'planner', 'codex');
          await write('atlas/.agents/roles', 'writer', 'claude');
          late List<(String, AgentKind)> listed;
          await until(() async {
            listed = named(await roles.list(project: '$root/atlas'));
            return listed.length == 3 && listed.first.$2 == AgentKind.codex;
          }, what: 'both writes listed');

          expect(listed, [
            ('planner', AgentKind.codex),
            ('tester', AgentKind.codex),
            ('writer', AgentKind.claude),
          ]);
        },
      );

      test(
        'when your planner is saved on Codex from Roles and teams, '
        'then the next list has it on Codex.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(name: 'planner', agent: AgentKind.codex),
              body: 'You plan.',
            ),
          );

          final listed = await roles.list();

          expect(named(listed), [('planner', AgentKind.codex)]);
        },
      );

      test(
        'when atlas\'s tester moves to yours from Roles and teams, '
        'then the next list has it as yours alone.',
        () async {
          await roles.move(
            'tester',
            from: TemplatePlace.project,
            to: TemplatePlace.yours,
            project: '$root/atlas',
          );

          final listed = await roles.list(project: '$root/atlas');

          expect(
            [for (final role in listed) (role.name, role.place)],
            [
              ('planner', TemplatePlace.yours),
              ('tester', TemplatePlace.yours),
            ],
          );
        },
      );

      test(
        'when atlas leaves its folder, and another project\'s writer comes there, '
        'then the next list of that folder has the writer.',
        () async {
          roles.letGo('$root/atlas');
          await Directory('$root/atlas').rename('$root/harbor');
          await write('atlas/.agents/roles', 'writer', 'claude');

          final listed = await roles.list(project: '$root/atlas');

          expect(
            [for (final role in listed) role.name],
            ['planner', 'writer'],
          );
        },
      );
    },
  );

  group(
    'Given Roles and teams open on atlas, on a drive Windows writes too, its tester on Codex,',
    () {
      late Roles roles;
      late int told;

      setUp(() async {
        await write('atlas/.agents/roles', 'tester', 'codex');
        roles = rolesOf(heard: false);
        told = 0;
        final watching = roles
            .watch(project: '$root/atlas')
            .listen((_) => told++);
        addTearDown(watching.cancel);
        await until(() => told == 1, what: 'it to open');
      });

      test(
        'when an agent on Linux has the tester run on Claude, '
        'then it\'s told, and lists it so.',
        () async {
          await write('atlas/.agents/roles', 'tester', 'claude');
          await until(() => told > 1, what: 'the write told');

          final listed = await roles.list(project: '$root/atlas');

          expect(named(listed), [('tester', AgentKind.claude)]);
        },
      );

      test(
        'when the tester is saved on Claude from Roles and teams, '
        'then it\'s told, and lists it so.',
        () async {
          await roles.write(
            RoleTemplate(
              role: AgentRole(
                name: 'tester',
                agent: AgentKind.claude,
                place: TemplatePlace.project,
              ),
              body: 'You test.',
            ),
            project: '$root/atlas',
          );
          await until(() => told > 1, what: 'the save told');

          final listed = await roles.list(project: '$root/atlas');

          expect(named(listed), [('tester', AgentKind.claude)]);
        },
      );
    },
  );

  group(
    'Given your planner on Claude, and atlas\'s .agents/roles a file, as git writes a link on Windows,',
    () {
      late Roles roles;

      setUp(() async {
        await write('roles', 'planner', 'claude');
        final link = File('$root/atlas/.agents/roles');
        await link.parent.create(recursive: true);
        await link.writeAsString('../../roles');
        roles = rolesOf();
      });

      test(
        'when atlas\'s are listed, '
        'then your planner is there alone.',
        () async {
          final listed = await roles.list(project: '$root/atlas');

          expect(named(listed), [('planner', AgentKind.claude)]);
        },
      );

      test(
        'when Roles and teams opens on atlas, '
        'then it\'s told as it is for any project.',
        () async {
          final first = roles.watch(project: '$root/atlas').first;

          await expectLater(first, completes);
        },
      );
    },
  );

  test(
    'Given your planner on Claude, on a drive Windows writes too, whose watch hears nothing of it, listed, '
    'when a program of Windows has it run on Codex, '
    'then the next list has it on Codex.',
    () async {
      await write('roles', 'planner', 'claude');
      final roles = rolesOf(heard: false);
      await roles.list();
      await write('roles', 'planner', 'codex');

      final listed = await roles.list();

      expect(named(listed), [('planner', AgentKind.codex)]);
    },
  );
}
