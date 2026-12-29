import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/fake_api.dart';

// The files of the roles and team templates on the wire (A569): the server's
// word that they changed, and a save of what was read, over it alone.

void main() {
  group("Given the app watching project 3's roles and teams,", () {
    late FakeApi api;
    late List<void> told;
    late bool ended;

    setUp(() {
      api = FakeApi();
      told = [];
      ended = false;
      final watch = ServerBackend(api)
          .watchRoles(project: const ProjectId(3))
          .listen(told.add, onDone: () => ended = true);
      addTearDown(watch.cancel);
    });

    test(
      'when the server says they changed, then something this app doesn\'t know, '
      'then it is told once.',
      () async {
        api.roleWatches.single
          ..add(wire.RolesEvent(kind: wire.RolesEventKind.changed))
          ..add(wire.RolesEvent(kind: wire.RolesEventKind.unknown));
        await pumpEventQueue();

        expect(told, hasLength(1));
      },
    );

    test('when the server is one from before it, '
        'then the watch ends, having told nothing.', () async {
      api.roleWatches.single.add(null);
      await pumpEventQueue();

      expect((told: told.length, ended: ended), (told: 0, ended: true));
    });
  });

  group("Given the server's reviewer, read, its file changed since,", () {
    late FakeApi api;
    late RoleFile read;

    setUp(() async {
      api = FakeApi()
        ..roleTemplate = wire.RoleTemplate(
          role: wire.AgentRole(name: 'reviewer', agent: wire.AgentKind.codex),
          body: 'You review.',
          version: 'a1b2',
          changedAt: DateTime.utc(2026, 11, 6, 17, 20),
        );
      read = await ServerBackend(api).roleFile('reviewer', TemplatePlace.yours);
      api.saveFailure = wire.AgentException(
        kind: wire.AgentErrorKind.changed,
        message: 'role reviewer changed since it was read',
      );
    });

    test(
      'when the app saves it with new instructions, '
      'then it gives back the version it read, and the refusal is that its file changed.',
      () async {
        Object? refusal;
        try {
          await ServerBackend(
            api,
          ).saveRole(read.copyWith(body: 'You review slowly.'));
        } on Object catch (error) {
          refusal = error;
        }

        final sent = api.calls.last[1]! as wire.RoleTemplate;
        expect(
          (version: sent.version, changed: refusal is FileChanged),
          (version: 'a1b2', changed: true),
        );
      },
    );
  });

  test(
    'Given a team template read at version c3d4, written on Nov 6 at 17:20, '
    'when the app reads it and saves it without its member, '
    'then it knows when it was written, and gives back its version.',
    () async {
      final writtenAt = DateTime.utc(2026, 11, 6, 17, 20);
      final api = FakeApi()
        ..teamTemplates = [
          wire.TeamTemplate(
            name: 'build',
            coordinator: wire.TeamTemplateAgent(agent: wire.AgentKind.claude),
            members: [wire.TeamTemplateAgent(role: 'reviewer')],
            about: '',
            version: 'c3d4',
            changedAt: writtenAt,
          ),
        ];
      final backend = ServerBackend(api);

      final read = (await backend.teams()).single;
      await backend.saveTeam(read.copyWith(members: []));

      final sent = api.calls.last[1]! as wire.TeamTemplate;
      expect(
        (at: read.changedAt, version: sent.version),
        (at: writtenAt, version: 'c3d4'),
      );
    },
  );
}
