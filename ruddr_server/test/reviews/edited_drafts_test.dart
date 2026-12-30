import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/pull_world.dart' show claudeScreen;
import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../decisions/support/decision_world.dart' show DecisionWorld, pngImage;
import '../github/support/fake_github.dart' show clientOf;
import '../github/support/harbor_pulls.dart';
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/killed_server.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/mooring_review.dart';
import 'support/pull_on_github.dart';

/// A draft for GitHub that you edited goes in with what you write its agent
/// under it (S979): as it stands, whole, saying that you edited it and when,
/// once, to the agent that holds the review; an edit alone sends nothing. To a
/// fake GitHub alone.
void main() {
  withServerpod('A draft you edited', (sessionBuilder, _) {
    const topic = PullOnGitHub.topic;

    /// What time it is where the reviews are kept.
    late DateTime now;

    /// The review of PR acme/rocket-sled#7 on its coordinator's chat, read by a
    /// device, its notes sent [notes], with your note "Why 2?" on lib/sled.dart's
    /// line 2, n1, which its agent has, and that agent's draft "Say why 2."
    /// there, n2.
    Future<PullOnGitHub> drafted(PageNotes notes) async {
      final pull = await pullOnGitHub(
        sessionBuilder,
        author: 'sled-maker',
        description: 'Softer brakes for the hill.',
        commits: [
          (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
        ],
        typesNotes: true,
        now: () => now,
      );
      await pull.open();
      await pull.readByDevice();
      await pull.world.pages.setNotes(pull.pageId, PageNotes.atOnce);
      await pull.world.pages.note(
        pull.pageId,
        version: 0,
        path: 'lib/sled.dart:2',
        element: '',
        address: pull.head,
        text: 'Why 2?',
      );
      await pull.world.nextWatch(pull.first);
      await pull.world.pages.setNotes(pull.pageId, notes);
      await pull.world.pages.draft(pull.first.token, '$topic/n1', 'Say why 2.');
      return pull;
    }

    /// How many of [given], lines typed into an agent, hold [words] as a draft.
    int quoting(Iterable<String> given, String words) =>
        given.where((lines) => lines.split('\n').contains('  > $words')).length;

    setUp(() => now = DateTime(2026, 12, 29, 16));

    group(
      'Given a review\'s agent with your note "Why 2?", its notes sent at once, and that agent\'s draft "Say why 2." for GitHub in the note\'s thread,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await drafted(PageNotes.atOnce);
        });

        test(
          'when you edit the draft into two lines at 16:07, and write "Is it right?" under it at 16:09, '
          'then your words go in with the draft as you left it, whole, and when you edited it.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await pull.world.reviews.editDraft(
              pull.pageId,
              'n1',
              'Say why\nit is 2.',
            );
            now = DateTime(2026, 12, 29, 16, 9);
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            final given = await pull.world.nextWatch(pull.first);

            expect(
              given,
              '$topic page note n4 in n1 · “Is it right?”\n'
              '  The draft for GitHub there, as the owner edited it at 16:07:\n'
              '  > Say why\n'
              '  > it is 2.',
            );
          },
        );

        test(
          'when you write "Is it right?" under the draft as its agent wrote it, '
          'then your words go in alone.',
          () async {
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            final given = await pull.world.nextWatch(pull.first);

            expect(given, '$topic page note n3 in n1 · “Is it right?”');
          },
        );

        test(
          'when you edit the draft twice, and note "And here?" on the review itself, '
          'then that note goes in alone.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why 2?');
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.pages.note(
              pull.pageId,
              version: 0,
              path: 'review',
              element: '',
              text: 'And here?',
            );
            final given = await pull.world.nextWatch(pull.first);

            expect(given, '$topic page note n5 on the review · “And here?”');
          },
        );

        test(
          'when you write "Is it right?", edit the draft once that went in, and note "Docked." on a decision off the review, '
          'then the decision\'s note goes in alone after it.',
          () async {
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            await pull.world.nextWatch(pull.first);
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why 2?');
            await pull.world.noteOffPage(
              pull.first,
              topic: 'layout',
              text: 'Docked.',
            );
            final given = await pull.world.nextWatch(pull.first);

            expect(given, 'layout/p1 note n1 on A · “Docked.”');
          },
        );

        test(
          'when you write "Is it right?", edit the draft to "Why not 3?" once that went in, and write "And now?", '
          'then the draft goes in with "And now?".',
          () async {
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            await pull.world.nextWatch(pull.first);
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.pages.write(pull.pageId, 'n1', 'And now?');
            final given = await pull.world.nextWatch(pull.first);

            expect(
              given,
              '$topic page note n5 in n1 · “And now?”\n'
              '  The draft for GitHub there, as the owner edited it at 16:00:\n'
              '  > Why not 3?',
            );
          },
        );

        test(
          'when you edit the draft, write "Is it right?", and write "Sure?" once that went in, '
          'then "Sure?" goes in alone.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            await pull.world.nextWatch(pull.first);
            await pull.world.pages.write(pull.pageId, 'n1', 'Sure?');
            final given = await pull.world.nextWatch(pull.first);

            expect(given, '$topic page note n5 in n1 · “Sure?”');
          },
        );

        test(
          'when you edit the draft, its agent reads the thread with `ruddr note show`, and you write "Is it right?", '
          'then your words go in alone.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.pages.showNote(pull.first.token, '$topic/n1');
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            final given = await pull.world.nextWatch(pull.first);

            expect(given, '$topic page note n4 in n1 · “Is it right?”');
          },
        );

        test(
          'when you edit the draft, delete it, and write "Never mind.", '
          'then your words go in alone.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.reviews.discardDraft(pull.pageId, 'n1');
            await pull.world.pages.write(pull.pageId, 'n1', 'Never mind.');
            final given = await pull.world.nextWatch(pull.first);

            expect(given, '$topic page note n4 in n1 · “Never mind.”');
          },
        );

        test(
          'when you edit the draft at 16:07, delete it, undo that at 16:09, and write "Is it right?", '
          'then your words go in with the draft, edited at 16:07.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            final dropped = await pull.world.reviews.dropDraft(
              pull.pageId,
              'n1',
            );
            now = DateTime(2026, 12, 29, 16, 9);
            await pull.world.reviews.restoreUnposted(dropped);
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            final given = await pull.world.nextWatch(pull.first);

            expect(
              given,
              '$topic page note n5 in n1 · “Is it right?”\n'
              '  The draft for GitHub there, as the owner edited it at 16:07:\n'
              '  > Why not 3?',
            );
          },
        );

        test(
          'when the draft you edited went in with "Is it right?", you delete it, undo that, and write "Sure?", '
          'then "Sure?" goes in alone.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            await pull.world.nextWatch(pull.first);
            final dropped = await pull.world.reviews.dropDraft(
              pull.pageId,
              'n1',
            );
            await pull.world.reviews.restoreUnposted(dropped);
            await pull.world.pages.write(pull.pageId, 'n1', 'Sure?');
            final given = await pull.world.nextWatch(pull.first);

            expect(given, '$topic page note n6 in n1 · “Sure?”');
          },
        );

        test(
          'when you edit the draft and ask for another, "Shorter.", '
          'then the ask goes in with the call that drafts it, and your draft under that.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.reviews.askDraft(pull.pageId, 'n1', 'Shorter.');
            final given = await pull.world.nextWatch(pull.first);

            expect(
              given,
              '$topic page note n4 in n1 · “Shorter.”\n'
              '  Draft comment: draft it for GitHub with `ruddr note draft '
              '$topic/n1`; it waits for the owner\'s Post review.\n'
              '  The draft for GitHub there, as the owner edited it at 16:00:\n'
              '  > Why not 3?',
            );
          },
        );

        test(
          'when you edit the draft, and write "Like [image 1]" with red.png under it, '
          'then the draft goes in under the image\'s path.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            final written = await pull.world.pages.write(
              pull.pageId,
              'n1',
              'Like [image 1]',
              images: [pngImage('red.png')],
            );
            final given = await pull.world.nextWatch(pull.first);
            final path = pull.world.images.pathOf(
              pull.first.chatId,
              written.images!.single,
            );

            expect(
              given,
              '$topic page note n4 in n1 · “Like [image 1]” · [image 1] is this message\'s image 1\n'
              '$path\n'
              '  The draft for GitHub there, as the owner edited it at 16:00:\n'
              '  > Why not 3?',
            );
          },
        );

        test(
          'when the draft you edited went in with "Is it right?", another chat\'s agent opens the review, and you write "And you?", '
          'then the draft goes into that agent with it.',
          () async {
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            await pull.world.nextWatch(pull.first);
            final second = await pull.world.coordinatorBeside(pull.first);
            await pull.world.reviews.openFor(second.token, PullOnGitHub.url);
            await pull.world.pages.write(pull.pageId, 'n1', 'And you?');
            final given = await pull.world.nextWatch(second);

            expect(
              given,
              '$topic page note n5 in n1 · “And you?”\n'
              '  The draft for GitHub there, as the owner edited it at 16:00:\n'
              '  > Why not 3?',
            );
          },
        );
      },
    );

    group(
      'Given a review\'s agent with your note "Why 2?", its notes sent together, and that agent\'s draft "Say why 2." for GitHub in the note\'s thread,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await drafted(PageNotes.together);
        });

        test(
          'when you write "Is it right?" and "Not too long?" under the draft, edit it at 16:07, and send the notes, '
          'then both go in, and the draft once, under the last.',
          () async {
            await pull.world.pages.write(pull.pageId, 'n1', 'Is it right?');
            await pull.world.pages.write(pull.pageId, 'n1', 'Not too long?');
            now = DateTime(2026, 12, 29, 16, 7);
            await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
            await pull.world.pages.sendNotes(pull.pageId);
            final given = await pull.world.nextWatch(pull.first);

            expect(
              given,
              '$topic page note n3 in n1 · “Is it right?”\n'
              '$topic page note n4 in n1 · “Not too long?”\n'
              '  The draft for GitHub there, as the owner edited it at 16:07:\n'
              '  > Why not 3?',
            );
          },
        );
      },
    );

    group(
      'Given a review whose agent has your note "Why 2?" and drafted "Say why 2." under it, the draft edited by you to "Why not 3?",',
      () {
        late PullOnGitHub pull;

        /// A chat on [kind] beside the review's, whose agent opens the review.
        Future<Teammate> takenBy(AgentKind kind) async {
          final chats = pull.world.chats;
          final agent = await coordinatorIn(
            chats,
            kind: kind,
            cwd: chats.agents.chat(pull.first.chatId)!.cwd,
          );
          await pull.world.reviews.openFor(agent.token, PullOnGitHub.url);
          return agent;
        }

        /// What goes into [agent] of your [words] under the draft.
        Future<String> goesIn(Teammate agent, String words) async {
          await pull.world.pages.write(pull.pageId, 'n1', words);
          return pull.world.nextWatch(agent);
        }

        setUp(() async {
          pull = await drafted(PageNotes.atOnce);
          await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
        });

        test(
          'when a Claude chat takes the review, you write "Is it right?", the server restarts, and you write "Sure?", '
          'then the draft goes in once, with "Is it right?".',
          () async {
            final agent = await takenBy(AgentKind.claude);
            final first = await goesIn(agent, 'Is it right?');
            await pull.world.restart();
            final second = await goesIn(agent, 'Sure?');

            expect(
              (quoting([first], 'Why not 3?'), quoting([second], 'Why not 3?')),
              (1, 0),
            );
          },
        );

        test(
          'when a Codex chat takes the review, you write "Is it right?", the server restarts, and you write "Sure?", '
          'then the draft goes in once, with "Is it right?".',
          () async {
            final agent = await takenBy(AgentKind.codex);
            final first = await goesIn(agent, 'Is it right?');
            await pull.world.restart();
            final second = await goesIn(agent, 'Sure?');

            expect(
              (quoting([first], 'Why not 3?'), quoting([second], 'Why not 3?')),
              (1, 0),
            );
          },
        );

        test(
          'when a Grok chat takes the review, you write "Is it right?", the server restarts, and you write "Sure?", '
          'then the draft goes in once, with "Is it right?".',
          () async {
            final agent = await takenBy(AgentKind.grok);
            final first = await goesIn(agent, 'Is it right?');
            await pull.world.restart();
            final second = await goesIn(agent, 'Sure?');

            expect(
              (quoting([first], 'Why not 3?'), quoting([second], 'Why not 3?')),
              (1, 0),
            );
          },
        );

        test(
          'when an Antigravity chat takes the review, you write "Is it right?", the server restarts, and you write "Sure?", '
          'then the draft goes in once, with "Is it right?".',
          () async {
            final agent = await takenBy(AgentKind.antigravity);
            final first = await goesIn(agent, 'Is it right?');
            await pull.world.restart();
            final second = await goesIn(agent, 'Sure?');

            expect(
              (quoting([first], 'Why not 3?'), quoting([second], 'Why not 3?')),
              (1, 0),
            );
          },
        );
      },
    );

    group(
      'Given a review whose agent, at rest with its box empty, has your note "Why 2?" and drafted "Say why 2." under it, the draft edited by you to "Why not 3?",',
      () {
        late PullOnGitHub pull;
        late String path;
        late List<String> typed;

        setUp(() async {
          pull = await drafted(PageNotes.atOnce);
          await pull.world.reviews.editDraft(pull.pageId, 'n1', 'Why not 3?');
          final terminals = pull.world.chats.terminals;
          terminals.screens[pull.first.agent.id] = claudeScreen('');
          path = await pull.world.resting(pull.first, session: 's979-draft');
          terminals.answeringSend = (terminal, _) =>
              terminals.status(terminal, 'working');
          typed = typedBy(terminals);
        });

        /// Your "Is it right?" under the draft, at whose typing the server is
        /// [killed], then your "Sure?" there, once the server that started
        /// again typed the first and its agent answered it.
        Future<void> asksThenAgain(KilledServer killed) async {
          final world = pull.world;
          await world.pages.write(pull.pageId, 'n1', 'Is it right?');
          await untilDone(killed.killed, 'the server to be killed');
          await Future.wait([world.decisions.close(), world.chats.close()]);
          await killed.restore();
          final again = await DecisionWorld.start(
            sessionBuilder,
            github: clientOf(
              pull.github,
              pull.gh,
              now: DateTime.now,
              log: <String>[],
            ),
            typesNotes: true,
            now: () => now,
            settleAfter: const Duration(milliseconds: 200),
            core: world.chats.core,
            terminals: world.chats.terminals,
            directory: world.directory,
          );
          await until(() => typed.isNotEmpty, what: '"Is it right?" typed');
          final at = DateTime.now().toUtc();
          await appendLines(path, [
            claudePrompt('asked', typed.first, at),
            claudeReply('answered', 'It is.', at, tokens: 21000),
            claudeTurnEnd('answered-end', at),
          ]);
          world.chats.terminals.status(pull.first.agent.id, 'idle');
          await again.pages.write(pull.pageId, 'n1', 'Sure?');
          await until(() => typed.length > 1, what: '"Sure?" typed');
        }

        test(
          'when you write "Is it right?", the server is killed right after hc typed that, before it marked it given, and it starts again, and you write "Sure?", '
          'then the draft went in once, with "Is it right?".',
          () async {
            await asksThenAgain(
              KilledServer.atNextTyping(
                pull.world.chats.core,
                sessionBuilder.build,
                typed: true,
              ),
            );

            expect(typed, [
              allOf(contains('“Is it right?”'), contains('  > Why not 3?')),
              allOf(contains('“Sure?”'), isNot(contains('Why not 3?'))),
            ]);
          },
        );

        test(
          'when you write "Is it right?", the server is killed right before hc typed that, and it starts again, and you write "Sure?", '
          'then the draft goes in once, with "Is it right?".',
          () async {
            await asksThenAgain(
              KilledServer.atNextTyping(
                pull.world.chats.core,
                sessionBuilder.build,
                typed: false,
              ),
            );

            expect(typed, [
              allOf(contains('“Is it right?”'), contains('  > Why not 3?')),
              allOf(contains('“Sure?”'), isNot(contains('Why not 3?'))),
            ]);
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11, its review held by no chat, your comment "Moor it at the pier" on lib/dock.dart\'s line 1 waiting for Post, and "Too blunt?" written to the agent under it,',
      () {
        late HarborPulls harbor;
        late Page page;

        setUp(() async {
          harbor = await harborWithMooring(sessionBuilder);
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          await harbor.world.reviews.commentOnLines(
            page.id!,
            'lib/dock.dart:1',
            harbor.heads[11],
            'Moor it at the pier',
          );
          await harbor.world.pages.write(page.id!, 'n1', 'Too blunt?');
        });

        test(
          'when you ask harbor\'s coordinator "Look at the moorings", '
          'then its message holds "Too blunt?", and your comment under it, as you wrote it.',
          () async {
            final coordinator = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );
            final message = await nextAsk(harbor, coordinator);

            expect(
              message,
              matches(
                RegExp(
                  r'pr-harbor-11 page note n3 on lib/dock\.dart:1 at [0-9a-f]{7} · “Too blunt\?”\n'
                  r'  1 \| moor\n'
                  r'  The draft for GitHub there, as the owner wrote it at [^\n]+:\n'
                  r'  > Moor it at the pier\n',
                ),
              ),
            );
          },
        );

        test(
          'when you ask one coordinator, undo it, and ask another, '
          'then the other\'s message holds your comment too.',
          () async {
            final first = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            final other = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            await harbor.world.reviews.giveTo(page.id!, first.chatId, 'Look');
            await nextAsk(harbor, first);
            await harbor.world.reviews.takeBack(page.id!);
            await harbor.world.reviews.giveTo(page.id!, other.chatId, 'Look');
            final message = await nextAsk(harbor, other);

            expect(quoting([message], 'Moor it at the pier'), 1);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
