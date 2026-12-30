import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/said_time.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// Your reply to an issue that its agent drafted and you edited (S979): it goes
/// in with what you write that agent there, once, and `ruddr note show` has it
/// with the agent's own from before, or says where you posted it. GitHub is a
/// stand-in signed in as sam, you, with a made-up issue of harbor-dev/harbor.
void main() {
  withServerpod('An issue\'s reply you edited', (sessionBuilder, _) {
    /// What time it is where the issues' pages are kept.
    late DateTime now;

    late HarborPulls harbor;
    late Teammate coordinator;
    late int pageId;

    /// Your reply to #5 is [words] now.
    Future<void> edits(String words) =>
        harbor.world.reviews.replyToIssue(harbor.projectId, 5, words);

    /// Posts your reply to #5, [words], with the issue open, and returns the
    /// comment it became.
    Future<IssueComment> posts(String words) async {
      final glances = await harbor.watchIssue(5);
      await harbor.world.reviews.postIssueReply(
        harbor.projectId,
        5,
        words: words,
      );
      await until(
        () => glances.last.comments.isNotEmpty,
        what: 'your reply among #5\'s comments',
      );
      return glances.last.comments.single;
    }

    /// What goes into the agent of your [words] in n1's thread.
    Future<String> goesIn(String words) async {
      await harbor.world.pages.write(pageId, 'n1', words);
      return harbor.world.nextWatch(coordinator);
    }

    /// Puts harbor's issue #5, "Silt fills the north basin." by mira, on
    /// GitHub with [comments], last updated at [updated].
    void putsIssue(
      List<Map<String, Object?>> comments, {
      required DateTime updated,
    }) {
      final issue = issueShape(
        repository: HarborPulls.repository,
        number: 5,
        title: 'Dredge the channel',
        author: 'mira',
        association: 'MEMBER',
        at: DateTime(2026, 12, 29, 15),
        updated: updated,
        comments: comments.length,
        body: 'Silt fills the north basin.',
      );
      harbor
        ..putRepoIssue(issue, comments: comments)
        ..putIssue(issue, comments: comments, modified: updated);
    }

    /// Harbor's issue #5 with [comments] on GitHub ([putsIssue]), worked on by
    /// its coordinator, which has your first note on it, n1, [text] on
    /// [element], of 16:00.
    Future<void> noted({
      required String element,
      required String text,
      List<Map<String, Object?>> comments = const [],
    }) async {
      now = DateTime(2026, 12, 29, 16);
      harbor = await harborPulls(
        sessionBuilder,
        typesNotes: true,
        now: () => now,
      );
      putsIssue(comments, updated: DateTime(2026, 12, 29, 15, 40));
      await harbor.watchIssues();
      coordinator = await harbor.world.coordinatorInRepository(
        harbor.checkout,
      );
      await harbor.world.reviews.noteIssueTo(
        harbor.projectId,
        5,
        coordinator.chatId,
        FirstNote(element: element, text: text),
      );
      await harbor.world.nextWatch(coordinator);
      pageId = (await harbor.world.reviews.openIssue(
        harbor.projectId,
        5,
      )).id!;
    }

    /// What `ruddr note show` prints its agent of [note]'s thread.
    Future<String> shown(String note) => harbor.world.pages.showNote(
      coordinator.token,
      'issue-harbor-5/$note',
    );

    group(
      'Given harbor\'s issue #5 worked on by its coordinator, your note "When?" on it, n1, and that agent\'s draft of your reply, "We dredge in May.", of 16:03,',
      () {
        setUp(() async {
          await noted(element: 'issue', text: 'When?');
          now = DateTime(2026, 12, 29, 16, 3);
          await harbor.world.pages.draft(
            coordinator.token,
            'issue-harbor-5/n1',
            'We dredge in May.',
          );
        });

        test(
          'when you change it to "We dredge on May 4." at 16:07, and write "Is that the day?", '
          'then your words go in with the reply as you left it, and when you edited it.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await edits('We dredge on May 4.');

            expect(
              await goesIn('Is that the day?'),
              'issue-harbor-5 page note n2 in n1 · “Is that the day?”\n'
              '  The reply on the issue that waits, as the owner edited it at 16:07:\n'
              '  > We dredge on May 4.',
            );
          },
        );

        test(
          'when you write "Is that the day?" with the reply as its agent wrote it, '
          'then your words go in alone.',
          () async {
            expect(
              await goesIn('Is that the day?'),
              'issue-harbor-5 page note n2 in n1 · “Is that the day?”',
            );
          },
        );

        test(
          'when you change it, write "Is that the day?", and write "Sure?" once the server restarted, '
          'then "Sure?" goes in alone.',
          () async {
            await edits('We dredge on May 4.');
            await goesIn('Is that the day?');
            await harbor.restart();

            expect(
              await goesIn('Sure?'),
              'issue-harbor-5 page note n3 in n1 · “Sure?”',
            );
          },
        );

        test(
          'when you change it at 16:07, and ask for it again, "Say which tide.", '
          'then the ask quotes the reply once, as the one you edited at 16:07.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await edits('We dredge on May 4.');
            await harbor.world.reviews.askIssueDraft(
              harbor.projectId,
              5,
              'n1',
              'Say which tide.',
            );

            expect(
              await harbor.world.nextWatch(coordinator),
              'issue-harbor-5 page note n2 in n1 · “Say which tide.”\n'
              '  Draft reply: draft it for GitHub with `ruddr note draft '
              'issue-harbor-5/n1`; it waits for the owner\'s Post reply.\n'
              '  It takes the place of the one that waits, as the owner edited it at 16:07:\n'
              '  > We dredge on May 4.',
            );
          },
        );

        test(
          'when you change it at 16:07, its agent shows n1, and you ask for it again, "Say which tide.", '
          'then the ask still quotes the reply as the one you edited at 16:07.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await edits('We dredge on May 4.');
            await shown('n1');
            await harbor.world.reviews.askIssueDraft(
              harbor.projectId,
              5,
              'n1',
              'Say which tide.',
            );

            expect(
              await harbor.world.nextWatch(coordinator),
              'issue-harbor-5 page note n2 in n1 · “Say which tide.”\n'
              '  Draft reply: draft it for GitHub with `ruddr note draft '
              'issue-harbor-5/n1`; it waits for the owner\'s Post reply.\n'
              '  It takes the place of the one that waits, as the owner edited it at 16:07:\n'
              '  > We dredge on May 4.',
            );
          },
        );

        test(
          'when you change it at 16:05, and again at 16:07, and its agent shows n1, '
          'then it reads the reply as you left it last, with its own from 16:03.',
          () async {
            now = DateTime(2026, 12, 29, 16, 5);
            await edits('We dredge on May 3.');
            now = DateTime(2026, 12, 29, 16, 7);
            await edits('We dredge on May 4.');

            expect(
              await shown('n1'),
              'issue-harbor-5/n1 · on you · on the issue\n'
              '\n'
              '[n1 · the owner · 16:00]\n'
              'When?\n'
              '\n'
              '[the reply on the issue, not posted · edited by the owner at 16:07]\n'
              'We dredge on May 4.\n'
              '\n'
              '[your draft before that · 16:03]\n'
              'We dredge in May.',
            );
          },
        );

        test(
          'when you change it at 16:07, and its agent lists the issue\'s threads, '
          'then the reply has a line of its own, edited by you at 16:07.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await edits('We dredge on May 4.');

            expect(
              await harbor.world.pages.listNotes(
                coordinator.token,
                'issue-harbor-5',
              ),
              'issue-harbor-5/n1 · on the issue · on you\n'
              'the reply on the issue · edited by the owner at 16:07',
            );
          },
        );

        test(
          'when you ask n1 for a draft again, its agent drafts "We dredge on May 4.", and lists the issue\'s threads, '
          'then n1 is your turn, and the reply is that agent\'s.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await harbor.world.reviews.askIssueDraft(
              harbor.projectId,
              5,
              'n1',
              'Say which day.',
            );
            now = DateTime(2026, 12, 29, 16, 9);
            await harbor.world.pages.draft(
              coordinator.token,
              'issue-harbor-5/n1',
              'We dredge on May 4.',
            );

            expect(
              await harbor.world.pages.listNotes(
                coordinator.token,
                'issue-harbor-5',
              ),
              'issue-harbor-5/n1 · on the issue · on the owner\n'
              'the reply on the issue · written by you at 16:09',
            );
          },
        );

        test(
          'when you ask n1 for a draft again, its agent drafts one, you write "Not yet sent" there with the notes sent together, and it lists the issue\'s threads, '
          'then n1 is still your turn.',
          () async {
            now = DateTime(2026, 12, 29, 16, 7);
            await harbor.world.reviews.askIssueDraft(
              harbor.projectId,
              5,
              'n1',
              'Say which day.',
            );
            now = DateTime(2026, 12, 29, 16, 9);
            await harbor.world.pages.draft(
              coordinator.token,
              'issue-harbor-5/n1',
              'We dredge on May 4.',
            );
            await harbor.world.pages.setNotes(pageId, PageNotes.together);
            await harbor.world.pages.write(pageId, 'n1', 'Not yet sent');

            expect(
              await harbor.world.pages.listNotes(
                coordinator.token,
                'issue-harbor-5',
              ),
              'issue-harbor-5/n1 · on the issue · on the owner\n'
              'the reply on the issue · written by you at 16:09',
            );
          },
        );

        test(
          'when you change it and post it, and its agent shows n1, '
          'then it reads what you posted, when and where, with none that waits.',
          () async {
            await edits('We dredge on May 4.');
            final posted = await posts('We dredge on May 4.');

            expect(
              await shown('n1'),
              'issue-harbor-5/n1 · on you · on the issue\n'
              '\n'
              '[n1 · the owner · 16:00]\n'
              'When?\n'
              '\n'
              '[posted on GitHub by the owner · ${timeNamed(posted.at, now)} · '
              'https://github.com/harbor-dev/harbor/issues/5#issuecomment-${posted.id}]\n'
              'We dredge on May 4.',
            );
          },
        );

        test(
          'when you post it, the server restarts, the project\'s copy of its issues takes your reply, you note "Is it so?" on that, and its agent shows the note, '
          'then your reply is there once, as you posted it.',
          () async {
            await edits('We dredge on May 4.');
            final posted = await posts('We dredge on May 4.');
            putsIssue([
              issueCommentShape(
                repository: HarborPulls.repository,
                number: 5,
                id: posted.id,
                author: 'sam',
                at: posted.at,
                body: 'We dredge on May 4.',
              ),
            ], updated: posted.at);
            await harbor.restart();
            await harbor.watchIssues();
            now = posted.at.toLocal().add(const Duration(minutes: 1));
            final note = await harbor.world.pages.note(
              pageId,
              version: 1,
              path: 'comment-${posted.id}',
              element: 'comment-${posted.id}',
              text: 'Is it so?',
            );
            await harbor.world.nextWatch(coordinator);

            expect(
              await shown(note.id!),
              'issue-harbor-5/${note.id} · on you · on sam\'s comment\n'
              '\n'
              '[posted on GitHub by the owner · ${timeNamed(posted.at, now)} · '
              'https://github.com/harbor-dev/harbor/issues/5#issuecomment-${posted.id}]\n'
              'We dredge on May 4.\n'
              '\n'
              '[${note.id} · the owner · ${timeNamed(now, now)}]\n'
              'Is it so?',
            );
          },
        );
      },
    );

    group(
      'Given tove\'s comment "The spring tide is on May 4." of 15:40 on harbor\'s issue #5, and your note "Is it?" on it, n1, which the issue\'s coordinator has,',
      () {
        setUp(
          () => noted(
            element: 'comment-9101',
            text: 'Is it?',
            comments: [
              issueCommentShape(
                repository: HarborPulls.repository,
                number: 5,
                id: 9101,
                author: 'tove',
                at: DateTime(2026, 12, 29, 15, 40),
                body: 'The spring tide is on May 4.',
              ),
            ],
          ),
        );

        test(
          'when its agent shows n1, '
          'then it reads tove\'s comment, with whose it is and when, then your note.',
          () async {
            expect(
              await shown('n1'),
              'issue-harbor-5/n1 · on you · on tove\'s comment\n'
              '\n'
              '[tove on GitHub · 15:40]\n'
              'The spring tide is on May 4.\n'
              '\n'
              '[n1 · the owner · 16:00]\n'
              'Is it?',
            );
          },
        );

        test(
          'when the server restarts, no device on the issue, and its agent shows n1, '
          'then tove\'s comment is there all the same.',
          () async {
            await harbor.restart();

            expect(
              await shown('n1'),
              contains(
                '[tove on GitHub · 15:40]\n'
                'The spring tide is on May 4.\n',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
