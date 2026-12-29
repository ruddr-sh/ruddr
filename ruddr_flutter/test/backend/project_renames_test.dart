import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'project_colours_test.dart'
    show orange, projectChanged, projectsSnapshot;
import 'projects_test.dart' show pebbleSyncView;
import 'server_backend_test.dart' show backendOver;

// A project's rename over the server (A111; S129's projects.rename and its
// view's renaming).

/// pebble_sync as the server keeps it once it moved to sync_engine.
wire.ProjectView syncEngineView() => pebbleSyncView(
  name: 'sync_engine',
).copyWith(folder: '/home/you/code/sync_engine');

void main() {
  group('Given pebble_sync, followed by the app,', () {
    late FakeApi api;
    late ServerBackend backend;
    late Heard<List<Project>> projects;

    setUp(() async {
      api = FakeApi()..projectViews = [pebbleSyncView()];
      backend = backendOver(api);
      projects = Heard(backend.watchProjects());
      await projects.next;
      await api.tellProjects(projectsSnapshot([pebbleSyncView()]));
    });

    test('when its stream says it renames to sync_engine, '
        'then the app has it renaming to sync_engine.', () async {
      final told = projects.next;
      await api.tellProjects(
        projectChanged(
          pebbleSyncView().copyWith(
            renaming: wire.ProjectRenaming(name: 'sync_engine', waiting: false),
          ),
        ),
      );

      expect(
        (await told).single.renaming,
        const ProjectRenaming(name: 'sync_engine'),
      );
    });

    test('when its stream says it waits to rename to sync_engine, '
        'then the app has it waiting to rename.', () async {
      final told = projects.next;
      await api.tellProjects(
        projectChanged(
          pebbleSyncView().copyWith(
            renaming: wire.ProjectRenaming(name: 'sync_engine', waiting: true),
          ),
        ),
      );

      expect(
        (await told).single.renaming,
        const ProjectRenaming(name: 'sync_engine', waiting: true),
      );
    });

    test(
      'when its stream says it waits to rename to sync_engine once A126 and L190\'s land ends, '
      'then the app has it waiting for that land.',
      () async {
        final told = projects.next;
        await api.tellProjects(
          projectChanged(
            pebbleSyncView().copyWith(
              renaming: wire.ProjectRenaming(
                name: 'sync_engine',
                waiting: true,
                waitsFor: wire.FolderWorkView(
                  kind: wire.FolderWorkKind.land,
                  units: ['A126', 'L190'],
                ),
              ),
            ),
          ),
        );

        expect(
          (await told).single.renaming,
          const ProjectRenaming(
            name: 'sync_engine',
            waiting: true,
            waitsFor: FolderWork(FolderWorkKind.land, ['A126', 'L190']),
          ),
        );
      },
    );

    test('when it is renamed sync_engine here, '
        'then the server is asked to rename project 5 sync_engine.', () async {
      api.renamedViews[5] = syncEngineView();

      await backend.renameProject(const ProjectId(5), 'sync_engine');

      expect(api.calls, [
        ['renameProject', 5, 'sync_engine'],
      ]);
    });

    test(
      'when it is renamed sync_engine here, '
      'then the app lists it as sync_engine, in its new folder, as the server answers, before its stream says so.',
      () async {
        api.renamedViews[5] = syncEngineView();

        final told = projects.next;
        await backend.renameProject(const ProjectId(5), 'sync_engine');

        expect(
          (await told).single,
          const Project(
            id: ProjectId(5),
            name: 'sync_engine',
            folder: '/home/you/code/sync_engine',
            palette: ProjectPalette.purple,
          ),
        );
      },
    );

    test(
      'when it is renamed sync_engine here, its stream saying it renames while the server moves it, '
      'then the app lists it as sync_engine, in its new folder, as the server answers, before its stream says it moved.',
      () async {
        final moving = Completer<void>();
        api
          ..renamedViews[5] = syncEngineView()
          ..holdRename = moving;

        final renamed = backend.renameProject(
          const ProjectId(5),
          'sync_engine',
        );
        await api.tellProjects(
          projectChanged(
            pebbleSyncView().copyWith(
              renaming: wire.ProjectRenaming(
                name: 'sync_engine',
                waiting: false,
              ),
            ),
          ),
        );
        moving.complete();
        await renamed;
        // What the app lists reaches its watch after the answer.
        await pumpEventQueue();

        expect(
          projects.said.last.single,
          const Project(
            id: ProjectId(5),
            name: 'sync_engine',
            folder: '/home/you/code/sync_engine',
            palette: ProjectPalette.purple,
          ),
        );
      },
    );

    test(
      'when it is renamed sync_engine here, its stream saying it moved and then orange picked on another device, before the server answers the rename, '
      'then the app keeps it in orange once the answer comes.',
      () async {
        final moving = Completer<void>();
        api
          ..renamedViews[5] = syncEngineView()
          ..holdRename = moving;

        final renamed = backend.renameProject(
          const ProjectId(5),
          'sync_engine',
        );
        await api.tellProjects(projectChanged(syncEngineView()));
        await api.tellProjects(
          projectChanged(syncEngineView().copyWith(color: '#e0773a')),
        );
        moving.complete();
        await renamed;
        // What the app lists reaches its watch after the answer.
        await pumpEventQueue();

        expect(
          projects.said.last.single.palette,
          const ProjectPalette.of(orange),
        );
      },
    );
  });

  test('Given pebble_sync, its folder ~/code/sync_engine taken, '
      'when it is renamed sync_engine, '
      "then the rename is refused in the server's words.", () async {
    final api = FakeApi()
      ..renameRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'nothing moved: /srv/code/sync_engine is there already',
        says:
            "There's a folder named sync_engine there already. Pick another "
            'name.',
      );

    final refusal = backendOver(
      api,
    ).renameProject(const ProjectId(5), 'sync_engine');

    await expectLater(
      refusal,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          "There's a folder named sync_engine there already. Pick another "
              'name.',
        ),
      ),
    );
  });
}
