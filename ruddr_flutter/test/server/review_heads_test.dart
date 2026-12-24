@Tags(['server'])
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/checkout.dart';
import '../support/fake_agents.dart';
import '../support/local_servers.dart' show reachLoopback;
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// How long the server and its agent get for what a test waits on.
const _patience = Duration(seconds: 30);

/// A review of a chat's work as its commits come (A475; S665), each new head
/// told by what moved: the app's backend over a real server, over a scratch
/// hc core whose login shells find a fake Claude:
/// `flutter test --tags server --run-skipped`.
void main() {
  late ScratchCore core;
  late ServerBackend backend;

  setUpAll(() async {
    reachLoopback();
    core = await ScratchCore.start();
    addTearDown(core.stop);
    await installFakeClaude(core);
    final server = await StartedServer.start(core: core);
    addTearDown(server.stop);
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    backend = ServerBackend(
      api,
      wait: (_) => const Duration(milliseconds: 200),
    );
    await pairAsDesktop(api);
  });

  /// Starts a chat in [folder], once its agent rests, ready.
  Future<ChatId> chatIn(String folder) async {
    final id = await backend.launch(
      kind: AgentKind.claude,
      folder: folder,
      task: 'Read the docs.',
      seed: 'ab72',
      name: 'Mooring',
    );
    await backend
        .watchChats()
        .firstWhere(
          (chats) => chats.any(
            (chat) =>
                chat.id == id && chat.agentId != null && chat.word == 'idle',
          ),
        )
        .timeout(_patience);
    return id;
  }

  group(
    "Given the review of a chat's work, lib/moor.dart and lib/tide.dart changed by one commit and lib/rope.dart by the next, followed by the app,",
    () {
      late Checkout git;
      late PageId page;
      late StreamIterator<Review> followed;
      late Review opened;

      /// The review the app follows, once [subject]'s is its last commit and
      /// nothing waits to be committed, and as an app that opens it then is
      /// told it whole.
      Future<({Review followed, Review whole})> atHead(String subject) async {
        bool at(Review review) =>
            review.commits.isNotEmpty && review.commits.last.subject == subject;
        final whole = await backend
            .watchReview(page)
            .firstWhere(at)
            .timeout(
              _patience,
              onTimeout: () => fail(
                'the review never came to "$subject": it holds '
                '${[for (final commit in followed.current.commits) commit.subject]}',
              ),
            );
        while (!at(followed.current) || followed.current != whole) {
          if (!await followed.moveNext().timeout(
            _patience,
            onTimeout: () => false,
          )) {
            break;
          }
        }
        return (followed: followed.current, whole: whole);
      }

      setUpAll(() async {
        final folder = '${core.home}/harbor';
        await Directory(folder).create(recursive: true);
        git = Checkout(folder);
        await git(['init', '-q', '-b', 'main']);
        // What the fake Claude leaves in its folder is no work of the chat's.
        await git.write(
          '.git/info/exclude',
          'launch.args\ntranscript.path\ns-*.jsonl\n',
        );
        for (final name in ['moor', 'rope', 'tide']) {
          await git.write('lib/$name.dart', 'const $name = 0;\n');
        }
        await git.commit('chore: Lay it out');
        await git(['checkout', '-q', '-b', 'mooring']);
        await git.write('lib/moor.dart', 'const moor = 1;\n');
        // Like no other file's change: one made in two files moves with
        // either of them (S201).
        await git.write('lib/tide.dart', "const tide = 'high';\n");
        await git.commit('feat: Moor by the tide');
        await git.write('lib/rope.dart', 'const rope = 1;\n');
        await git.commit('feat: Coil the rope');

        page = await backend.openReview(await chatIn(folder));
        followed = StreamIterator(backend.watchReview(page));
        addTearDown(followed.cancel);
        await followed.moveNext().timeout(_patience);
        opened = (await atHead('feat: Coil the rope')).followed;
      });

      group(
        'when a commit changes lib/moor.dart, one adds lib/anchor.dart, one puts lib/rope.dart back, and a rewrite makes them all one,',
        () {
          late ({Review followed, Review whole}) changed;
          late ({Review followed, Review whole}) added;
          late ({Review followed, Review whole}) back;
          late ({Review followed, Review whole}) rewritten;

          setUpAll(() async {
            await git.write('lib/moor.dart', 'const moor = 2;\n');
            await git.commit('fix: Moor again');
            changed = await atHead('fix: Moor again');

            await git.write('lib/anchor.dart', 'const anchor = 1;\n');
            await git.commit('feat: Drop an anchor');
            added = await atHead('feat: Drop an anchor');

            await git.write('lib/rope.dart', 'const rope = 0;\n');
            await git.commit('fix: Leave the rope');
            back = await atHead('fix: Leave the rope');

            await git(['reset', '-q', '--soft', 'main']);
            await git.commit('feat: Moor and anchor');
            rewritten = await atHead('feat: Moor and anchor');
          });

          test(
            'then at each head the app holds the review an app that opens it there is told whole.',
            () {
              expect(
                [
                  for (final (:followed, whole: _) in [
                    changed,
                    added,
                    back,
                    rewritten,
                  ])
                    (followed, _pushed(followed)),
                ],
                [
                  for (final (followed: _, :whole) in [
                    changed,
                    added,
                    back,
                    rewritten,
                  ])
                    (whole, _pushed(whole)),
                ],
              );
            },
          );

          test('then its files are those each commit left changed.', () {
            expect(
              [
                for (final (:followed, whole: _) in [
                  changed,
                  added,
                  back,
                  rewritten,
                ])
                  [for (final file in followed.files) file.path].join(' '),
              ],
              [
                'lib/moor.dart lib/rope.dart lib/tide.dart',
                'lib/anchor.dart lib/moor.dart lib/rope.dart lib/tide.dart',
                'lib/anchor.dart lib/moor.dart lib/tide.dart',
                'lib/anchor.dart lib/moor.dart lib/tide.dart',
              ],
            );
          });

          test(
            'then a file no commit touched is the one it held, told once.',
            () {
              ReviewFile tide(Review review) =>
                  review.files.singleWhere((f) => f.path == 'lib/tide.dart');

              expect(
                {
                  for (final (name, review) in [
                    ('changed', changed.followed),
                    ('added', added.followed),
                    ('back', back.followed),
                  ])
                    name: identical(tide(review), tide(opened)),
                },
                {'changed': true, 'added': true, 'back': true},
              );
            },
          );
        },
      );
    },
  );
}

/// The commits each force push of [review] replaced, by their subjects, which
/// its own equality leaves out.
String _pushed(Review review) => [
  for (final push in review.pushes)
    [for (final commit in push.replaced) commit.subject].join(', '),
].join(' / ');
