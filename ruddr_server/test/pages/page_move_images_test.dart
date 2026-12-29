import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// Where Try it opens: options A and B.
const tryIt =
    '# Where does Try it open?\n'
    '## A. An overlay with its own instance {rec}\n'
    '## B. In the App tab';

/// A page goes to whichever chat's agent opened it last, with its
/// questions (navigation.md, One chat holds a page), and your notes'
/// images go with them (S84): the lines typed into the chat that holds them name
/// paths where they are, and that chat gives them to the app.
void main() {
  withServerpod(
    'A page moved with its notes\' images',
    (sessionBuilder, _) {
      /// The bytes chat [chatId] gives the app for its image [id], as
      /// `chat.image` does; null for none there.
      Future<List<int>?> appRead(
        DecisionWorld world,
        int chatId,
        String id,
      ) async {
        try {
          final bytes = await world.chats.agents.image(chatId, id);
          return bytes.buffer.asUint8List(
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          );
        } on AgentException {
          return null;
        }
      }

      /// Opens the page on "design" for [first], in [repository], its notes
      /// at once, with its question p1 on #rules, and returns the page's id.
      Future<int> openPageAndQuestion(
        DecisionWorld world,
        String repository,
        Teammate first,
      ) async {
        await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
        await world.pages.open(
          first.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        final pageId = (await world.pageRowsOf(first)).single.id!;
        await world.pages.setNotes(pageId, PageNotes.atOnce);
        await world.decisions.open(
          first.token,
          topic: 'design',
          kind: DecisionKind.one,
          waits: true,
          markdown: tryIt,
          pageOn: '#rules',
        );
        return pageId;
      }

      group(
        'Given the page on "design" opened by the coordinator "first" at 9:00, its notes at once, its question p1 on it, your note "Fewer, as [image 1]" on #rules with red.png not yet given, the first\'s agent paused, and a second coordinator in its repository,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate second;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 10, 9),
              typesNotes: true,
            );
            repository = await gitRepository(name: 'app');
            final first = await world.coordinatorInRepository(repository);
            final pageId = await openPageAndQuestion(world, repository, first);
            await world.pause(
              first,
              session: '5d0c7a21-0000-4000-8000-000000000157',
            );
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer, as [image 1]',
              images: [pngImage('red.png')],
            );
            second = await world.coordinatorBeside(first);
          });

          group(
            'when the second opens design/index.html on "design", and the app asks the chat that holds the page for red.png,',
            () {
              late List<String> watched;
              late List<int>? given;

              setUpAll(() async {
                await world.pages.open(
                  second.token,
                  file: '$repository/design/index.html',
                  topic: 'design',
                );
                watched = (await world.nextWatch(second)).split('\n');
                given = await appRead(
                  world,
                  (await world.pageRowsOf(second)).single.chatId,
                  pngId('20261110T090000.000Z', 'red.png'),
                );
              });

              test(
                'then its agent is typed n1\'s line, naming its [image 1] the message\'s image 1, then red.png\'s path in the second\'s chat\'s images.',
                () {
                  expect(watched, [
                    "design page note n1 on #rules “Rules” · “Fewer, as [image 1]” · [image 1] is this message's image 1",
                    '${world.directory}/images/${second.chatId}/'
                        '${pngId('20261110T090000.000Z', 'red.png')}',
                  ]);
                },
              );

              test('then red.png is at the path typed into its agent.', () {
                expect(
                  File(watched.last).readAsBytesSync(),
                  pngBytes('red.png'),
                );
              });

              test('then the chat that holds the page gives red.png.', () {
                expect(given, pngBytes('red.png'));
              });
            },
          );
        },
      );

      group(
        'Given the page on "design" opened by the coordinator "first" at 9:00, its notes at once, its question p1 on it, your note "Overlay like [image 1]?" on p1\'s question with blue.png not yet given, the first\'s agent paused, and a second coordinator in its repository,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate second;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 10, 9),
              typesNotes: true,
            );
            repository = await gitRepository(name: 'app');
            final first = await world.coordinatorInRepository(repository);
            await openPageAndQuestion(world, repository, first);
            await world.pause(
              first,
              session: '5d0c7a21-0000-4000-8000-000000000157',
            );
            await world.decisions.note(
              (await world.rowsOf(first)).single.id!,
              version: 1,
              pin: 'q',
              text: 'Overlay like [image 1]?',
              images: [pngImage('blue.png')],
            );
            second = await world.coordinatorBeside(first);
          });

          group(
            'when the second opens design/index.html on "design", and the app asks the chat that holds p1 for blue.png,',
            () {
              late List<String> watched;
              late List<int>? given;

              setUpAll(() async {
                await world.pages.open(
                  second.token,
                  file: '$repository/design/index.html',
                  topic: 'design',
                );
                watched = (await world.nextWatch(second)).split('\n');
                given = await appRead(
                  world,
                  (await world.rowsOf(second)).single.chatId,
                  pngId('20261110T090000.000Z', 'blue.png'),
                );
              });

              test(
                'then its agent is typed p1\'s n1 line, naming its [image 1] the message\'s image 1, then blue.png\'s path in the second\'s chat\'s images.',
                () {
                  expect(watched, [
                    "design/p1 note n1 on the question · “Overlay like [image 1]?” · [image 1] is this message's image 1",
                    '${world.directory}/images/${second.chatId}/'
                        '${pngId('20261110T090000.000Z', 'blue.png')}',
                  ]);
                },
              );

              test('then blue.png is at the path typed into its agent.', () {
                expect(
                  File(watched.last).readAsBytesSync(),
                  pngBytes('blue.png'),
                );
              });

              test('then the chat that holds p1 gives blue.png.', () {
                expect(given, pngBytes('blue.png'));
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
