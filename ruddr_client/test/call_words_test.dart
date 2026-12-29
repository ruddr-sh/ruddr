import 'package:ruddr_client/call_words.dart';
import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

/// A call's words as its notification says them (calls.md, *A42's
/// answers*; A386): its chat and its kind over its title, the one reading
/// the app shows and the server writes into a push. Each is read as the
/// notification reads it, its heading over its title.
void main() {
  test(
    "Given the heading of Search · beta's decision, "
    'when it is read back, '
    'then it names Search · beta, and a decision (S834).',
    () {
      final heading = headingOf(
        CallType.decision,
        decision: DecisionKind.one,
        chatName: 'Search · beta',
      );

      expect(headedBy(CallType.decision, heading), (
        chatName: 'Search · beta',
        decision: null,
      ));
    },
  );

  test(
    "Given the heading of Observações's check, "
    'when it is read back, '
    'then it names Observações, and a check (S834).',
    () {
      final heading = headingOf(
        CallType.decision,
        decision: DecisionKind.check,
        chatName: 'Observações',
      );

      expect(headedBy(CallType.decision, heading), (
        chatName: 'Observações',
        decision: DecisionKind.check,
      ));
    },
  );

  test(
    "Given Search's decision, its question in Markdown naming chat 26, Design pages, "
    'when its notification is written, '
    'then it reads "Search · Decision" over the question\'s words, chat 26 by its name.',
    () {
      final words = (
        headingOf(
          CallType.decision,
          decision: DecisionKind.one,
          chatName: 'Search',
        ),
        notifiedTitleOf(
          CallType.decision,
          '**Search**: the `empty` state, as chat 26 drew it',
          chats: ChatNames.byNumber({26: 'Design pages'}),
        ),
      );

      expect(words, (
        'Search · Decision',
        'Search: the empty state, as @Design pages drew it',
      ));
    },
  );

  test(
    "Given Observações's check, its question two paragraphs, "
    'when its notification is written, '
    'then it reads "Observações · Ready to check" over the first paragraph\'s words.',
    () {
      final words = (
        headingOf(
          CallType.decision,
          decision: DecisionKind.check,
          chatName: 'Observações',
        ),
        notifiedTitleOf(
          CallType.decision,
          'Observações *screen*\n\nIts empty state, as page 4 draws it.',
        ),
      );

      expect(words, ('Observações · Ready to check', 'Observações screen'));
    },
  );

  test(
    "Given Cadernos's turn that ended, its last message a list, "
    'when its notification is written, '
    'then it reads "Cadernos · Finished" over its first item\'s words.',
    () {
      final words = (
        headingOf(CallType.finished, chatName: 'Cadernos'),
        notifiedTitleOf(
          CallType.finished,
          '- Landed **the notes** view\n- Its captures follow',
        ),
      );

      expect(words, ('Cadernos · Finished', 'Landed the notes view'));
    },
  );

  test(
    "Given Search's reply, its first line naming its reviewer written out, "
    'when its notification is written, '
    'then it reads "Search · Reply" over its words, its reviewer by its name alone.',
    () {
      final words = (
        headingOf(CallType.reply, chatName: 'Search'),
        notifiedTitleOf(
          CallType.reply,
          'Asked @app-reviewer (chat 92) about _B_',
        ),
      );

      expect(words, ('Search · Reply', 'Asked @app-reviewer about B'));
    },
  );

  test(
    "Given Retry fix's Allow?, its summary a command with Markdown's marks and chat 26, Design pages, "
    'when its notification is written, '
    'then it reads "Retry fix · Allow?" over the command as written.',
    () {
      final words = (
        headingOf(CallType.approval, chatName: 'Retry fix'),
        notifiedTitleOf(
          CallType.approval,
          'git log --format="**%h**" chat 26',
          chats: ChatNames.byNumber({26: 'Design pages'}),
        ),
      );

      expect(words, (
        'Retry fix · Allow?',
        'git log --format="**%h**" chat 26',
      ));
    },
  );

  test(
    "Given Harbor's agent stopped by a failure, its stop in Markdown's marks, "
    'when its notification is written, '
    'then it reads "Harbor · Stopped" over the stop as written.',
    () {
      final words = (
        headingOf(CallType.stopped, chatName: 'Harbor'),
        notifiedTitleOf(CallType.stopped, 'API error: `overloaded`'),
      );

      expect(words, ('Harbor · Stopped', 'API error: `overloaded`'));
    },
  );

  test(
    "Given Atlas's review, with no title read, "
    'when its notification is written, '
    'then it reads "Atlas · Review" alone.',
    () {
      final words = (
        headingOf(CallType.review, chatName: 'Atlas'),
        notifiedTitleOf(CallType.review, null),
      );

      expect(words, ('Atlas · Review', null));
    },
  );

  test(
    "Given Tide's inbox badge, with no title read, "
    'when its notification is written, '
    'then it reads "Tide · GitHub" alone.',
    () {
      final words = (
        headingOf(CallType.github, chatName: 'Tide'),
        notifiedTitleOf(CallType.github, null),
      );

      expect(words, ('Tide · GitHub', null));
    },
  );

  test(
    "Given a check whose chat's name the server didn't read, "
    'when its notification is written, '
    'then its heading is its kind alone.',
    () {
      final heading = headingOf(
        CallType.decision,
        decision: DecisionKind.check,
      );

      expect(heading, 'Ready to check');
    },
  );

  test(
    "Given a decision whose question names chat 31, a chat with no name yet, "
    'when its notification is written, '
    'then its title names chat 31 as the rail does, New chat.',
    () {
      final title = notifiedTitleOf(
        CallType.decision,
        'Merge chat 31 into this one?',
        chats: ChatNames.byNumber({31: null}),
      );

      expect(title, 'Merge @New chat into this one?');
    },
  );
}
