import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';
import 'support/work_records.dart';

/// An agent's own notes on its review (S333; review.md, as yours are):
/// `ruddr note open` puts its Markdown on a file's lines at a commit the
/// review holds, its head with none given, or on the review itself, as
/// the page's next note, a thread of its own whose author is the chat that
/// opened it. You answer it as you answer your note's thread, your words
/// going to its agent as they go there, Draft comment too, and its agent
/// answers with `ruddr note reply`; a resolve, its agent's or yours,
/// closes it. Lines or a commit the review doesn't hold are refused, with
/// what it holds.
void main() {
  withServerpod('An agent\'s notes on its review', (sessionBuilder, _) {
    const topic = PullOnGitHub.topic;

    /// PR acme/rocket-sled#7, whose base writes lib/sled.dart's five lines
    /// `line 1` to `line 5`, its branch's [commits] changing them as their
    /// maps say, opened on a coordinator's chat, its decisions typing your
    /// notes into its agent.
    Future<PullOnGitHub> openedPull(
      List<({String message, Map<int, String> lines})> commits,
    ) async {
      final pull = await pullOnGitHub(
        sessionBuilder,
        author: 'sled-maker',
        description: 'Softer brakes for the hill.',
        commits: commits,
        typesNotes: true,
      );
      await pull.open();
      return pull;
    }

    group(
      'Given the PR\'s review on a coordinator\'s chat, read by a device, its one commit "feat: Tune the brakes" making lib/sled.dart\'s line 2 of five "brakes 2",',
      () {
        late PullOnGitHub pull;
        late List<ReviewEvent> events;

        setUpAll(() async {
          pull = await openedPull([
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ]);
          events = await pull.readByDevice();
        });

        group(
          'when its agent opens a note on lines 2 to 3 of lib/sled.dart, "Is 2 the brakes\' new curve?", '
          'and a device opens the review\'s page,',
          () {
            late String opened;
            late PageViewEvent snapshot;

            setUpAll(() async {
              opened = await pull.world.pages.openNote(
                pull.first.token,
                topic,
                on: 'lib/sled.dart:2-3',
                markdown: 'Is 2 the brakes\' new curve?',
              );
              await until(
                () =>
                    events.last.state?.lines?.any(
                      (lines) => lines.note == 'n1',
                    ) ??
                    false,
              );
              snapshot = (await pull.world.pageViewing(pull.pageId)).first;
            });

            test('then it prints the note\'s code, pr-rocket-sled-7/n1.', () {
              expect(opened, 'pr-rocket-sled-7/n1');
            });

            test(
              'then the review\'s thread holds it as its agent\'s note on those lines at the PR\'s head, with their text there.',
              () {
                expect(
                  [
                    for (final entry in pull.world.pageThreadOf(
                      pull.first,
                      topic,
                    ))
                      if (entry['kind'] == 'agentNote')
                        (
                          entry['id'],
                          entry['path'],
                          entry['address'],
                          entry['element'],
                          entry['text'],
                        ),
                  ],
                  [
                    (
                      'n1',
                      'lib/sled.dart:2-3',
                      pull.head,
                      'brakes 2\nline 3',
                      'Is 2 the brakes\' new curve?',
                    ),
                  ],
                );
              },
            );

            test(
              'then the device reading the review is told it stands on lib/sled.dart:2-3 at the head.',
              () {
                expect(
                  [
                    for (final lines
                        in events.last.state!.lines ??
                            const <ReviewNoteLines>[])
                      (lines.note, lines.path, lines.side),
                  ],
                  [('n1', 'lib/sled.dart:2-3', ReviewSide.head)],
                );
              },
            );

            test(
              'then the page\'s device gets it as its agent\'s note, by its chat, unread.',
              () {
                expect(
                  [
                    [
                      for (final entry in snapshot.thread!)
                        if (entry.kind == PageEntryKind.agentNote)
                          (entry.id, entry.byChatId),
                    ],
                    snapshot.unread,
                  ],
                  [
                    [('n1', pull.first.chatId)],
                    ['n1'],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review on a coordinator\'s chat, its commits "feat: Tune the brakes" making lib/sled.dart\'s line 2 of five "brakes 2", '
      'then "feat: Soften the brakes" making it "soft 2",',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await openedPull([
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            (message: 'feat: Soften the brakes', lines: {2: 'soft 2'}),
          ]);
        });

        test(
          'when its agent opens a note on lines 2 to 3 of lib/sled.dart at "feat: Tune the brakes", "Why not softer?", '
          'then the review\'s thread holds it on those lines at that commit, with their text there.',
          () async {
            final tune = pull.commits.first;
            await pull.world.pages.openNote(
              pull.first.token,
              topic,
              on: 'lib/sled.dart:2-3',
              at: tune,
              markdown: 'Why not softer?',
            );

            expect(
              [
                for (final entry in pull.world.pageThreadOf(pull.first, topic))
                  if (entry['kind'] == 'agentNote')
                    (entry['path'], entry['address'], entry['element']),
              ],
              [('lib/sled.dart:2-3', tune, 'brakes 2\nline 3')],
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review on a coordinator\'s chat, its one commit "feat: Tune the brakes" making lib/sled.dart\'s line 2 of five "brakes 2", '
      'and its agent\'s note n1 on lines 2 to 3 of lib/sled.dart, "Is 2 the brakes\' new curve?",',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await openedPull([
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ]);
          await pull.world.pages.openNote(
            pull.first.token,
            topic,
            on: 'lib/sled.dart:2-3',
            markdown: 'Is 2 the brakes\' new curve?',
          );
        });

        test(
          'when you answer it "Softer, yes." in its thread and send the notes, '
          'then its agent is given your words in n1\'s thread.',
          () async {
            await pull.world.pages.write(pull.pageId, 'n1', 'Softer, yes.');
            await pull.world.pages.sendNotes(pull.pageId);
            final given = await pull.world.nextWatch(pull.first);

            expect(
              given,
              'pr-rocket-sled-7 page note n2 in n1 · “Softer, yes.”',
            );
          },
        );

        test(
          'when you answer it "Softer, yes." in its thread, send the notes, '
          'and its agent replies "Then it stays." to your words, '
          'then its reply stands in n1\'s thread.',
          () async {
            await pull.world.pages.write(pull.pageId, 'n1', 'Softer, yes.');
            await pull.world.pages.sendNotes(pull.pageId);
            await pull.world.nextWatch(pull.first);
            await pull.world.pages.reply(
              pull.first.token,
              '$topic/n2',
              'Then it stays.',
            );

            expect(
              [
                for (final entry in pull.world.pageThreadOf(pull.first, topic))
                  if (entry['kind'] == 'reply')
                    (entry['id'], entry['note'], entry['text']),
              ],
              [('n3', 'n1', 'Then it stays.')],
            );
          },
        );

        test(
          'when you ask Draft comment in its thread, "Tell them why.", send the notes, its agent drafts "Softer pads grip the hill." with `ruddr note draft`, '
          'and Post\'s sheet opens, '
          'then the sheet holds the draft as your comment on lib/sled.dart\'s lines 2 to 3.',
          () async {
            await pull.world.reviews.askDraft(
              pull.pageId,
              'n1',
              'Tell them why.',
            );
            await pull.world.pages.sendNotes(pull.pageId);
            await pull.world.nextWatch(pull.first);
            await pull.world.pages.draft(
              pull.first.token,
              '$topic/n2',
              'Softer pads grip the hill.',
            );
            final sheet = await pull.world.reviews.postSheet(pull.pageId);

            expect(
              [
                for (final comment in sheet.review.comments)
                  (
                    comment.note,
                    comment.path,
                    comment.startLine,
                    comment.line,
                    comment.body,
                  ),
              ],
              [('n1', 'lib/sled.dart', 2, 3, 'Softer pads grip the hill.')],
            );
          },
        );

        test(
          'when another coordinator\'s agent in the same project opens the PR\'s review, which moves it to its chat, '
          'then the page\'s device still gets n1 by the first chat.',
          () async {
            final second = await pull.world.coordinatorBeside(pull.first);
            await pull.world.reviews.openFor(second.token, PullOnGitHub.url);
            final snapshot = (await pull.world.pageViewing(pull.pageId)).first;

            expect(
              [
                (await pull.world.pageRowsOf(second)).single.chatId,
                [
                  for (final entry in snapshot.thread!)
                    if (entry.kind == PageEntryKind.agentNote)
                      (entry.id, entry.byChatId),
                ],
              ],
              [
                second.chatId,
                [('n1', pull.first.chatId)],
              ],
            );
          },
        );

        test(
          'when its agent resolves n1, '
          'then it is resolved.',
          () async {
            final said = await pull.world.pages.resolve(
              pull.first.token,
              '$topic/n1',
            );

            expect(said, 'pr-rocket-sled-7/n1 · resolved');
          },
        );

        test(
          'when you resolve n1 from its card, '
          'then your resolve closes it up to its agent\'s note.',
          () async {
            final resolve = await pull.world.pages.resolveYours(
              pull.pageId,
              'n1',
            );

            expect(
              (resolve.kind, resolve.note, resolve.upTo, resolve.yours),
              (PageEntryKind.resolve, 'n1', 1, true),
            );
          },
        );

        test(
          'when you resolve n1 from its card and the server starts again, '
          'then the page\'s device gets n1 as read.',
          () async {
            await pull.world.pages.resolveYours(pull.pageId, 'n1');
            await pull.world.restart();
            final snapshot = (await pull.world.pageViewing(
              pull.pageId,
            )).first;

            expect(snapshot.unread, isEmpty);
          },
        );
      },
    );

    group(
      'Given the PR\'s review on a coordinator\'s chat, its one commit "feat: Tune the brakes" making lib/sled.dart\'s line 2 of five "brakes 2",',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await openedPull([
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ]);
        });

        test(
          'when its agent opens a note on the review itself, "Is the description the whole story?", '
          'then the review\'s thread holds it as its agent\'s note on the review, with no lines or commit.',
          () async {
            final opened = await pull.world.pages.openNote(
              pull.first.token,
              topic,
              on: 'review',
              markdown: 'Is the description the whole story?',
            );

            expect(
              [
                opened,
                [
                  for (final entry in pull.world.pageThreadOf(
                    pull.first,
                    topic,
                  ))
                    if (entry['kind'] == 'agentNote')
                      (
                        entry['id'],
                        entry['path'],
                        entry['address'],
                        entry['element'],
                        entry['text'],
                      ),
                ],
              ],
              [
                'pr-rocket-sled-7/n1',
                [
                  (
                    'n1',
                    'review',
                    null,
                    null,
                    'Is the description the whole story?',
                  ),
                ],
              ],
            );
          },
        );

        test(
          'when its agent opens a note on lines 9 to 10 of lib/sled.dart, '
          'then it is refused as invalid, saying the file\'s five lines at the head.',
          () async {
            final refusal = await failureOf(
              () => pull.world.pages.openNote(
                pull.first.token,
                topic,
                on: 'lib/sled.dart:9-10',
                markdown: 'And these?',
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'lib/sled.dart has 5 lines at ${pull.head.substring(0, 7)}',
              ),
            );
          },
        );

        test(
          'when its agent opens a note on line 1 of lib/wheel.dart, which the PR doesn\'t hold, '
          'then it is refused as invalid, saying the file isn\'t at the head.',
          () async {
            final refusal = await failureOf(
              () => pull.world.pages.openNote(
                pull.first.token,
                topic,
                on: 'lib/wheel.dart:1',
                markdown: 'And this?',
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'lib/wheel.dart isn\'t at ${pull.head.substring(0, 7)}',
              ),
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "brakes" on a coordinator\'s chat, its one commit beyond main adding lib/brakes.dart, '
      'and the branch "wheels" off main, its one commit adding lib/wheels.dart, which the review doesn\'t hold,',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late String reviewTopic;
        late String main;
        late String brakes;
        late String wheels;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'sled');
          main = await gitIn(repository, ['rev-parse', 'main']);
          brakes = await commitChanges(
            repository,
            'feat: Add the brakes',
            branch: 'brakes',
            at: '2026-11-30T09:00:00Z',
            files: {'lib/brakes.dart': 'brake();\n'},
          );
          await gitIn(repository, ['checkout', '-q', 'main']);
          wheels = await commitChanges(
            repository,
            'feat: Add the wheels',
            branch: 'wheels',
            at: '2026-11-30T10:00:00Z',
            files: {'lib/wheels.dart': 'wheel();\n'},
          );
          await gitIn(repository, ['checkout', '-q', 'brakes']);
          caller = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(
            caller.token,
            null,
            cwd: repository,
            branch: 'brakes',
          );
          reviewTopic = (await world.pageRowsOf(caller)).single.topic;
        });

        test(
          'when its agent opens a note on line 1 of lib/wheels.dart at the wheels\' commit, '
          'then it is refused as invalid, saying the commits the review runs over.',
          () async {
            final refusal = await failureOf(
              () => world.pages.openNote(
                caller.token,
                reviewTopic,
                on: 'lib/wheels.dart:1',
                at: wheels,
                markdown: 'Why this wheel?',
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'the review holds no commit ${wheels.substring(0, 7)}: its '
                'changes there run from ${main.substring(0, 7)} to '
                '${brakes.substring(0, 7)}, with the commits force pushes '
                'replaced',
              ),
            );
          },
        );
      },
    );

    group(
      'Given the review of a chat\'s branch "brakes", read by a device, its commit "feat: Tune the brakes" writing lib/brakes.dart\'s one line "brakes 2", '
      'and a force push that replaced it with "feat: Rework the brakes", which History shows,',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late Page page;
        late String tune;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'brakes');
          final main = await gitIn(repository, ['rev-parse', 'main']);
          tune = await commitChanges(
            repository,
            'feat: Tune the brakes',
            branch: 'brakes',
            at: '2026-11-30T09:00:00Z',
            files: {'lib/brakes.dart': 'brakes 2\n'},
          );
          caller = await world.coordinatorInRepository(repository);
          page = await world.reviews.openForChat(caller.chatId);
          final events = await world.reviewViewing(page.id!);
          final rework = await gitIn(repository, [
            'commit-tree',
            '$tune^{tree}',
            '-p',
            main,
            '-m',
            'feat: Rework the brakes',
          ], at: '2026-11-30T10:00:00Z');
          await gitIn(repository, ['reset', '-q', '--hard', rework]);
          await until(
            () => events.any(
              (event) =>
                  event.view?.head == rework &&
                  (event.view?.pushes?.any(
                        (push) =>
                            push.replaced.any((commit) => commit.sha == tune),
                      ) ??
                      false),
            ),
          );
        });

        test(
          'when its agent opens a note on line 1 of lib/brakes.dart at "feat: Tune the brakes", "Why this curve?", '
          'then the review\'s thread holds it on that line at the replaced commit, with its text there.',
          () async {
            final opened = await world.pages.openNote(
              caller.token,
              page.topic,
              on: 'lib/brakes.dart:1',
              at: tune,
              markdown: 'Why this curve?',
            );

            expect(
              [
                opened,
                [
                  for (final entry in world.pageThreadOf(caller, page.topic))
                    if (entry['kind'] == 'agentNote')
                      (entry['path'], entry['address'], entry['element']),
                ],
              ],
              [
                '${page.topic}/n1',
                [('lib/brakes.dart:1', tune, 'brakes 2')],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of a chat\'s work in two worktrees of one repository, its own on "brakes", whose commit writes lib/settings.dart\'s one line "brakes();", '
      'and ../app-wheels on "wheels", whose commit writes it "wheels();",',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late Page page;
        late String wheels;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final worktree = '$repository-wheels';
          await commitChanges(
            repository,
            'feat: Tune the brakes',
            branch: 'brakes',
            at: '2026-11-30T09:00:00Z',
            files: {'lib/settings.dart': 'brakes();\n'},
          );
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'wheels',
            worktree,
            'main',
          ]);
          wheels = await commitChanges(
            worktree,
            'feat: Tune the wheels',
            branch: 'wheels',
            at: '2026-11-30T09:30:00Z',
            files: {'lib/settings.dart': 'wheels();\n'},
          );
          caller = await world.coordinatorInRepository(repository);
          await world.recordFor(caller, [
            claudeWrite(
              '$repository/lib/settings.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 30, 8, 50),
            ),
            claudeWrite(
              '$worktree/lib/settings.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 30, 9, 20),
            ),
          ], session: 's333-worktrees');
          page = await world.reviews.openForChat(caller.chatId);
        });

        test(
          'when its agent opens a note on line 1 of lib/settings.dart, its own worktree\'s, at the wheels\' commit, '
          'then it is refused as invalid, naming that line as the review lists it in ../app-wheels.',
          () async {
            final refusal = await failureOf(
              () => world.pages.openNote(
                caller.token,
                page.topic,
                on: 'lib/settings.dart:1',
                at: wheels,
                markdown: 'Why this setting?',
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                '${wheels.substring(0, 7)} is a commit of ../app-wheels, not '
                'of lib/settings.dart\'s: name its lines as the review lists '
                'them there, ../app-wheels/lib/settings.dart:1',
              ),
            );
          },
        );

        test(
          'when its agent opens a note on line 1 of ../app-wheels/lib/settings.dart at the wheels\' commit, "Why this setting?", '
          'then the review\'s thread holds it on that worktree\'s line at that commit, with its text there.',
          () async {
            await world.pages.openNote(
              caller.token,
              page.topic,
              on: '../app-wheels/lib/settings.dart:1',
              at: wheels,
              markdown: 'Why this setting?',
            );

            expect(
              [
                for (final entry in world.pageThreadOf(caller, page.topic))
                  if (entry['kind'] == 'agentNote')
                    (entry['path'], entry['address'], entry['element']),
              ],
              [('../app-wheels/lib/settings.dart:1', wheels, 'wheels();')],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
