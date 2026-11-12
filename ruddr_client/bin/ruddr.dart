// The agents' CLI (SPEC §20): an agent the app started runs its team, its
// decisions, its pages and its chat's state with it. Each call prints one
// short line, or one per member for `agent ls`, one per decision for
// `decision list`, one per note or answer for `decision watch` and
// `note wait`, a version for `decision show` and the state for
// `state show`, and exits 0; a refused one prints why and exits 1.
//
//   ruddr agent start <role> [--name <name>] [--worktree <branch>] <<'MD'
//   ruddr agent start <role> --name <name> --session <id> [--codex] [--stop]
//   ruddr agent send <name> <<'MD'
//   ruddr agent send chat:<n> <<'MD'
//   ruddr agent deny <name> <approval> <<'MD'
//   ruddr agent forward <name> <item> <<'MD'
//   ruddr agent ls
//   ruddr agent stop <name>
//   ruddr agent detach <name>
//   ruddr worktree add <branch>
//   ruddr decision open --topic <topic> (--waits | --goes-on-with <option>)
//       [--several | --check [--answer Done|Approve]] [--at <state>]
//       [--on <selector>] [--from <note>] <<'MD'
//   ruddr decision show <id> [--version <n>]
//   ruddr decision list --open
//   ruddr decision find <text>
//   ruddr decision patch <id> <block> <<'MD'
//   ruddr decision capture <id> <png…>
//   ruddr decision wait <id>
//   ruddr decision settle <id> [<option>…]
//   ruddr decision withdraw <id> <<'MD'
//   ruddr decision link <id> <sha…>
//   ruddr decision watch
//   ruddr decision reply <id> <note> <<'MD'
//   ruddr page open <file> --topic <topic>
//   ruddr page publish <topic> [--answers <note…>]
//   ruddr page drop <topic>
//   ruddr note wait
//   ruddr note reply <note> <<'MD'
//   ruddr note resolve <note>
//   ruddr state set now <<'MD'
//   ruddr state set <id> [--title <title>] [--who <name>…] <<'MD'
//   ruddr state item <id> (--feature | --fix) <title> [--who <name>…]
//       [--waits <decision>] <<'MD'
//   ruddr state done <id> '<line>'
//   ruddr state next <id> (--feature | --fix) <title> '<line>'
//   ruddr state fact <id> '<label>' '<value>'
//   ruddr state flag <id> '<title>' '<line>'
//   ruddr state drop <id> ['<last line>']
//   ruddr state show
//   ruddr state reply <id> <question> <<'MD'
//
// The call carries the agent's token, RUDDR_TOKEN, which the app gives
// each agent it starts. The server is RUDDR_SERVER, else
// http://localhost:8740/.
//
// `ruddr decision ask`, Claude's AskUserQuestion hook's own call
// (ruddr_server/hooks/on-ask.sh), opens a decision for each question of
// the call's input piped in and prints what the hook tells the agent, as
// the server words it. It stays out of the usage, which the agents' skill
// teaches whole: no agent calls it.
//
// `ruddr state item`, `done`, `next`, `fact` and `flag` stay out of the
// usage too, until the skill teaches them, with the app's half of the
// state's items (design page 8).
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';

/// The command's name, as the roles teach it and the install puts it on
/// PATH (`~/.local/bin/ruddr`).
const cliName = 'ruddr';

const _usage =
    '''
Usage:
  $cliName agent start <role> [--name <name>] [--worktree <branch>] <<'MD'
      Starts a member of your team in the role, with the task you pipe in,
      and prints its name and chat: `started <name>, chat <id>`. Its name is
      --name, else the role, numbered when taken. With --worktree, it runs
      in that branch's worktree, made if missing.
  $cliName agent start <role> --name <name> --session <id> [--codex] [--stop]
      Brings a session from outside Ruddr in as a member of your team, named
      <name> in <role>: Claude's, or Codex's with --codex. It resumes in its
      own folder with its own model, effort and context, and no first
      message. With --stop, a Claude session that runs is stopped there once
      it's idle, then comes in; a Codex session open elsewhere, as in Codex
      Desktop, is refused: close it there first. It's in once its agent
      loaded the session: a resume that fails is refused with the agent's
      words, and its chat goes. Prints `brought in <name>, chat <id>`; a
      session it brought in already prints `<name> is in already, chat <id>`.
  $cliName agent send <name> <<'MD'
      Sends the member the message you pipe in, and prints
      `sent to <name>, chat <id>`. A member names its coordinator
      `coordinator`. Any other chat goes by its number, as `chat:5`: it
      reads the message as from your chat, never as the owner's.
  $cliName agent deny <name> <approval> <<'MD'
      Denies your member's Allow? with the reason you pipe in, which it
      reads: `denied <name>'s <approval>`. One another answer came to first,
      or that went, prints `<approval> went: <its end>`.
  $cliName agent forward <name> <item> <<'MD'
      Puts your member's Allow?, by its id, or its stop, by the id its line
      gave, in the owner's Needs you, with the note you pipe in, where it
      calls: `forwarded <name>'s <item>`. Allowing is the owner's alone.
  $cliName agent ls
      Lists your team, one line each: name, role, agent, state, message.
  $cliName agent stop <name>
      Stops a member of yours.
  $cliName agent detach <name>
      Makes a member of yours a chat of its own, out of your team, in its
      own folder's project, with its session, history, model and effort:
      `detached <name>, chat <id>`. It goes on as it runs, and its next
      launch is a chat's own; a stopped one resumes as one.
  $cliName worktree add <branch>
      Makes the branch's worktree beside the repository, and prints its path.
  $cliName decision open --topic <topic> --waits [--several] <<'MD'
  $cliName decision open --topic <topic> --goes-on-with <option> [--several] <<'MD'
      Opens a decision in your project's topic, lowercase letters, digits
      and -, from the Markdown you pipe in: the question as its `#` line,
      the context, then the options, `## A. <title>` and on, or with
      --several, any of which can be chosen, `## 1. <title>` and on; `{rec}`
      ends the heading of the one you recommend. A line of its own
      `[[<path>:<first>-<last>]]` shows those lines of a file in your
      folder, as it has them as you write it. With --waits it waits for
      the answer, in Needs you; with --goes-on-with you go on with that
      option meanwhile, and it waits under Not blocking. Prints its id and
      state: `<topic>/p<n> · waiting · v1`.
  $cliName decision open --topic <topic> --check [--waits] [--answer Approve] <<'MD'
      Opens a check, something to do or look at, whose one answer is Done:
      the Markdown is its `#` line and its context, with no options. With
      --answer Approve, it asks leave to act instead: its one answer is
      Approve, and you act once it comes. It waits under Not blocking, or
      with --waits in Needs you. Prints `<topic>/c<n> · not blocking`.
  $cliName decision show <id> [--version <n>]
      Prints your project's decision <id>, as shell/p8, back: its state
      and, while it's open, whom it waits on, `on the owner` or, once they
      answered or wrote, `on you` until you reply (`on chat:<n>` for
      another chat's); then the version's Markdown, the latest without
      --version.
  $cliName decision list --open
      Lists your project's open decisions, one line each: id, state and
      question.
  $cliName decision find <text>
      Prints the ids of your project's decisions that hold the text, the
      newest first: in its question, context or options, or in its thread;
      a code, as p8, gives every topic's.
  $cliName decision patch <id> <block> <<'MD'
      Replaces one block of the decision whole with the Markdown you pipe
      in, in a new version: q, its `# ` line; ctx, its context; or an
      option, its heading `## A. <title>` and its text. The next letter or
      number appends an option. Prints `<id> · v<n> · block <block>`.
  $cliName decision capture <id> <png…>
      Copies captures into the decision, each named
      <option>.<state>.<width>.<theme>.png, one of a name it has replacing
      it. Prints how many it added, and across what, or replaced.
  $cliName decision wait <id>
      Puts a decision that goes on without your answer in Needs you: you
      wait for it now.
  $cliName decision settle <id> [<option>…]
      Settles the decision on the answer: one option, any of several, or
      none for a check's Done. It keeps the chosen options' captures and
      deletes the rest; from then on it takes only notes, replies and links.
  $cliName decision withdraw <id> <<'MD'
      Takes back your chat's decision or check <id>, opened by mistake,
      with the reason you pipe in: it leaves Needs you and Not blocking,
      and reads Withdrawn, with the reason, never as the owner's answer.
      Refused once the owner answered it. Prints `<id> · withdrawn`.
  $cliName decision link <id> <sha…>
      Links commits of your project's repository to a settled decision; it
      is built once one of them is on main.
  $cliName decision watch
      Waits for your next notes and answers on your chat's decisions, then
      prints each once, with what it's pinned to, as
      `shell/p8 note n1 on A · “…”` or `shell/p8 answer n2: A`. Those that
      come while no watch waits are typed into your chat instead, once:
      one message of these lines between `<ruddr-watch>` and
      `</ruddr-watch>`. Answer either with `decision reply` or a patch.
  $cliName decision reply <id> <note> <<'MD'
      Answers your note or answer <note>, as n1, in the decision's thread
      with the Markdown you pipe in. Prints the reply's id.
  $cliName decision open --topic <topic> ... [--at <state>] [--on <selector>] [--from <note>] <<'MD'
      Opens a question on your topic's page: pinned to the state its
      address names, as '#d-card', and the element the selector finds;
      --from starts its thread with that note of the page's, as n3.
  $cliName page open <file> --topic <topic>
      Puts the HTML file, in your repository, on your chat as the topic's
      page, and prints `<topic> · page · v1`. Opening a topic's page again,
      the same file, moves it to your chat, with its notes and questions.
  $cliName page publish <topic> [--answers <note…>]
      Ends a round: the page's next version, from the file as it is now,
      resolving the notes it answers, as n3. Prints
      `<topic> · v2 · resolved n3 · opened p9`.
  $cliName page drop <topic>
      Takes your chat's page on <topic>, opened by mistake, off your chat,
      with a line there saying so, and withdraws its open questions; its
      notes and versions stay. Refused while the owner's notes on it or on
      its open questions wait for your answer, or once they answered one
      of those questions. Prints `<topic> · dropped · withdrew p1 p2`.
  $cliName note wait
      Waits for your next notes and writes on your pages, and notes and
      answers on your decisions, then prints each once, as
      `<topic> page note n3 on <element> “<its text>” in <state> · “…”`.
      It is `decision watch`: one watch gives both. Notes sent together
      come at once, a line each, in the order they were written.
  $cliName note reply <note> <<'MD'
      Answers the note <note>, as decisions/n3, in its thread with the
      Markdown you pipe in. Prints the reply's id.
  $cliName note resolve <note>
      Resolves the note <note>, as decisions/n3, with no change, as far as
      you had its words.
  $cliName state set now <<'MD'
      Sets your chat's headline, the first line you pipe in.
  $cliName state set <id> [--title <title>] [--who <name>…] <<'MD'
      Adds a line to your chat's block <id>, lowercase letters, digits and
      -: the first line you pipe in is its new line, the rest its detail. A
      block's first write names its title; --who names the members on it,
      replacing those before, none clearing them. Prints `<id> · v<n>`.
  $cliName state drop <id> '<last line>'
      Drops the block with its last line, under Done until the owner clears
      it. Prints `<id> · dropped`.
  $cliName state show
      Prints your chat's state back, each block's latest line with its
      detail.
  $cliName state reply <id> <question> <<'MD'
      Answers the owner's question <question>, as q1, on block <id> with
      the Markdown you pipe in, under the block. Prints `<id> · q<n>`. Each
      question is typed into your chat once, as `<id> question q1 · “…”`,
      a line of a `<ruddr-watch>` message.
Only an agent the app started can call: it carries RUDDR_TOKEN. The server
is RUDDR_SERVER, else http://localhost:8740/.''';

Future<void> main(List<String> args) async {
  exitCode = await ruddr(args, Platform.environment, stdin);
}

/// Runs the command with [args], reading what's piped in from [input];
/// returns its exit code: 0 done, 1 refused or not sent, 2 a wrong command
/// line.
Future<int> ruddr(
  List<String> args,
  Map<String, String> environment,
  Stream<List<int>> input,
) async {
  final call = _Call.parse(args);
  if (call == null) {
    stderr.writeln(_usage);
    return 2;
  }
  final token = environment['RUDDR_TOKEN'] ?? '';
  if (token.isEmpty) {
    stdout.writeln(
      'refused: no RUDDR_TOKEN: only an agent the app started can call',
    );
    return 1;
  }
  final server = environment['RUDDR_SERVER'] ?? 'http://localhost:8740/';
  final client = Client(
    server.endsWith('/') ? server : '$server/',
    // A session comes in once its launch is answered, and, stopped first,
    // once its turn outside ends, as bring_in.dart waits.
    connectionTimeout: switch (call) {
      _BringIn(stop: true) => const Duration(hours: 24),
      _BringIn() => const Duration(minutes: 2),
      _ => null,
    },
  );
  try {
    switch (call) {
      case _Start(:final role, :final name, :final worktree):
        final task = await _piped(input);
        stdout.writeln(
          await client.team.start(token, role, name, worktree, task),
        );
      case _BringIn(
        :final role,
        :final name,
        :final session,
        :final codex,
        :final stop,
      ):
        stdout.writeln(
          await client.team.bringIn(
            token,
            role,
            name,
            session,
            codex ? AgentKind.codex : AgentKind.claude,
            stop,
          ),
        );
      case _Send(:final name):
        stdout.writeln(
          await client.team.send(token, name, await _piped(input)),
        );
      case _Deny(:final name, :final approval):
        stdout.writeln(
          await client.team.deny(token, name, approval, await _piped(input)),
        );
      case _Forward(:final name, :final item):
        stdout.writeln(
          await client.team.forward(token, name, item, await _piped(input)),
        );
      case _List():
        final team = await client.team.list(token);
        if (team.isEmpty) stdout.writeln('no members');
        for (final member in team) {
          stdout.writeln(
            [
              member.name,
              member.role ?? '-',
              member.agentKind.name,
              member.state,
              if (member.message case final message? when message.isNotEmpty)
                _oneLine(message),
            ].join(' '),
          );
        }
      case _Stop(:final name):
        final stopped = await client.team.stop(token, name);
        stdout.writeln(stopped ? 'stopped $name' : '$name had ended');
      case _Detach(:final name):
        stdout.writeln(await client.team.detach(token, name));
      case _Worktree(:final branch):
        stdout.writeln(await client.team.addWorktree(token, branch));
      case _Open(
        :final topic,
        :final kind,
        :final waits,
        :final goesOnWith,
        :final at,
        :final on,
        :final from,
        :final answer,
      ):
        stdout.writeln(
          await client.decisions.open(
            token,
            topic,
            kind,
            waits,
            goesOnWith,
            await _piped(input),
            pageAt: at,
            pageOn: on,
            fromNote: from,
            checkAnswer: answer,
          ),
        );
      case _Show(:final id, :final version):
        stdout.writeln(await client.decisions.show(token, id, version));
      case _ListOpen():
        stdout.writeln(await client.decisions.listOpen(token));
      case _Find(:final text):
        stdout.writeln(await client.decisions.find(token, text));
      case _Patch(:final id, :final block):
        stdout.writeln(
          await client.decisions.patch(token, id, block, await _piped(input)),
        );
      case _Capture(:final id, :final paths):
        stdout.writeln(
          await client.decisions.addCaptures(token, id, [
            for (final path in paths) File(path).absolute.path,
          ]),
        );
      case _Wait(:final id):
        stdout.writeln(await client.decisions.wait(token, id));
      case _Settle(:final id, :final options):
        stdout.writeln(await client.decisions.settle(token, id, options));
      case _Withdraw(:final id):
        stdout.writeln(
          await client.decisions.withdraw(token, id, await _piped(input)),
        );
      case _Link(:final id, :final commits):
        stdout.writeln(await client.decisions.link(token, id, commits));
      case _WatchNotes() || _WaitNotes():
        var given = '';
        while (given.isEmpty) {
          given = await client.decisions.nextNotes(token);
        }
        stdout.writeln(given);
      case _Reply(:final id, :final note):
        stdout.writeln(
          await client.decisions.reply(token, id, note, await _piped(input)),
        );
      case _Ask():
        stdout.writeln(await client.decisions.ask(token, await _piped(input)));
      case _OpenPage(:final file, :final topic):
        stdout.writeln(
          await client.pages.open(token, File(file).absolute.path, topic),
        );
      case _Publish(:final topic, :final answers):
        stdout.writeln(await client.pages.publish(token, topic, answers));
      case _Drop(:final topic):
        stdout.writeln(await client.pages.drop(token, topic));
      case _ReplyNote(:final note):
        stdout.writeln(
          await client.pages.reply(token, note, await _piped(input)),
        );
      case _ResolveNote(:final note):
        stdout.writeln(await client.pages.resolve(token, note));
      case _SetState(:final block, :final title, :final who):
        stdout.writeln(
          await client.state.setBlock(
            token,
            block,
            title,
            who,
            await _piped(input),
          ),
        );
      case _ItemState(
        :final block,
        :final kind,
        :final title,
        :final who,
        :final waits,
      ):
        stdout.writeln(
          await client.state.item(
            token,
            block,
            kind,
            title,
            who,
            waits,
            await _piped(input),
          ),
        );
      case _DoneState(:final block, :final line):
        stdout.writeln(await client.state.done(token, block, line));
      case _NextState(:final block, :final kind, :final title, :final line):
        stdout.writeln(
          await client.state.next(token, block, kind, title, line),
        );
      case _FactState(:final block, :final label, :final value):
        stdout.writeln(await client.state.fact(token, block, label, value));
      case _FlagState(:final block, :final title, :final line):
        stdout.writeln(await client.state.flag(token, block, title, line));
      case _DropState(:final block, :final line):
        stdout.writeln(await client.state.drop(token, block, line));
      case _ShowState():
        stdout.writeln(await client.state.show(token));
      case _ReplyState(:final block, :final question):
        stdout.writeln(
          await client.state.reply(
            token,
            block,
            question,
            await _piped(input),
          ),
        );
    }
    return 0;
  } on AgentException catch (error) {
    final what = switch ((call, error.kind)) {
      (_Send(), AgentErrorKind.blocked || AgentErrorKind.stopped) => 'not sent',
      _ => 'refused',
    };
    stdout.writeln('$what: ${error.message}');
    return 1;
  } on Exception catch (error) {
    stdout.writeln('failed: $error');
    return 1;
  } finally {
    client.close();
  }
}

/// What's piped in, without the newline a here-document ends with.
Future<String> _piped(Stream<List<int>> input) async {
  final text = await input.transform(utf8.decoder).join();
  return text.endsWith('\n') ? text.substring(0, text.length - 1) : text;
}

String _oneLine(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

sealed class _Call {
  const _Call();

  static _Call? parse(List<String> args) => switch (args) {
    ['agent', 'start', final role, ...final flags]
        when flags.contains('--session') =>
      _BringIn.parse(role, flags),
    ['agent', 'start', final role, ...final flags] => _Start.parse(role, flags),
    ['agent', 'send', final name] => _Send(name),
    ['agent', 'deny', final name, final approval] => _Deny(name, approval),
    ['agent', 'forward', final name, final item] => _Forward(name, item),
    ['agent', 'ls'] => const _List(),
    ['agent', 'stop', final name] => _Stop(name),
    ['agent', 'detach', final name] => _Detach(name),
    ['worktree', 'add', final branch] => _Worktree(branch),
    ['decision', 'open', ...final flags] => _Open.parse(flags),
    ['decision', 'show', final id] => _Show(id),
    ['decision', 'show', final id, '--version', final version] => _Show.parse(
      id,
      version,
    ),
    ['decision', 'list', '--open'] => const _ListOpen(),
    ['decision', 'find', ...final words] when words.isNotEmpty => _Find(
      words.join(' '),
    ),
    ['decision', 'patch', final id, final block] => _Patch(id, block),
    ['decision', 'capture', final id, ...final paths] when paths.isNotEmpty =>
      _Capture(id, paths),
    ['decision', 'wait', final id] => _Wait(id),
    ['decision', 'settle', final id, ...final options] => _Settle(id, options),
    ['decision', 'withdraw', final id] => _Withdraw(id),
    ['decision', 'link', final id, ...final commits] when commits.isNotEmpty =>
      _Link(id, commits),
    ['decision', 'watch'] => const _WatchNotes(),
    ['decision', 'reply', final id, final note] => _Reply(id, note),
    ['decision', 'ask'] => const _Ask(),
    ['page', 'open', ...final flags] => _OpenPage.parse(flags),
    ['page', 'publish', final topic] => _Publish(topic, const []),
    ['page', 'publish', final topic, '--answers', ...final notes]
        when notes.isNotEmpty =>
      _Publish(topic, notes),
    ['page', 'drop', final topic] => _Drop(topic),
    ['note', 'wait'] => const _WaitNotes(),
    ['note', 'reply', final note] => _ReplyNote(note),
    ['note', 'resolve', final note] => _ResolveNote(note),
    ['state', 'set', final block, ...final flags] => _SetState.parse(
      block,
      flags,
    ),
    ['state', 'item', final block, ...final flags] => _ItemState.parse(
      block,
      flags,
    ),
    ['state', 'done', final block, ...final words] when words.isNotEmpty =>
      _DoneState(block, words.join(' ')),
    [
      'state',
      'next',
      final block,
      ('--feature' || '--fix') && final flag,
      final title,
      ...final words,
    ]
        when words.isNotEmpty =>
      _NextState(
        block,
        flag == '--feature' ? StateItemKind.feature : StateItemKind.fix,
        title,
        words.join(' '),
      ),
    ['state', 'fact', final block, final label, ...final words]
        when words.isNotEmpty =>
      _FactState(block, label, words.join(' ')),
    ['state', 'flag', final block, final title, ...final words]
        when words.isNotEmpty =>
      _FlagState(block, title, words.join(' ')),
    ['state', 'drop', final block, ...final words] => _DropState(
      block,
      words.isEmpty ? null : words.join(' '),
    ),
    ['state', 'show'] => const _ShowState(),
    ['state', 'reply', final block, final question] => _ReplyState(
      block,
      question,
    ),
    _ => null,
  };
}

final class _Start extends _Call {
  const _Start(this.role, {this.name, this.worktree});

  final String role;
  final String? name;
  final String? worktree;

  static _Start? parse(String role, List<String> flags) {
    String? name;
    String? worktree;
    for (var i = 0; i < flags.length; i += 2) {
      if (i + 1 >= flags.length) return null;
      switch (flags[i]) {
        case '--name' when name == null:
          name = flags[i + 1];
        case '--worktree' when worktree == null:
          worktree = flags[i + 1];
        default:
          return null;
      }
    }
    return _Start(role, name: name, worktree: worktree);
  }
}

final class _BringIn extends _Call {
  const _BringIn(
    this.role,
    this.name,
    this.session, {
    required this.codex,
    required this.stop,
  });

  final String role;
  final String name;
  final String session;
  final bool codex;
  final bool stop;

  /// The call of [flags], or null for a flag that's unknown, given twice
  /// or missing its value, or no --name or --session.
  static _BringIn? parse(String role, List<String> flags) {
    String? name;
    String? session;
    final switches = <String>{};
    for (var i = 0; i < flags.length; i++) {
      switch (flags[i]) {
        case '--name' when name == null && i + 1 < flags.length:
          name = flags[++i];
        case '--session' when session == null && i + 1 < flags.length:
          session = flags[++i];
        case '--codex' || '--stop':
          if (!switches.add(flags[i])) return null;
        default:
          return null;
      }
    }
    if (name == null || session == null) return null;
    return _BringIn(
      role,
      name,
      session,
      codex: switches.contains('--codex'),
      stop: switches.contains('--stop'),
    );
  }
}

final class _Send extends _Call {
  const _Send(this.name);

  final String name;
}

final class _Deny extends _Call {
  const _Deny(this.name, this.approval);

  final String name;
  final String approval;
}

final class _Forward extends _Call {
  const _Forward(this.name, this.item);

  final String name;
  final String item;
}

final class _List extends _Call {
  const _List();
}

final class _Stop extends _Call {
  const _Stop(this.name);

  final String name;
}

final class _Detach extends _Call {
  const _Detach(this.name);

  final String name;
}

final class _Worktree extends _Call {
  const _Worktree(this.branch);

  final String branch;
}

final class _Open extends _Call {
  const _Open(
    this.topic,
    this.kind, {
    required this.waits,
    this.goesOnWith,
    this.at,
    this.on,
    this.from,
    this.answer,
  });

  final String topic;
  final DecisionKind kind;
  final bool waits;
  final String? goesOnWith;

  /// A check's `--answer`, the word its one answer says (S86); the server
  /// takes Done or Approve, and reads none as Done.
  final String? answer;

  /// A page's question: its state (`--at`), its element (`--on`) and the
  /// page's note its thread starts with (`--from`).
  final String? at;
  final String? on;
  final String? from;

  /// The call of [flags], or null for a flag that's unknown, given twice
  /// or missing its value, no --topic, or both --several and --check. The
  /// server refuses what the flags mean together.
  static _Open? parse(List<String> flags) {
    String? topic;
    String? goesOnWith;
    String? at;
    String? on;
    String? from;
    String? answer;
    final switches = <String>{};
    for (var i = 0; i < flags.length; i++) {
      switch (flags[i]) {
        case '--topic' when topic == null && i + 1 < flags.length:
          topic = flags[++i];
        case '--answer' when answer == null && i + 1 < flags.length:
          answer = flags[++i];
        case '--goes-on-with' when goesOnWith == null && i + 1 < flags.length:
          goesOnWith = flags[++i];
        case '--at' when at == null && i + 1 < flags.length:
          at = flags[++i];
        case '--on' when on == null && i + 1 < flags.length:
          on = flags[++i];
        case '--from' when from == null && i + 1 < flags.length:
          from = flags[++i];
        case '--waits' || '--several' || '--check':
          if (!switches.add(flags[i])) return null;
        default:
          return null;
      }
    }
    if (topic == null) return null;
    final kind = switch ((
      switches.contains('--several'),
      switches.contains('--check'),
    )) {
      (true, true) => null,
      (true, false) => DecisionKind.several,
      (false, true) => DecisionKind.check,
      (false, false) => DecisionKind.one,
    };
    if (kind == null) return null;
    return _Open(
      topic,
      kind,
      waits: switches.contains('--waits'),
      goesOnWith: goesOnWith,
      at: at,
      on: on,
      from: from,
      answer: answer,
    );
  }
}

final class _Show extends _Call {
  const _Show(this.id, {this.version});

  final String id;
  final int? version;

  /// The call, or null when [version] is no number from 1.
  static _Show? parse(String id, String version) {
    final number = int.tryParse(version);
    if (number == null || number < 1) return null;
    return _Show(id, version: number);
  }
}

final class _ListOpen extends _Call {
  const _ListOpen();
}

final class _Find extends _Call {
  const _Find(this.text);

  final String text;
}

final class _Patch extends _Call {
  const _Patch(this.id, this.block);

  final String id;
  final String block;
}

final class _Capture extends _Call {
  const _Capture(this.id, this.paths);

  final String id;
  final List<String> paths;
}

final class _Wait extends _Call {
  const _Wait(this.id);

  final String id;
}

final class _Settle extends _Call {
  const _Settle(this.id, this.options);

  final String id;
  final List<String> options;
}

/// `decision withdraw`, its reason piped in (S83).
final class _Withdraw extends _Call {
  const _Withdraw(this.id);

  final String id;
}

final class _Link extends _Call {
  const _Link(this.id, this.commits);

  final String id;
  final List<String> commits;
}

final class _WatchNotes extends _Call {
  const _WatchNotes();
}

/// Claude's AskUserQuestion hook's call (S66), the call's input piped in.
final class _Ask extends _Call {
  const _Ask();
}

final class _Reply extends _Call {
  const _Reply(this.id, this.note);

  final String id;
  final String note;
}

final class _OpenPage extends _Call {
  const _OpenPage(this.file, this.topic);

  final String file;
  final String topic;

  /// The call of [flags], the file and `--topic <topic>` in either order,
  /// or null for another flag, a second file, or no topic.
  static _OpenPage? parse(List<String> flags) {
    String? file;
    String? topic;
    for (var i = 0; i < flags.length; i++) {
      switch (flags[i]) {
        case '--topic' when topic == null && i + 1 < flags.length:
          topic = flags[++i];
        case final arg when file == null && !arg.startsWith('--'):
          file = arg;
        default:
          return null;
      }
    }
    if (file == null || topic == null) return null;
    return _OpenPage(file, topic);
  }
}

final class _Publish extends _Call {
  const _Publish(this.topic, this.answers);

  final String topic;
  final List<String> answers;
}

/// `page drop` (S83).
final class _Drop extends _Call {
  const _Drop(this.topic);

  final String topic;
}

final class _WaitNotes extends _Call {
  const _WaitNotes();
}

final class _ReplyNote extends _Call {
  const _ReplyNote(this.note);

  final String note;
}

final class _ResolveNote extends _Call {
  const _ResolveNote(this.note);

  final String note;
}

final class _SetState extends _Call {
  const _SetState(this.block, {this.title, this.who});

  final String block;
  final String? title;

  /// The names of --who, none to clear them; null without it.
  final List<String>? who;

  /// The call of [flags], or null for a flag that's unknown, given twice
  /// or missing its value. --who takes the names up to the next flag.
  static _SetState? parse(String block, List<String> flags) {
    String? title;
    List<String>? who;
    for (var i = 0; i < flags.length; i++) {
      switch (flags[i]) {
        case '--title' when title == null && i + 1 < flags.length:
          title = flags[++i];
        case '--who' when who == null:
          who = [];
          while (i + 1 < flags.length && !flags[i + 1].startsWith('--')) {
            who.add(flags[++i]);
          }
        default:
          return null;
      }
    }
    return _SetState(block, title: title, who: who);
  }
}

final class _ItemState extends _Call {
  const _ItemState(this.block, {this.kind, this.title, this.who, this.waits});

  final String block;

  /// A feature for --feature, a fix for --fix, with [title]; null for
  /// neither.
  final StateItemKind? kind;
  final String? title;

  /// The names of --who, none to clear them; null without it.
  final List<String>? who;
  final String? waits;

  /// The call of [flags], or null for a flag that's unknown, given twice
  /// or missing its value, or --feature with --fix. --who takes the names
  /// up to the next flag.
  static _ItemState? parse(String block, List<String> flags) {
    StateItemKind? kind;
    String? title;
    List<String>? who;
    String? waits;
    for (var i = 0; i < flags.length; i++) {
      final hasValue = i + 1 < flags.length;
      switch (flags[i]) {
        case '--feature' || '--fix' when kind == null && hasValue:
          kind = flags[i] == '--feature'
              ? StateItemKind.feature
              : StateItemKind.fix;
          title = flags[++i];
        case '--waits' when waits == null && hasValue:
          waits = flags[++i];
        case '--who' when who == null:
          who = [];
          while (i + 1 < flags.length && !flags[i + 1].startsWith('--')) {
            who.add(flags[++i]);
          }
        default:
          return null;
      }
    }
    return _ItemState(block, kind: kind, title: title, who: who, waits: waits);
  }
}

final class _DoneState extends _Call {
  const _DoneState(this.block, this.line);

  final String block;
  final String line;
}

final class _NextState extends _Call {
  const _NextState(this.block, this.kind, this.title, this.line);

  final String block;
  final StateItemKind kind;
  final String title;
  final String line;
}

final class _FactState extends _Call {
  const _FactState(this.block, this.label, this.value);

  final String block;
  final String label;
  final String value;
}

final class _FlagState extends _Call {
  const _FlagState(this.block, this.title, this.line);

  final String block;
  final String title;
  final String line;
}

final class _DropState extends _Call {
  const _DropState(this.block, this.line);

  final String block;

  /// Its last line; null for none, as a fact or a flag needs.
  final String? line;
}

final class _ShowState extends _Call {
  const _ShowState();
}

final class _ReplyState extends _Call {
  const _ReplyState(this.block, this.question);

  final String block;
  final String question;
}
