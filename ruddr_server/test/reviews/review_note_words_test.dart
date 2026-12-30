import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// docs/backups.md at the branch's head: a paragraph on line 3, a list on lines 5
/// to 7, and one with signs of its own on line 9.
const backups = '''
# Backups

Harbor keeps the last two, each with its snapshot.

- one an hour
- one a day
- one a week

Say "keep" to `tide backup`, and it stays.
''';

/// A note on words you selected in a review's Markdown page (S949; docs.md, A note
/// on words): it keeps them beside their lines, as a page's note does, and its
/// agent's line begins with them.
void main() {
  withServerpod('A note on words of a review', (sessionBuilder, endpoints) {
    group(
      'Given the review of the branch "backups", whose commit writes docs/backups.md, its notes going to its agent at once,',
      () {
        late DecisionWorld world;
        late Teammate chat;
        late int pageId;
        late String head;

        /// Notes [text] on [words] of docs/backups.md's [lines], as the app sends
        /// it (mechanics only).
        Future<PageEntry> note(
          String text, {
          required String lines,
          required QuotedWords? words,
          String? sendId,
        }) => endpoints.pages.note(
          asOwner(sessionBuilder),
          pageId,
          0,
          'docs/backups.md:$lines',
          '',
          head,
          text,
          words: words,
          sendId: sendId,
        );

        /// The notes the review gives back: each one's id, its path, and its words
        /// with where they start.
        Future<List<(String?, String?, String?, int?)>> notes() async => [
          for (final entry in (await world.pageViewing(pageId)).first.thread!)
            if (entry.kind == PageEntryKind.note)
              (entry.id, entry.path, entry.words?.text, entry.words?.start),
        ];

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'harbor');
          await commitChanges(
            repository,
            'docs: Start the docs',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'README.md': '# Harbor\n'},
          );
          head = await commitChanges(
            repository,
            'docs: Say what is kept',
            branch: 'backups',
            at: '2026-11-15T09:00:00Z',
            files: {'docs/backups.md': backups},
          );
          chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await world.pages.setNotes(pageId, PageNotes.atOnce);
        });

        group(
          'when you note "Which two?" on the words "the last two", at 13 of line 3, and the server starts again,',
          () {
            late String given;
            late List<(String?, String?, String?, int?)> kept;

            setUp(() async {
              await note(
                'Which two?',
                lines: '3',
                words: QuotedWords(text: 'the last two', start: 13),
              );
              given = await world.nextWatch(chat);
              await world.restart();
              kept = await notes();
            });

            test(
              'then its agent is told the words first, then their line.',
              () {
                expect(
                  given,
                  'review-backups page note n1 on the words “the last two” in '
                  'docs/backups.md:3 at ${head.substring(0, 7)} · “Which two?”\n'
                  '  3 | Harbor keeps the last two, each with its snapshot.',
                );
              },
            );

            test('then the review gives the note back on those words.', () {
              expect(kept, [('n1', 'docs/backups.md:3', 'the last two', 13)]);
            });
          },
        );

        group(
          'when you note "In this order?" on words that run over the three lines of the list,',
          () {
            late String given;
            late List<(String?, String?, String?, int?)> kept;

            setUp(() async {
              await note(
                'In this order?',
                lines: '5-7',
                words: QuotedWords(
                  text: 'an hour\none a day\none a week',
                  start: 4,
                ),
              );
              given = await world.nextWatch(chat);
              kept = await notes();
            });

            test(
              'then its agent is told them on one line, then the three.',
              () {
                expect(
                  given,
                  'review-backups page note n1 on the words '
                  '“an hour one a day one a week” in docs/backups.md:5-7 at '
                  '${head.substring(0, 7)} · “In this order?”\n'
                  '  5 | - one an hour\n'
                  '  6 | - one a day\n'
                  '  7 | - one a week',
                );
              },
            );

            test('then the note keeps them as you selected them.', () {
              expect(kept, [
                (
                  'n1',
                  'docs/backups.md:5-7',
                  'an hour\none a day\none a week',
                  4,
                ),
              ]);
            });
          },
        );

        test(
          'when you note "Whose?" on words with quote marks, whose code the page draws with no backticks, '
          'then its agent is told the words as you saw them, and the line as it\'s written.',
          () async {
            await note(
              'Whose?',
              lines: '9',
              words: QuotedWords(text: '"keep" to tide backup', start: 4),
            );

            expect(
              await world.nextWatch(chat),
              'review-backups page note n1 on the words “"keep" to tide backup” '
              'in docs/backups.md:9 at ${head.substring(0, 7)} · “Whose?”\n'
              '  9 | Say "keep" to `tide backup`, and it stays.',
            );
          },
        );

        test(
          'when you note "Why?" on words that hold a backtick and a closing quote mark, '
          'then the review gives them back as they are.',
          () async {
            await note(
              'Why?',
              lines: '9',
              words: QuotedWords(text: '`tide” backup`', start: 14),
            );

            expect(await notes(), [
              ('n1', 'docs/backups.md:9', '`tide” backup`', 14),
            ]);
          },
        );

        test(
          'when a note on the words "the last two" is sent again, its answer lost, '
          'then the same note comes back with its words, and the review holds one.',
          () async {
            final words = QuotedWords(text: 'the last two', start: 13);
            await note('Which two?', lines: '3', words: words, sendId: 's1');

            final again = await note(
              'Which two?',
              lines: '3',
              words: words,
              sendId: 's1',
            );

            expect(
              [(again.id, again.words?.text), ...await notes()],
              [
                ('n1', 'the last two'),
                ('n1', 'docs/backups.md:3', 'the last two', 13),
              ],
            );
          },
        );

        test(
          'when its agent answers a note on the words "the last two", '
          'then the note stays on them in its thread, the answer after it.',
          () async {
            await note(
              'Which two?',
              lines: '3',
              words: QuotedWords(text: 'the last two', start: 13),
            );
            await world.pages.reply(
              chat.token,
              'review-backups/n1',
              'The newest.',
            );

            final thread = (await world.pageViewing(pageId)).first.thread!;

            expect(
              [
                for (final entry in thread)
                  if (entry.kind == PageEntryKind.note ||
                      entry.kind == PageEntryKind.reply)
                    (entry.kind, entry.words?.text, entry.text),
              ],
              [
                (PageEntryKind.note, 'the last two', 'Which two?'),
                (PageEntryKind.reply, null, 'The newest.'),
              ],
            );
          },
        );

        test(
          'when you note "Why three?" on the whole of lines 5 to 7, '
          'then its agent\'s line names no words.',
          () async {
            await note('Why three?', lines: '5-7', words: null);

            expect(
              await world.nextWatch(chat),
              'review-backups page note n1 on docs/backups.md:5-7 at '
              '${head.substring(0, 7)} · “Why three?”\n'
              '  5 | - one an hour\n'
              '  6 | - one a day\n'
              '  7 | - one a week',
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
