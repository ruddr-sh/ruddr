import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'project_colours_test.dart'
    show projectChanged, projectsSnapshot, weatherAppView;
import 'projects_test.dart' show pebbleSyncView;
import 'server_backend_test.dart' show backendOver;

// A project put away, deleted, or pointed at its new folder, over the server
// (A631; S837's projects.archive, reopen, deletion, delete, folderFits and
// pointAt, and its view's archivedAt and gone).

void main() {
  group('Given pebble_sync and weather_app, followed by the app,', () {
    late FakeApi api;
    late ServerBackend backend;
    late Heard<List<Project>> projects;

    setUp(() async {
      api = FakeApi()..projectViews = [pebbleSyncView(), weatherAppView()];
      backend = backendOver(api);
      projects = Heard(backend.watchProjects());
      await projects.next;
      await api.tellProjects(
        projectsSnapshot([pebbleSyncView(), weatherAppView()]),
      );
    });

    test('when its stream says weather_app was archived, '
        'then the app has it archived then.', () async {
      final at = DateTime.utc(2026, 11, 6, 14, 10);
      final told = projects.next;
      await api.tellProjects(
        projectChanged(weatherAppView().copyWith(archivedAt: at)),
      );

      expect(
        [for (final project in await told) project.archivedAt],
        [null, at],
      );
    });

    test(
      "when its stream says weather_app's folder is gone, the same repository found, "
      'then the app has where it is, and that a link stays.',
      () async {
        final told = projects.next;
        await api.tellProjects(
          projectChanged(
            weatherAppView().copyWith(
              gone: wire.ProjectGone(
                foundAt: '/home/you/Books/weather_app',
                leavesLink: true,
              ),
            ),
          ),
        );

        expect(
          (await told).last.gone,
          const FolderGone(foundAt: '/home/you/Books/weather_app'),
        );
      },
    );

    test(
      'when its stream tells every project again without weather_app, as it was deleted, '
      'then the app lists it no more.',
      () async {
        final told = projects.next;
        await api.tellProjects(projectsSnapshot([pebbleSyncView()]));

        expect(
          [for (final project in await told) project.name],
          ['pebble_sync'],
        );
      },
    );

    test('when weather_app is pointed at a folder, '
        'then the app has it there as the server answers.', () async {
      api.pointedViews['~/Books/weather_app'] = weatherAppView().copyWith(
        folder: '/home/you/Books/weather_app',
      );
      final told = projects.next;

      await backend.pointProjectAt(const ProjectId(6), '~/Books/weather_app');

      expect((await told).last.folder, '/home/you/Books/weather_app');
    });

    test(
      'when weather_app is pointed at a folder with your yes to the sam/weather_app it holds, '
      'then the server is told which repository the yes was to.',
      () async {
        api.pointedViews['~/Books/weather_app'] = weatherAppView().copyWith(
          folder: '/home/you/Books/weather_app',
        );

        await backend.pointProjectAt(
          const ProjectId(6),
          '~/Books/weather_app',
          yes: 'github.com/sam/weather_app',
        );

        expect(api.calls.last, [
          'pointProjectAt',
          6,
          '~/Books/weather_app',
          'github.com/sam/weather_app',
        ]);
      },
    );
  });

  test(
    'Given a server that counts 3 chats, 14 decisions, 6 pages and 9 notes in weather_app, '
    'when the app asks what goes with it, '
    'then it has those counts.',
    () async {
      final api = FakeApi()
        ..deletions[6] = wire.ProjectDeletion(
          chats: 3,
          decisions: 14,
          pages: 6,
          notes: 9,
        );

      final counted = await backendOver(
        api,
      ).projectDeletion(const ProjectId(6));

      expect(
        counted,
        const ProjectDeletion(chats: 3, decisions: 14, pages: 6, notes: 9),
      );
    },
  );

  test(
    'Given a server that finds sam/weather_app, another repository, in ~/Books/weather_app, '
    'when the app asks how that folder fits weather_app, '
    'then it can be taken, once you say yes to what it holds.',
    () async {
      final api = FakeApi()
        ..folderFit['~/Books/weather_app'] = wire.ProjectFit(
          there: true,
          same: false,
          asks: '~/Books/weather_app is sam/weather_app, not ana/weather_app.',
          holds: 'github.com/sam/weather_app',
        );

      final fit = await backendOver(
        api,
      ).folderFits(const ProjectId(6), '~/Books/weather_app');

      expect(
        (takes: fit.takes, fit: fit),
        (
          takes: true,
          fit: const FolderFit(
            asks:
                '~/Books/weather_app is sam/weather_app, not ana/weather_app.',
            holds: 'github.com/sam/weather_app',
          ),
        ),
      );
    },
  );

  test('Given a server that refuses to archive weather_app as a chat of it starts, '
      'when it is archived, '
      "then it is refused in the server's words for you.", () async {
    final api = FakeApi()
      ..projectActRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'chat 8 is starting',
        says:
            "One of its agents is starting. Archive weather_app once it's ready.",
      );

    final refusal = backendOver(api).archiveProject(const ProjectId(6));

    await expectLater(
      refusal,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          "One of its agents is starting. Archive weather_app once it's ready.",
        ),
      ),
    );
  });
}
