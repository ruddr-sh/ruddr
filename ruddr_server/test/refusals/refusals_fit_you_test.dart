import 'dart:io';

import 'package:test/test.dart';

import '../support/unfit_refusals.dart';

/// The files whose refusals only an agent's call meets, one with its token:
/// `ruddr` prints them, and no person reads them.
const _agentsAlone = {
  'agents/hooks_endpoint.dart',
  'team/housekeeping.dart',
  'team/member_answers.dart',
  'team/worktrees.dart',
  'units/tries.dart',
  'units/wakes.dart',
};

/// What each file's refusals name that their reader knows by that name: a
/// path of theirs, in their review, their project or Files, or a block of a
/// decision, as its Markdown has it.
const _known = {
  'agents/agent_service.dart': {'cwd'},
  'decisions/decision_markdown.dart': {'id', 'option.id'},
  'decisions/decision_service.dart': {'path'},
  'decisions/pages.dart': {'path', 'file.path', 'kept.path'},
  'decisions/reviews.dart': {'path', 'folder', 'top ?? caller.folder'},
  'files/files_service.dart': {
    'path',
    'top',
    'place().path',
    'place().folder',
  },
  'projects/project_service.dart': {'folder'},
  'team/team_service.dart': {'cwd'},
  'units/units.dart': {'cwd', 'refused.path'},
};

/// The refusals, by how each one's message begins, that no person reads: an
/// agent's alone, in a file that serves both, or a call the app never makes.
const _nobodys = {
  'agents/agent_service.dart': [
    'chat \$chatId is no member of a team',
    'the owner pinned',
    'the owner unpinned',
    'not a session id',
    'hc can\\\'t press',
  ],
  'chats/background_views.dart': ['not a page cursor of'],
  'chats/chat_models.dart': [
    'not where an item of',
    'not a page cursor of',
  ],
  'chats/chat_streams.dart': ['not a page cursor of'],
  'decisions/decision_service.dart': [
    '"\$id" is no decision',
    '\$topic has no note \$from',
  ],
  'decisions/note_reads.dart': ['\$id has no note \$note'],
  'decisions/pages.dart': ['error.message', '\$id was answered'],
  'decisions/reviews.dart': [
    '\$path has no test call',
    'lines \$from to \$to',
  ],
  'files/files_service.dart': ['error.message'],
  'projects/project_service.dart': [
    'a note\\\'s id is a UUID',
    'note \$id names',
  ],
  'rows/rule_rows.dart': [
    'error.message',
    '\${rule.where}: no decision',
    'Builds: names the rows',
  ],
  'team/team_service.dart': [
    'session \$session runs in',
    'session \$session is chat',
    'no session \$session in your project',
    'chat \$chatId',
    '\$name is chat',
  ],
  'threads/thread_service.dart': ['not a page cursor of'],
  'units/units.dart': [
    'error.patch == tests',
    'the tests its patch changes',
    'your staged files',
    'what the patches change',
    // `ruddr unit land --line`'s, a coordinator's own call (S806).
    '\$folder has no commit \$commit',
    'the line can\\\'t be read',
  ],
};

/// Whether [refusal]'s reader is known to read it as it is.
bool _reads(UnfitRefusal refusal) {
  if (_agentsAlone.contains(refusal.file)) return true;
  final known = _known[refusal.file] ?? const {};
  return refusal.holds.every(known.contains) ||
      (_nobodys[refusal.file] ?? const []).any(refusal.says);
}

void main() {
  test(
    "Given the server's code, "
    'when each refusal it throws is read, '
    'then one that names an id, an error, a path or a state has words for a person.',
    () {
      final folder = Directory('lib/src');
      final sources = {
        for (final file in folder.listSync(recursive: true).whereType<File>())
          if (file.path.endsWith('.dart') &&
              !file.path.startsWith('lib/src/generated/'))
            file.path.substring('lib/src/'.length): file.readAsStringSync(),
      };

      final unfit = unfitRefusals(sources).where((each) => !_reads(each));

      expect(unfit, isEmpty, reason: unfit.join('\n'));
    },
  );

  test(
    "Given a refusal that names a chat's number and an error, with no words for a person, "
    'when its file is read, '
    'then it is told by its file, its line and what to write.',
    () {
      const source = r"""
void wake(int chatId, Object error) {
  throw AgentException(
    kind: AgentErrorKind.failed,
    message: 'chat $chatId didn\'t wake: $error',
  );
}
""";

      final told = unfitRefusals({'chats/wakes.dart': source});

      expect(
        '${told.single}',
        stringContainsInOrder([
          'chats/wakes.dart:2',
          r'$chatId',
          r'$error',
          'refusal(kind, message, says: …)',
        ]),
      );
    },
  );

  test(
    'Given a refusal made by a function of its file from a message that names a session, '
    'when its file is read, '
    'then it is told by the line that makes it.',
    () {
      const source = r"""
AgentException _invalid(String message) =>
    AgentException(kind: AgentErrorKind.invalid, message: message);

void open(String session) => throw _invalid('session $session is open');
""";

      final told = unfitRefusals({'chats/opens.dart': source});

      expect([for (final each in told) each.line], [4]);
    },
  );

  test(
    "Given a refusal that names a chat's number, with words for a person, "
    'when its file is read, '
    'then it passes.',
    () {
      const source = r"""
void wake(int chatId) => throw refusal(
  AgentErrorKind.failed,
  'chat $chatId didn\'t wake',
  says: 'It didn\'t wake. Try again.',
);
""";

      final told = unfitRefusals({'chats/wakes.dart': source});

      expect(told, isEmpty);
    },
  );

  test(
    "Given a refusal that there's no chat of a number, its kind saying that it isn't there, "
    'when its file is read, '
    'then it passes.',
    () {
      const source = r"""
void wake(int chatId) => throw AgentException(
  kind: AgentErrorKind.notFound,
  message: 'no chat $chatId',
);
""";

      final told = unfitRefusals({'chats/wakes.dart': source});

      expect(told, isEmpty);
    },
  );

  test(
    "Given a refusal that there's no chat of a number, its kind saying something else, "
    'when its file is read, '
    'then it is told.',
    () {
      const source = r"""
void wake(int chatId) => throw AgentException(
  kind: AgentErrorKind.invalid,
  message: 'no chat $chatId',
);
""";

      final told = unfitRefusals({'chats/wakes.dart': source});

      expect(told, hasLength(1));
    },
  );
}
