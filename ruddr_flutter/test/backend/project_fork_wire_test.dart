import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show projectOfView;
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// Your fork beside its source on the wire (S673; github.md, *Which
// repository a project reads*): the door's two on the project, their counts
// of open PRs, and a pick of one, in made-up names.

/// harbor's id on the server.
const harbor = 3;

/// The source, and your fork of it.
const source = 'harbor-dev/harbor';
const fork = 'harbor-owner/harbor';

/// harbor as the server tells it: reading [reads], its folder holding both
/// repositories, gh reading your fork there.
wire.ProjectView harborReading(String reads) => wire.ProjectView(
  id: harbor,
  name: 'harbor',
  folder: '/home/you/code/harbor',
  palette: wire.ProjectPalette.blue,
  notes: 0,
  gitHub: reads,
  gitHubFork: wire.GitHubFork(source: source, fork: fork, ghDefault: fork),
);

void main() {
  test(
    'Given harbor as the server tells it, reading harbor-dev/harbor, '
    'and harbor-owner/harbor, your fork of it, which gh reads in its folder, '
    'when the app reads it, '
    'then it reads harbor-dev/harbor, with the two and gh\'s default beside it.',
    () {
      final project = projectOfView(harborReading(source));

      expect(
        (project.gitHub, project.gitHubFork),
        (source, const GitHubFork(source: source, fork: fork, ghDefault: fork)),
      );
    },
  );

  group('Given a server that has harbor with your fork beside its source,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test(
      'when the app asks how many PRs each has open, and GitHub gives 74 on the source and can\'t say on your fork, '
      'then it has 74 on harbor-dev/harbor, and no count on harbor-owner/harbor.',
      () async {
        api.openPullsOf[harbor] = [
          wire.RepositoryPulls(repository: source, open: 74),
          wire.RepositoryPulls(repository: fork),
        ];

        final counts = await backend.openPulls(const ProjectId(harbor));

        expect(counts, const [
          RepositoryPulls(source, open: 74),
          RepositoryPulls(fork, open: null),
        ]);
      },
    );

    test('when you pick harbor-owner/harbor, '
        'then the server is asked for it, and harbor reads it.', () async {
      api.pickedViews[harbor] = harborReading(fork);

      final picked = await backend.pickGitHub(const ProjectId(harbor), fork);

      expect(
        (api.calls.single.join(' '), picked.gitHub),
        ('pickGitHub 3 harbor-owner/harbor', fork),
      );
    });

    test('when you pick harbor-owner/harbor, and the server refuses it, '
        'then the pick fails with its words.', () async {
      const words = 'harbor has no fork beside its source on GitHub';
      api.pickRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: words,
      );

      final refused = await backend
          .pickGitHub(const ProjectId(harbor), fork)
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(switch (refused) {
        Refused(:final reason) => reason,
        _ => refused,
      }, 'Harbor has no fork beside its source on GitHub.');
    });
  });
}
