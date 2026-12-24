@Tags(['server'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';

import '../../../ruddr_server/test/support/github_stand_in.dart';
import '../support/fake_agents.dart';
import '../support/github_pulls.dart';
import '../support/local_servers.dart' show reachLoopback;
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// How long the server and its agents get for what a test waits on.
const _patience = Duration(seconds: 30);

/// [told]'s first word that [holds], within [_patience].
Future<T> _once<T>(Stream<T> told, bool Function(T each) holds) =>
    told.firstWhere(holds).timeout(_patience);

/// A project's pull request opened from its row, given to an agent and
/// taken back (github-prs/p3 A; github.md, *Pull requests, Collaborators*;
/// A439): the app's backend over a real server, which reads GitHub from its
/// stand-in on this machine (S618), over a scratch hc core whose login
/// shells find a fake Claude: `flutter test --tags server --run-skipped`.
void main() {
  late ScratchCore core;
  late GitHubStandIn github;
  late ServerBackend backend;

  setUpAll(() async {
    reachLoopback();
    core = await ScratchCore.start();
    addTearDown(core.stop);
    await installFakeClaude(core);
    github = await GitHubStandIn.start();
    addTearDown(github.close);
    final server = await StartedServer.start(
      core: core,
      environment: {...github.environment, 'RUDDR_GH': github.gh},
    );
    addTearDown(server.stop);
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    backend = ServerBackend(
      api,
      wait: (_) => const Duration(milliseconds: 200),
    );
    await pairAsDesktop(api);
  });

  /// The chats in your list once [holds] says so of them.
  Future<List<Chat>> chatsOnce(bool Function(List<Chat> chats) holds) =>
      _once(backend.watchChats(), holds);

  /// Starts the chat [name] in [folder], once its agent rests, ready.
  Future<Chat> chatIn(String folder, {required String name}) async {
    final id = await backend.launch(
      kind: AgentKind.claude,
      folder: folder,
      task: 'Read the docs.',
      seed: 'ab72',
      name: name,
    );
    bool ready(Chat chat) =>
        chat.id == id && chat.agentId != null && chat.word == 'idle';
    return (await chatsOnce((chats) => chats.any(ready))).firstWhere(ready);
  }

  /// PR [number] of [project] as its row in the project's PRs has it.
  Future<PullRequest> pullOf(ProjectId project, int number) async =>
      (await _once(
        backend.watchPullRequests(project),
        (pulls) => pulls.read,
      )).rows.singleWhere((pull) => pull.number == number);

  /// Review [page]'s row among the app's pages, once [chat] holds it, or no
  /// chat for null.
  Future<AgentPage> rowOnce(PageId page, {required ChatId? heldBy}) async {
    bool held(AgentPage row) => row.id == page && row.chat == heldBy;
    return (await _once(
      backend.watchAgentPages(),
      (rows) => rows.any(held),
    )).firstWhere(held);
  }

  /// Review [page]'s files, by their paths, once it's read.
  Future<List<String>> filesOf(PageId page) async => [
    for (final file in (await _once(
      backend.watchReview(page),
      (review) => review.files.isNotEmpty,
    )).files)
      file.path,
  ];

  /// The terminals the core holds alive, by their addresses.
  Future<Set<String>> terminals() async => {
    for (final each in (await core.hc(['ls']))['terminals']! as List)
      (each as Map)['address'] as String,
  };

  group(
    "Given harbor, a project of yours on harbor-dev/harbor, whose PR #4 of lib/moor.dart marina, no member there, opened, and Docs pass, a chat of harbor's,",
    () {
      late Chat docsPass;

      setUpAll(() async {
        final folder = '${core.home}/harbor';
        await putPull(
          github,
          folder: folder,
          repository: 'harbor-dev/harbor',
          number: 4,
          title: 'Moor the boats',
          author: 'marina',
          association: 'NONE',
          path: 'lib/moor.dart',
          before: 'const moored = false;\n',
          text: 'const moored = true;\n',
        );
        docsPass = await chatIn(folder, name: 'Docs pass');
      });

      group(
        'when you open PR #4 from Community, give it to a new reviewer, and undo that,',
        () {
          late PullRequestLane lane;
          late List<String> files;
          late AgentPage opened;
          late AgentPage given;
          late Chat reviewer;
          late Set<String> whileGiven;
          late AgentPage undone;
          late List<Chat> left;
          late Set<String> afterUndo;

          setUpAll(() async {
            final harbor = docsPass.projectId!;
            lane = (await pullOf(harbor, 4)).lane;
            final page = (await backend.openPull(harbor, 4)).id;
            opened = await rowOnce(page, heldBy: null);
            files = await filesOf(page);

            final started = await backend.startReviewer(
              page,
              kind: AgentKind.claude,
              ask: 'Review #4: read its change.',
              seed: 'ab90',
            );
            given = await rowOnce(page, heldBy: started);
            bool runs(Chat chat) => chat.id == started && chat.agentId != null;
            reviewer = (await chatsOnce(
              (chats) => chats.any(runs),
            )).firstWhere(runs);
            whileGiven = await terminals();

            await backend.takeReviewBack(page);
            undone = await rowOnce(page, heldBy: null);
            left = await chatsOnce(
              (chats) => chats.every((chat) => chat.id != started),
            );
            afterUndo = await terminals();
          });

          test("then its review opened as no chat's, on its change.", () {
            expect(
              {'lane': lane, 'chat': opened.chat, 'files': files},
              {
                'lane': PullRequestLane.community,
                'chat': null,
                'files': ['lib/moor.dart'],
              },
            );
          });

          test(
            "then its review's row named the new reviewer, a chat of harbor's named after the PR.",
            () {
              expect(
                (given.chat, reviewer.name, reviewer.projectId),
                (reviewer.id, 'Moor the boats', docsPass.projectId),
              );
            },
          );

          test(
            "then the reviewer's agent, which ran, is stopped, and its chat gone from your list.",
            () {
              expect(
                {
                  'ran': whileGiven.contains(reviewer.agentId),
                  'runs': afterUndo.contains(reviewer.agentId),
                  'chats': [
                    for (final chat in left)
                      if (chat.projectId == docsPass.projectId) chat.name,
                  ],
                },
                {
                  'ran': true,
                  'runs': false,
                  'chats': ['Docs pass'],
                },
              );
            },
          );

          test("then its review's row is as it was once opened.", () {
            expect(undone, opened);
          });
        },
      );
    },
  );

  group(
    "Given tide, a project of yours on tide-dev/tide, whose PR #7 of lib/table.dart marina, no member there, opened, and Tide tables, a chat of tide's,",
    () {
      late Chat tideTables;

      setUpAll(() async {
        final folder = '${core.home}/tide';
        await putPull(
          github,
          folder: folder,
          repository: 'tide-dev/tide',
          number: 7,
          title: 'Read a table by its port',
          author: 'marina',
          association: 'NONE',
          path: 'lib/table.dart',
          before: 'const port = 0;\n',
          text: 'const port = 1;\n',
        );
        tideTables = await chatIn(folder, name: 'Tide tables');
      });

      group('when you open PR #7, give it to Tide tables, and undo that,', () {
        late AgentPage opened;
        late AgentPage given;
        late AgentPage undone;
        late List<Chat> left;
        late Set<String> afterUndo;

        setUpAll(() async {
          final page = (await backend.openPull(tideTables.projectId!, 7)).id;
          opened = await rowOnce(page, heldBy: null);

          await backend.giveReview(
            page,
            tideTables.id,
            'Review #7: read its change.',
          );
          given = await rowOnce(page, heldBy: tideTables.id);

          await backend.takeReviewBack(page);
          undone = await rowOnce(page, heldBy: null);
          left = await chatsOnce((_) => true);
          afterUndo = await terminals();
        });

        test("then its review's row named Tide tables.", () {
          expect((opened.chat, given.chat), (null, tideTables.id));
        });

        test("then its review's row is as it was once opened.", () {
          expect(undone, opened);
        });

        test('then Tide tables stays in your list, its agent running.', () {
          expect(
            (
              left.any((chat) => chat.id == tideTables.id),
              afterUndo.contains(tideTables.agentId),
            ),
            (true, true),
          );
        });
      });
    },
  );
}
