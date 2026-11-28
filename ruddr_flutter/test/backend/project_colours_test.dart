import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'projects_test.dart'
    show pebbleSyncView, retryFixInPebbleSync, retryNote;
import 'server_backend_test.dart' show backendOver, snapshotOf;

// A project of your own over the server (A94; S106's projects.watch, make,
// setColor, folders and complete).

/// Cyan, as a swatch has it.
const cyan = Color(0xFF1C8DB5);

/// Orange, as a swatch has it.
const orange = Color(0xFFE0773A);

/// pebble_sync as the server keeps it once [color] was picked for it.
wire.ProjectView pebbleSyncIn(String color, {int notes = 0}) =>
    pebbleSyncView(notes: notes).copyWith(color: color);

/// weather_app as New project made it: project 6, its colour [color].
wire.ProjectView weatherAppView({String color = '#e0773a'}) => wire.ProjectView(
  id: 6,
  name: 'weather_app',
  folder: '/home/you/code/weather_app',
  palette: wire.ProjectPalette.warm,
  color: color,
  notes: 0,
);

/// Every project, as the projects' stream starts.
wire.ProjectEvent projectsSnapshot(List<wire.ProjectView> projects) =>
    wire.ProjectEvent(kind: wire.ProjectEventKind.snapshot, projects: projects);

/// [project] as it is now, as the projects' stream tells it.
wire.ProjectEvent projectChanged(wire.ProjectView project) =>
    wire.ProjectEvent(kind: wire.ProjectEventKind.changed, project: project);

void main() {
  group('Given pebble_sync in purple, followed by the app,', () {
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

    test('when its stream says cyan was picked for it on another device, '
        "then the app draws it in cyan's five shades.", () async {
      final told = projects.next;
      await api.tellProjects(projectChanged(pebbleSyncIn('#1c8db5')));

      expect((await told).single.palette, const ProjectPalette.of(cyan));
    });

    test('when its stream says weather_app was made, '
        'then the app lists it after pebble_sync.', () async {
      final told = projects.next;
      await api.tellProjects(projectChanged(weatherAppView()));

      expect((await told).map((project) => project.name), [
        'pebble_sync',
        'weather_app',
      ]);
    });

    test('when cyan is picked for it here, '
        'then the server is asked to keep #1c8db5 for project 5.', () async {
      api.colouredViews[5] = pebbleSyncIn('#1c8db5');

      await backend.setProjectColour(const ProjectId(5), cyan);

      expect(api.calls, [
        ['setProjectColor', 5, '#1c8db5'],
      ]);
    });

    test(
      'when cyan is picked for it here, '
      'then the app draws it in cyan as the server answers, before its stream says so.',
      () async {
        api.colouredViews[5] = pebbleSyncIn('#1c8db5');

        final told = projects.next;
        await backend.setProjectColour(const ProjectId(5), cyan);

        expect((await told).single.palette, const ProjectPalette.of(cyan));
      },
    );

    test(
      'when cyan is picked for it here, and its stream tells cyan and after it orange picked on another device, before the server answers the pick, '
      'then the app keeps it in orange once the answer comes.',
      () async {
        api
          ..colouredViews[5] = pebbleSyncIn('#1c8db5')
          ..holdColour = Completer<void>();

        final picked = backend.setProjectColour(const ProjectId(5), cyan);
        await api.tellProjects(projectChanged(pebbleSyncIn('#1c8db5')));
        await api.tellProjects(projectChanged(pebbleSyncIn('#e0773a')));
        api.holdColour!.complete();
        await picked;
        await pumpEventQueue();

        expect(
          projects.said.last.single.palette,
          const ProjectPalette.of(orange),
        );
      },
    );

    test(
      'when its stream says cyan, and then a listing that still says purple comes, '
      'then the app keeps it in cyan, with the listing\'s count of its notes.',
      () async {
        await api.tellProjects(projectChanged(pebbleSyncIn('#1c8db5')));
        api.projectViews = [pebbleSyncView(notes: 1)];

        final relisted = projects.next;
        await backend.saveNote(retryNote());
        final listed = (await relisted).single;

        expect(
          (listed.palette, listed.notes),
          (const ProjectPalette.of(cyan), 1),
        );
      },
    );
  });

  group('Given Retry fix listed in pebble_sync, in purple,', () {
    late FakeApi api;
    late Heard<List<Chat>> lists;

    setUp(() async {
      api = FakeApi()..projectViews = [pebbleSyncView()];
      lists = Heard(backendOver(api).watchChats());
      api.send(snapshotOf([retryFixInPebbleSync()]));
      await lists.next;
      await api.tellProjects(projectsSnapshot([pebbleSyncView()]));
    });

    test(
      'when the projects\' stream says cyan was picked for pebble_sync, '
      "then Retry fix is drawn in cyan's five shades, as a change of its row rather than every chat listed again.",
      () async {
        final told = lists.next;
        await api.tellProjects(projectChanged(pebbleSyncIn('#1c8db5')));
        final listed = await told;

        expect(
          (listed.single.palette, (listed as ChatListing).resync),
          (const ProjectPalette.of(cyan), false),
        );
      },
    );
  });

  group('Given a server that has pebble_sync, followed by the app,', () {
    late FakeApi api;
    late ServerBackend backend;
    late Heard<List<Project>> projects;

    setUp(() async {
      api = FakeApi()
        ..projectViews = [pebbleSyncView()]
        ..madeViews['/home/you/code/weather_app'] =
            weatherAppView();
      backend = backendOver(api);
      projects = Heard(backend.watchProjects());
      await projects.next;
    });

    test(
      'when New project makes weather_app in orange, '
      'then the server is asked for its folder, its name and #e0773a.',
      () async {
        await backend.makeProject(
          '/home/you/code/weather_app',
          name: 'weather_app',
          colour: orange,
        );

        expect(api.calls, [
          [
            'makeProject',
            '/home/you/code/weather_app',
            'weather_app',
            '#e0773a',
          ],
        ]);
      },
    );

    test(
      'when New project makes weather_app in orange, '
      'then the app lists it at once, after pebble_sync, in orange.',
      () async {
        final told = projects.next;
        await backend.makeProject(
          '/home/you/code/weather_app',
          name: 'weather_app',
          colour: orange,
        );
        final listed = await told;

        expect(
          [for (final project in listed) (project.name, project.palette)],
          [
            ('pebble_sync', ProjectPalette.purple),
            ('weather_app', const ProjectPalette.of(orange)),
          ],
        );
      },
    );

    test(
      'when New project asks for a folder the server finds none at, '
      "then it is refused as no folder there, in the server's words.",
      () async {
        api.makeRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.notFound,
          message: 'no folder at ~/Codes/nowhere',
        );

        final refused = backend.makeProject(
          '~/Codes/nowhere',
          name: 'nowhere',
          colour: orange,
        );

        await expectLater(
          refused,
          throwsA(
            isA<NoFolder>().having(
              (refusal) => refusal.reason,
              'reason',
              'no folder at ~/Codes/nowhere',
            ),
          ),
        );
      },
    );

    test(
      'when New project makes weather_app in orange, making its folder, as you confirmed it, '
      'then the server is asked to make its folder too.',
      () async {
        await backend.makeProject(
          '/home/you/code/weather_app',
          name: 'weather_app',
          colour: orange,
          makeFolder: true,
        );

        expect(api.calls, [
          [
            'makeProject',
            '/home/you/code/weather_app',
            'weather_app',
            '#e0773a',
            'makeFolder: true',
          ],
        ]);
      },
    );

    test("when New project's folders are read, "
        "then they are the server's, each by its name and folder.", () async {
      api.folderViews = [
        wire.ProjectFolder(
          name: 'weather_app',
          folder: '/home/you/code/weather_app',
        ),
      ];

      final folders = await backend.projectFolders();

      expect(folders, const [
        ProjectFolder(
          name: 'weather_app',
          folder: '/home/you/code/weather_app',
        ),
      ]);
    });

    test('when the folders under ~/Codes/sk are asked for, '
        "then they are the server's, as it writes them.", () async {
      api.completions['~/Codes/sk'] = ['~/Codes/sketches', '~/Codes/skyline'];

      final completions = await backend.completeFolder('~/Codes/sk');

      expect(completions, ['~/Codes/sketches', '~/Codes/skyline']);
    });
  });
}
