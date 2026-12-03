import 'package:ruddr_client/review_notes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../pages/support/saved_once.dart';
import 'support/pull_on_github.dart';

/// GitHub's threads of a PR's review, as you work in them here (S304;
/// review.md, A GitHub thread): Resolve resolves one here alone, whether
/// it holds a note of yours or none, telling no agent and leaving GitHub's
/// thread as it is; the review's GitHub parts carry your login; and Make it
/// the draft makes an answer of its agent's the thread's draft, drafted by
/// it, to a fake GitHub alone.
void main() {
  withServerpod('GitHub\'s threads here', (sessionBuilder, endpoints) {
    const topic = PullOnGitHub.topic;

    /// GitHub's thread [id] on lib/sled.dart's line [line] of [pull]'s
    /// head, its one comment [body] by [who].
    void threadOn(
      PullOnGitHub pull, {
      required int id,
      required String who,
      required String body,
      required int line,
    }) => pull.github.putList('${PullOnGitHub.api}/pulls/7/comments', [
      reviewCommentShape(
        id: id,
        review: 41,
        who: who,
        at: DateTime.utc(2026, 11, 29, 11),
        body: body,
        path: 'lib/sled.dart',
        line: line,
        commit: pull.head,
        repository: PullOnGitHub.repository,
        number: PullOnGitHub.number,
      ),
    ], modified: DateTime.utc(2026, 11, 29, 12));

    /// [pull]'s review's thread, as the page keeps it.
    List<Map<String, Object?>> threadOf(PullOnGitHub pull) =>
        pull.world.pageThreadOf(pull.first, topic);

    /// PR acme/rocket-sled#7, one commit changing lib/sled.dart's line 2,
    /// its decisions typing your notes into its agent with [typesNotes].
    Future<PullOnGitHub> brakesPull({bool typesNotes = false}) => pullOnGitHub(
      sessionBuilder,
      author: 'sled-maker',
      description: 'Softer brakes for the hill.',
      commits: [
        (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
      ],
      typesNotes: typesNotes,
    );

    group(
      'Given the PR\'s review read by a device, rider\'s thread "Why 2?" on lib/sled.dart:2 holding no note of yours, its decisions typing your notes into its agent,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull(typesNotes: true);
          threadOn(pull, id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
        });

        group(
          'when you resolve it here, send the notes, then note A "Docked." on layout/p1, a decision off the page,',
          () {
            late String watched;

            setUpAll(() async {
              await pull.world.reviews.resolveHere(pull.pageId, 101);
              await pull.world.pages.sendNotes(pull.pageId);
              await pull.world.noteOffPage(
                pull.first,
                topic: 'layout',
                text: 'Docked.',
              );
              watched = await pull.world.nextWatch(pull.first);
            });

            test(
              'then the thread holds a note in rider\'s thread with no words of yours, quoting its comment, then your resolve of it, and no send.',
              () {
                expect(
                  [
                    for (final entry in threadOf(pull))
                      (
                        entry['kind'],
                        entry['id'] ?? entry['note'],
                        entry['github'],
                        entry['path'],
                        entry['element'],
                        entry['text'],
                        entry['yours'],
                        entry['upTo'],
                      ),
                  ],
                  [
                    (
                      'note',
                      'n1',
                      101,
                      'lib/sled.dart:2',
                      '@rider: Why 2?',
                      '',
                      null,
                      null,
                    ),
                    ('resolve', 'n1', null, null, null, null, true, 1),
                  ],
                );
              },
            );

            test('then its agent is given the decision\'s note alone.', () {
              expect(watched, 'layout/p1 note n1 on A · “Docked.”');
            });

            test('then GitHub got no write.', () {
              expect(pull.github.writes, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, rider\'s thread "Why 2?" on lib/sled.dart:2 holding no note of yours, the page\'s thread file taking one save before the disk fails,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await brakesPull();
          threadOn(pull, id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
        });

        test(
          'when you resolve it here, '
          'then a device opening the review reads the note begun there with your resolve of it.',
          () async {
            await savedOnce(
              '${pull.world.pageFolderOf(pull.first, topic)}/thread.jsonl',
              () => pull.world.reviews.resolveHere(pull.pageId, 101),
            );
            final page = await pull.world.pages.get(pull.pageId).first;

            expect(
              [
                for (final entry in page.thread!)
                  (entry.kind, entry.id ?? entry.note),
              ],
              [(PageEntryKind.note, 'n1'), (PageEntryKind.resolve, 'n1')],
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, rider\'s thread "Why 2?" on lib/sled.dart:2 resolved here with no note of yours, its decisions typing your notes into its agent,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await brakesPull(typesNotes: true);
          threadOn(pull, id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.resolveHere(pull.pageId, 101);
        });

        group(
          'when the app watches the chat, you write "And now?" in it, and send the notes,',
          () {
            late String watched;
            late List<String> brought;

            setUp(() async {
              final events = <ChatEvent>[];
              final watch = pull.world.streams
                  .watch(pull.first.chatId)
                  .listen(events.add);
              addTearDown(watch.cancel);
              await until(
                () => events.any((event) => event.kind == ChatEventKind.resync),
              );
              final told = events.length;
              List<String> pageLines() => [
                for (final event in events.skip(told))
                  for (final item in [...?event.items])
                    if (item.kind == ChatItemKind.pageLine) item.id,
              ];
              await pull.world.reviews.noteOnGitHub(
                pull.pageId,
                101,
                'And now?',
                draft: false,
              );
              await pull.world.pages.sendNotes(pull.pageId);
              watched = await pull.world.nextWatch(pull.first);
              await until(
                () => pageLines().contains('page:${pull.pageId}:n2'),
              );
              brought = pageLines();
            });

            test(
              'then its agent is given your words in rider\'s thread, quoting its comment, as your first words there.',
              () {
                expect(
                  watched,
                  'pr-rocket-sled-7 page note n2 in GitHub\'s thread on '
                  'lib/sled.dart:2 · “And now?”\n'
                  '  @rider: Why 2?',
                );
              },
            );

            test(
              'then the chat\'s stream brings the line of your words alone.',
              () {
                expect(brought, ['page:${pull.pageId}:n2']);
              },
            );
          },
        );

        test(
          'when the server starts again and you send the notes, '
          'then nothing is sent: the thread holds no send.',
          () async {
            await pull.world.restart();
            await pull.world.pages.sendNotes(pull.pageId);

            expect(
              [for (final entry in threadOf(pull)) entry['kind']],
              ['note', 'resolve'],
            );
          },
        );

        test(
          'when its agent drops the review, '
          'then it\'s dropped, as no note of yours waits to be sent.',
          () async {
            final line = await pull.world.pages.drop(
              pull.first.token,
              topic: topic,
            );

            expect(line, 'pr-rocket-sled-7 · dropped');
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, with your note "Why this?" in rider\'s thread "Why 2?" on lib/sled.dart:2,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          threadOn(pull, id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.noteOnGitHub(
            pull.pageId,
            101,
            'Why this?',
            draft: false,
          );
        });

        test(
          'when you resolve the thread here, '
          'then the thread holds your resolve of that note, and no other note.',
          () async {
            await pull.world.reviews.resolveHere(pull.pageId, 101);

            expect(
              [
                for (final entry in threadOf(pull))
                  (
                    entry['kind'],
                    entry['id'] ?? entry['note'],
                    entry['text'],
                    entry['yours'],
                    entry['upTo'],
                  ),
              ],
              [
                ('note', 'n1', 'Why this?', null, null),
                ('resolve', 'n1', null, true, 1),
              ],
            );
          },
        );
      },
    );

    group('Given PR acme/rocket-sled#7, gh signed in as sled-rider,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await pullOnGitHub(
          sessionBuilder,
          author: 'sled-maker',
          description: 'Softer brakes for the hill.',
          commits: [
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ],
          login: 'sled-rider',
        );
        await pull.open();
      });

      test(
        'when a device reads its review, '
        'then its GitHub parts carry your login, sled-rider.',
        () async {
          final events = await pull.readByDevice();

          expect(
            events
                .lastWhere((event) => event.kind == ReviewEventKind.github)
                .github!
                .login,
            'sled-rider',
          );
        },
      );
    });

    group(
      'Given the PR\'s review read by a device, your note "What do we say?" in rider\'s thread "Why 2?" on lib/sled.dart:2, which its agent answered "It\'s for the hill." with `ruddr note reply`, its answer read,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          threadOn(pull, id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.noteOnGitHub(
            pull.pageId,
            101,
            'What do we say?',
            draft: false,
          );
          await pull.world.pages.reply(
            pull.first.token,
            '$topic/n1',
            'It\'s for the hill.',
          );
          await pull.world.pages.read(pull.pageId, 'n1');
        });

        group(
          'when you make its answer the draft, Post\'s sheet opens, and you edit the draft to "For the hill, and grip.",',
          () {
            late PageEntry made;
            late List<String>? unread;
            late ReviewPostSheet sheet;
            late PageEntry edited;

            setUpAll(() async {
              made = await pull.world.reviews.makeDraft(pull.pageId, 'n2');
              unread = (await pull.world.pageViewing(pull.pageId)).first.unread;
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              edited = await pull.world.reviews.editDraft(
                pull.pageId,
                'n1',
                'For the hill, and grip.',
              );
            });

            test(
              'then the draft made holds the answer\'s words in your note\'s thread, drafted by its agent.',
              () {
                expect(
                  (made.kind, made.note, made.text, made.yours),
                  (PageEntryKind.draft, 'n1', 'It\'s for the hill.', null),
                );
              },
            );

            test(
              'then the draft made marks no reply you haven\'t read, its agent having said nothing new.',
              () {
                expect(unread, isEmpty);
              },
            );

            test(
              'then Post\'s sheet holds the answer\'s words as your reply in rider\'s thread on lib/sled.dart:2.',
              () {
                expect(
                  [
                    for (final reply in sheet.replies)
                      (
                        reply.note,
                        reply.to,
                        reply.path,
                        reply.line,
                        reply.body,
                      ),
                  ],
                  [('n1', 101, 'lib/sled.dart', 2, 'It\'s for the hill.')],
                );
              },
            );

            test('then your edit after it is marked yours.', () {
              expect(
                (edited.kind, edited.note, edited.text, edited.yours),
                (PageEntryKind.draft, 'n1', 'For the hill, and grip.', true),
              );
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, your note "What do we say?" in rider\'s thread "Why 2?" on lib/sled.dart:2, and your note "Ready?" on the review itself, which its agent answered "Yes." with `ruddr note reply`,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          threadOn(pull, id: 101, who: 'rider', body: 'Why 2?', line: 2);
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.noteOnGitHub(
            pull.pageId,
            101,
            'What do we say?',
            draft: false,
          );
          await pull.world.pages.note(
            pull.pageId,
            version: 0,
            path: reviewItselfPath,
            element: '',
            text: 'Ready?',
          );
          await pull.world.pages.reply(pull.first.token, '$topic/n2', 'Yes.');
        });

        test(
          'when you make your own note in rider\'s thread the draft, '
          'then it\'s refused, as no reply of its agent\'s.',
          () async {
            final failure = await pull.world.reviews
                .makeDraft(pull.pageId, 'n1')
                .then<Object>((made) => made, onError: (Object e) => e);

            expect(
              failure,
              isA<AgentException>()
                  .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (e) => e.message,
                    'message',
                    '$topic/n1 is no reply of its agent\'s: only its answer is '
                        'made the draft',
                  ),
            );
          },
        );

        test(
          'when you make its answer on the review itself the draft, '
          'then it\'s refused, as that thread holds no draft for GitHub.',
          () async {
            final failure = await pull.world.reviews
                .makeDraft(pull.pageId, 'n3')
                .then<Object>((made) => made, onError: (Object e) => e);

            expect(
              failure,
              isA<AgentException>()
                  .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (e) => e.message,
                    'message',
                    '$topic/n2 is on the review itself: a draft for GitHub '
                        'stands in a thread on lines, one of GitHub\'s, or your '
                        'review\'s summary',
                  ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
