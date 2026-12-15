import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../reviews/support/review_repos.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/executables.dart' show writeExecutable;
import '../support/tools_here.dart';
import '../team/support/team_support.dart';

/// Machine names the WSL distro the server runs in (S250; startup.md, The
/// app, on Windows): the Windows app's Start the WSL starts WSL in the
/// distro its server last named. It's the server's one reading of it
/// (S141): `WSL_DISTRO_NAME`, else, as under a service, which has none, the
/// root `wslpath -w /` names; a file's view and a review's name it too, for
/// Open in VS Code. Each runs the compiled server with a project of a
/// repository of its own, and the review of a chat started there.
void main() {
  /// A repository whose branch [branch] changes [path] from [base] to
  /// [head], checked out.
  Future<String> repositoryChanging(
    String path, {
    required String base,
    required String branch,
    required String head,
  }) async {
    final repository = await gitRepository();
    await commitChanges(
      repository,
      'docs: Name the sled',
      branch: 'main',
      at: '2026-11-20T08:00:00Z',
      files: {path: base},
    );
    await commitChanges(
      repository,
      'docs: Say where the sled runs',
      branch: branch,
      at: '2026-11-20T09:00:00Z',
      files: {path: head},
    );
    return repository;
  }

  /// A folder holding a `wslpath` that names WSL's root [root] for `-w /`,
  /// as WSL's own does, and fails for all else.
  Future<String> wslpathNaming(String root) async {
    final folder = await Directory.systemTemp.createTemp('wslpath.');
    addTearDown(() => folder.delete(recursive: true));
    writeExecutable(
      '${folder.path}/wslpath',
      '#!/bin/sh\n'
          '[ "\$1 \$2" = "-w /" ] || exit 1\n'
          "printf '%s\\n' '$root'\n",
    );
    return folder.path;
  }

  /// The compiled server with a project of [repository] and the review of
  /// a chat started there, its environment's `WSL_DISTRO_NAME` [distro]
  /// and its PATH [path]; and the project's id and the review's.
  Future<(StartedServer, int, int)> serverIn(
    String repository, {
    required String distro,
    required String path,
  }) async {
    final server = await StartedServer.start(
      entrypoint: 'test/fixtures/with_a_project.dart',
      environment: {
        'PROJECT_FOLDER': repository,
        'CHAT_REVIEW': 'yes',
        'RUDDR_GIT': toolHere(Tool.git)!,
        'RUDDR_SHELL': '/bin/sh',
        'PATH': path,
        'WSL_DISTRO_NAME': distro,
      },
    );
    addTearDown(server.stop);
    final written = File('${server.folder}/project');
    await until(() => written.existsSync());
    return (
      server,
      int.parse(await written.readAsString()),
      int.parse(await File('${server.folder}/review').readAsString()),
    );
  }

  /// What the app reads through [server]: its first machine, the view of
  /// [repository]'s [path] in [project] through Files, and review
  /// [review]'s view.
  Future<(Machine, FilesFile, ReviewView)> appReads(
    StartedServer server, {
    required int project,
    required String repository,
    required String path,
    required int review,
  }) async {
    final client = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(await server.appToken);
    addTearDown(client.close);
    final event = await untilDone(
      client.machine.watch().firstWhere((event) => event.machine != null),
      'the machine',
    );
    final file = await client.files.file(project, repository, path);
    final opened = await untilDone(
      client.reviews
          .get(review, true)
          .firstWhere((event) => event.view != null),
      'the review',
    );
    return (event.machine!, file, opened.view!);
  }

  group(
    'Given a repository whose branch "sledding" changes README.md from "Sled" to "Sled, on WSL", and the server started with a project of it and the review of a chat started there, in the WSL distro its environment\'s WSL_DISTRO_NAME names, "Ubuntu-S250", with no wslpath on its PATH,',
    () {
      late StartedServer server;
      late String repository;
      late int project;
      late int review;

      setUpAll(() async {
        repository = await repositoryChanging(
          'README.md',
          base: 'Sled\n',
          branch: 'sledding',
          head: 'Sled, on WSL\n',
        );
        (server, project, review) = await serverIn(
          repository,
          distro: 'Ubuntu-S250',
          path: '/no-programs-here',
        );
      });

      group(
        'when the app reads the machine, README.md through Files and the review,',
        () {
          late Machine machine;
          late FilesFile file;
          late ReviewView view;

          setUpAll(() async {
            (machine, file, view) = await appReads(
              server,
              project: project,
              repository: repository,
              path: 'README.md',
              review: review,
            );
          });

          test('then the machine names the distro "Ubuntu-S250".', () {
            expect(machine.wslDistro, 'Ubuntu-S250', reason: server.output);
          });

          test('then README.md\'s view names the same distro.', () {
            expect(file.wslDistro, 'Ubuntu-S250', reason: server.output);
          });

          test('then the review\'s view names the same distro.', () {
            expect(view.wslDistro, 'Ubuntu-S250', reason: server.output);
          });
        },
      );
    },
  );

  group(
    'Given a repository whose branch "sledding" changes README.md from "Sled" to "Sled, on WSL", and the server started with a project of it and the review of a chat started there, as a service in WSL, its environment\'s WSL_DISTRO_NAME empty, and the wslpath on its PATH naming WSL\'s root "\\\\wsl.localhost\\Debian-S250\\",',
    () {
      late StartedServer server;
      late String repository;
      late int project;
      late int review;

      setUpAll(() async {
        repository = await repositoryChanging(
          'README.md',
          base: 'Sled\n',
          branch: 'sledding',
          head: 'Sled, on WSL\n',
        );
        // Empty, as a service's environment has none: this test's own
        // WSL_DISTRO_NAME would come in otherwise.
        (server, project, review) = await serverIn(
          repository,
          distro: '',
          path: await wslpathNaming(r'\\wsl.localhost\Debian-S250\'),
        );
      });

      group(
        'when the app reads the machine, README.md through Files and the review,',
        () {
          late Machine machine;
          late FilesFile file;
          late ReviewView view;

          setUpAll(() async {
            (machine, file, view) = await appReads(
              server,
              project: project,
              repository: repository,
              path: 'README.md',
              review: review,
            );
          });

          test('then the machine names the distro "Debian-S250".', () {
            expect(machine.wslDistro, 'Debian-S250', reason: server.output);
          });

          test('then README.md\'s view names the same distro.', () {
            expect(file.wslDistro, 'Debian-S250', reason: server.output);
          });

          test('then the review\'s view names the same distro.', () {
            expect(view.wslDistro, 'Debian-S250', reason: server.output);
          });
        },
      );
    },
  );

  group(
    'Given a repository whose branch "sledding" changes README.md from "Sled" to "Sled, on WSL", and the server started with a project of it and the review of a chat started there, off WSL, its environment\'s WSL_DISTRO_NAME empty and no wslpath on its PATH,',
    () {
      late StartedServer server;
      late String repository;
      late int project;
      late int review;

      setUpAll(() async {
        repository = await repositoryChanging(
          'README.md',
          base: 'Sled\n',
          branch: 'sledding',
          head: 'Sled, on WSL\n',
        );
        // Empty, as WSL names none: this test's own WSL_DISTRO_NAME would
        // come in otherwise.
        (server, project, review) = await serverIn(
          repository,
          distro: '',
          path: '/no-programs-here',
        );
      });

      group(
        'when the app reads the machine, README.md through Files and the review,',
        () {
          late Machine machine;
          late FilesFile file;
          late ReviewView view;

          setUpAll(() async {
            (machine, file, view) = await appReads(
              server,
              project: project,
              repository: repository,
              path: 'README.md',
              review: review,
            );
          });

          test('then the machine names no distro.', () {
            expect(machine.wslDistro, isNull, reason: server.output);
          });

          test('then README.md\'s view names none either.', () {
            expect(file.wslDistro, isNull, reason: server.output);
          });

          test('then the review\'s view names none either.', () {
            expect(view.wslDistro, isNull, reason: server.output);
          });
        },
      );
    },
  );
}
