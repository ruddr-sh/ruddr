import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/folders.dart';

/// A folder as Windows names it, pasted where you type one (L697): a server
/// in WSL takes it as WSL reaches it, and any other says what a folder looks
/// like on its machine. What `wslpath` answers is made up, as no machine but
/// Windows' has it.
void main() {
  withServerpod('A folder as Windows names it', (builder, _) {
    ProjectService projectsOn({
      String? home,
      required Future<String?> Function(String windows) fromWindows,
    }) => ProjectService(
      withSession: <T>(action) => action(builder.build()),
      home: home,
      fromWindows: fromWindows,
      environment: scratchGit,
    );

    group(
      r'Given a server in WSL, which reaches C:\Users\you\shop at a folder "shop", "shop-old" beside it,',
      () {
        late ProjectService projects;
        late String shop;

        setUpAll(() async {
          final ana = await scratchFolder('Ana');
          shop = '$ana/shop';
          await Directory(shop).create();
          await Directory('$ana/shop-old').create();
          projects = projectsOn(
            fromWindows: (windows) async => switch (windows) {
              r'C:\Users\you\shop' => shop,
              r'\\wsl.localhost\Ubuntu\home\ana\shop' => shop,
              _ => null,
            },
          );
          await projects.start();
        });

        test(
          r'when C:\Users\you\shop is pasted, '
          'then it reads as the folder shop.',
          () async {
            expect(await projects.folderHere(r'C:\Users\you\shop'), shop);
          },
        );

        test(
          'when it is pasted in quotes, as Explorer copies it, '
          'then it reads as the folder shop.',
          () async {
            expect(await projects.folderHere(r'"C:\Users\you\shop"'), shop);
          },
        );

        test(
          "when shop is pasted by WSL's own name in Windows, "
          'then it reads as the folder shop.',
          () async {
            expect(
              await projects.folderHere(
                r'\\wsl.localhost\Ubuntu\home\ana\shop',
              ),
              shop,
            );
          },
        );

        test(
          r'when a folder on a drive WSL does not mount, Q:\shop, is pasted, '
          'then it stays as pasted.',
          () async {
            expect(await projects.folderHere(r'Q:\shop'), r'Q:\shop');
          },
        );

        test(
          r'when C:\Users\you\shop is completed, '
          'then the folders that begin so answer, as the server reaches them.',
          () async {
            expect(
              await projects.complete(r'C:\Users\you\shop'),
              [shop, '$shop-old'],
            );
          },
        );

        test(
          r'when New project makes a project of C:\Users\you\shop, '
          'then its folder is shop.',
          () async {
            final made = await projects.make(r'C:\Users\you\shop', name: '');

            expect((made.folder, made.name), (shop, 'shop'));
          },
        );
      },
    );

    test(
      'Given a server on a Mac, its home /Users/you, '
      r'when New project is asked for C:\Users\you\shop, '
      'then it is refused, saying what a folder looks like there.',
      () async {
        final projects = projectsOn(
          home: '/Users/you',
          fromWindows: (_) async => null,
        );
        await projects.start();

        await expectLater(
          projects.make(r'C:\Users\you\shop', name: 'shop'),
          throwsA(
            agentError(
              AgentErrorKind.invalid,
              'a folder on this machine looks like ~/shop or '
              r'/Users/you/shop, not C:\Users\you\shop',
              says:
                  'A folder on $yourPc looks like ~/shop or '
                  r'/Users/you/shop, not C:\Users\you\shop.',
            ),
          ),
        );
      },
    );
  });
}
