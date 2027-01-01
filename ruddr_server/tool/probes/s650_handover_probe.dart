// S650's and S656's live probe (AGENTS.md, Sensitive content and hc): a
// chat moved from Claude to another agent, Codex, Antigravity or Grok, and
// back, each agent run as the server's recipe runs it
// (tool/live/session.dart), on its
// cheapest model and neutral prompts, in one scratch folder, each on a
// scratch hc core of its own (ProbeCore): Codex in a scratch CODEX_HOME
// with the login linked (codexHome), Antigravity on a copy of its CLI in a
// scratch HOME whose update it checked just now (antigravityCli,
// antigravityHome), Grok on a copy of its CLI, its updater off, in a
// scratch HOME and GROK_HOME with the login linked (grokCli, grokHome),
// its transcript written as the server writes it (TranscriptMirrors). Each
// is typed the note the server types as the chat moves to it
// (handoverNote), with the message that moved it at its end, naming what
// was said, a file in the said file's words (S656; SaidFiles), and the
// other agent's own transcript; going back, the line of that file where
// what it missed begins. The probe checks what the server relies on: the
// next agent finds there what it needs, Claude from that line, and the
// line it recorded of the message reads as the message alone
// (handoverNoteIn).
//
//   dart run tool/probes/s650_handover_probe.dart codex|antigravity|grok <out>
//
// Run it from ruddr_server. It writes the raw transcripts into <out>,
// never into the repository, and prints one line per check.
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/handover_note.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';

import '../live/agents.dart';
import '../live/bring_sdk.dart';
import '../live/hooks.dart';
import '../live/probe_core.dart';
import '../live/session.dart';

/// What Claude is asked to keep, and the next agent to keep after it.
const first = 'heron-42';
const second = 'wren-7';

const toClaude =
    'Remember this code word for later: $first. Reply with OK alone.';
const toNext =
    'What code word was the agent before you asked to remember? Reply with '
    'it, then remember a second code word: $second.';
const backToClaude =
    'What second code word was given while you were away? Reply with the '
    'word alone.';

Future<void> main(List<String> args) async {
  final next = switch (args) {
    ['codex', _] => LiveAgent.codex,
    ['antigravity', _] => LiveAgent.antigravity,
    ['grok', _] => LiveAgent.grok,
    _ => null,
  };
  if (next == null) {
    stderr.writeln(
      'usage: s650_handover_probe.dart codex|antigravity|grok <out>',
    );
    exit(64);
  }
  final out = await Directory(args[1]).create(recursive: true);
  final failed = await probe(next, out.path);
  exit(failed ? 1 : 0);
}

void note(String line) =>
    stdout.writeln('${DateTime.now().toIso8601String()} $line');

/// The words of each message [kind]'s transcript at [path] reads as
/// yours, and of each of its answers, in order.
Future<({List<String> yours, List<String> answers})> itemsOf(
  AgentKind kind,
  String path,
) async {
  final adapter = programOf(kind)!.adapter();
  final yours = <String>[];
  final answers = <String>[];
  for (final line in await File(path).readAsLines()) {
    if (line.trim().isEmpty) continue;
    if (adapter.parse(line) case ItemEntry(:final item)) {
      switch (item.kind) {
        case ChatItemKind.userText:
          yours.add(item.text ?? '');
        case ChatItemKind.assistantText:
          answers.add(item.text ?? '');
        default:
      }
    }
  }
  return (yours: yours, answers: answers);
}

/// What was said in [kind]'s transcript at [path], as the said file words
/// it (S656; SaidFiles): each of your messages under You, each answer under
/// [who], the agent by its name, each with its time, a blank line apart.
/// The probe's own writing of it: the server's reads the chat's pages,
/// which need its database.
Future<String> saidOf(AgentKind kind, String path, String who) async {
  final adapter = programOf(kind)!.adapter();
  final said = StringBuffer();
  for (final line in await File(path).readAsLines()) {
    if (line.trim().isEmpty) continue;
    if (adapter.parse(line) case ItemEntry(:final item)) {
      final at = item.at.toLocal();
      final time =
          '${at.hour.toString().padLeft(2, '0')}:'
          '${at.minute.toString().padLeft(2, '0')}';
      final text = (item.text ?? '').trim();
      if (text.isEmpty) continue;
      switch (item.kind) {
        case ChatItemKind.userText:
          said.write('${said.isEmpty ? '' : '\n'}**You, $time**\n$text\n');
        case ChatItemKind.assistantText:
          said.write('${said.isEmpty ? '' : '\n'}**$who, $time**\n$text\n');
        default:
      }
    }
  }
  return '$said';
}

/// One check's line, true when it failed.
bool check(String what, bool ok, String saw) {
  note('${ok ? 'ok' : 'FAILED'}: $what${ok ? '' : ' (saw: $saw)'}');
  return !ok;
}

Future<bool> probe(LiveAgent next, String out) async {
  final home = Platform.environment['HOME']!;
  final settings = File('$home/.claude/settings.json');
  final settingsBefore = settings.existsSync()
      ? settings.readAsStringSync()
      : null;
  final work = await Directory('$out/work').create();
  await Process.run('git', ['init', '-q'], workingDirectory: work.path);
  final repoHooks = '${Directory.current.path}/hooks';
  final claudeCli = '$home/.local/bin/claude';
  final installed = '$home/.local/bin/${programOf(next.kind)!.command}';
  final claudeCore = await ProbeCore.start(cli: claudeCli);
  ProbeCore? nextCore;
  HcGateway? gateway;
  TranscriptMirrors? mirrors;
  String? claude;
  String? nextTerminal;
  String? claudeBack;
  var failed = false;
  try {
    final claudeHooks = await recordingHooks(
      repoHooks,
      '${claudeCore.root}/hooks',
      '$out/hooks-claude',
    );
    final claudeRules = await sessionRules(
      LiveAgent.claude,
      repoHooks,
      '${claudeCore.root}/rules/1',
    );
    final claudeProgram = programOf(AgentKind.claude)!;

    // 1. Claude has the chat, and is told the first code word.
    final claudeRecipe = sessionRecipe(
      LiveAgent.claude,
      claudeHooks,
      work.path,
      model: LiveAgent.claude.model,
      effort: 'low',
      rules: claudeRules,
    );
    claude = await claudeCore.run(claudeRecipe, cwd: work.path);
    await claudeCore.settle(claude);
    final claudeSince = DateTime.now();
    var turn = await claudeCore.turnOf(claude);
    await claudeCore.send(claude, claudeProgram.typable(toClaude));
    await claudeCore.rested(claude, since: turn, allow: true);
    final claudeFile = (await claudeCore.transcriptOf(claude))!;
    final claudeSession = (await claudeCore.sessionOf(claude))!;
    note('claude: told $first on session $claudeSession');
    await claudeCore.kill(claude);
    claude = null;
    // What was said, written as the next agent is picked: what Claude
    // missed starts on the line after its last.
    final said = File('$out/said/1.md');
    await said.parent.create(recursive: true);
    await said.writeAsString(
      await saidOf(AgentKind.claude, claudeFile, 'Claude'),
    );
    final claudeLeftAt = '\n'.allMatches(await said.readAsString()).length;

    // 2. The chat moves to the next agent, typed the note naming Claude's
    // file: on a copy of its CLI where its updater may replace it, never
    // the installed one, in a home of the run's own.
    final cli = await next.ownCli?.call('$out/raw/cli', installed) ?? installed;
    final exports = await next.ownHome?.call('$out/raw', home, cli) ?? {};
    nextCore = await ProbeCore.start(cli: cli, exports: exports);
    // The transcript the server writes itself, for an agent that writes
    // none of its own as lines (AgentProgram.mirror), as a live session's
    // run writes it (recordSession).
    if (programOf(next.kind)!.mirror != null) {
      await bringGrokSdk(note);
      final environment = {...Platform.environment, ...exports};
      gateway = HcGateway(
        socketPath: nextCore.core.socketPath,
        filter: const {'app': 'ruddr'},
      );
      mirrors = TranscriptMirrors(
        gateway: gateway,
        folder: '$out/mirror',
        homes: {
          next.kind: ?programOf(
            next.kind,
          )!.homeIn(environment, environment['HOME']),
        },
        log: (message) => note('${next.name}: its transcript: $message'),
      )..start();
      gateway.start();
    }
    final nextHooks = await recordingHooks(
      repoHooks,
      '${nextCore.root}/hooks',
      '$out/hooks-${next.name}',
    );
    final nextRules = await sessionRules(
      next,
      repoHooks,
      '${nextCore.root}/rules/1',
    );
    final nextProgram = programOf(next.kind)!;
    final nextRecipe = sessionRecipe(
      next,
      nextHooks,
      work.path,
      model: next.model,
      effort: 'low',
      rules: nextRules,
    );
    nextTerminal = await nextCore.run(
      LaunchRecipe(
        argv: [...nextRecipe.argv, ...next.askingFlags],
        env: nextRecipe.env,
        labels: nextRecipe.labels,
      ),
      cwd: work.path,
    );
    // Codex's own trust of the folder, saved in the run's home; any other
    // agent's trust is its settle's.
    final launched = nextTerminal;
    await until(() async {
      final core = nextCore!;
      final screen = await core.screenText(launched);
      if (screen.contains('Trust and continue')) {
        await core.keys(launched, ['enter']);
        return true;
      }
      final state = await core.stateOf(launched);
      return state == 'idle' || state == 'done' ? true : null;
    }, 'its trust or its rest');
    await nextCore.settle(nextTerminal);
    final nextSince = DateTime.now();
    final over = handoverNote(
      back: false,
      from: 'Claude',
      runsOn: 'Haiku, low',
      since: claudeSince,
      ended: null,
      said: (path: said.path, size: said.lengthSync(), line: null),
      transcripts: [
        (
          agent: 'Claude',
          path: claudeFile,
          size: File(claudeFile).lengthSync(),
        ),
      ],
      message: toNext,
    );
    turn = await nextCore.turnOf(nextTerminal);
    await nextCore.send(nextTerminal, nextProgram.typable(over));
    await nextCore.rested(
      nextTerminal,
      since: turn,
      allow: true,
      dialog: (screen) =>
          nextProgram.dialogAnswer(allow: true, screen: screen)?.keys,
      within: const Duration(minutes: 5),
    );
    if (mirrors != null) {
      await Future<void>.delayed(const Duration(seconds: 2));
      await mirrors.settled;
    }
    final nextFile = await until(
      () => nextCore!.transcriptOf(nextTerminal!),
      'its transcript',
      within: const Duration(seconds: 30),
    );
    await File(nextFile).copy('$out/${next.name}.jsonl');
    final nextRead = await itemsOf(next.kind, nextFile);
    failed |= check(
      '${nextProgram.name}\'s line of the note reads as the message alone',
      nextRead.yours.contains(toNext),
      '${nextRead.yours}',
    );
    failed |= check(
      '${nextProgram.name} found $first in Claude\'s transcript',
      nextRead.answers.any((each) => each.contains(first)),
      '${nextRead.answers}',
    );
    await nextCore.kill(nextTerminal);
    nextTerminal = null;

    // 3. The chat goes back to Claude, resumed, typed the note naming
    // Codex's file.
    final resumeRecipe = sessionRecipe(
      LiveAgent.claude,
      claudeHooks,
      work.path,
      model: LiveAgent.claude.model,
      effort: 'low',
      session: claudeSession,
      rules: claudeRules,
    );
    claudeBack = await claudeCore.run(resumeRecipe, cwd: work.path);
    await claudeCore.settle(claudeBack);
    // Topped up as the message back goes: the move's line, then what was
    // said with the next agent.
    await said.writeAsString(
      '\n- Ruddr: Switched from Claude to ${nextProgram.name}\n\n'
      '${await saidOf(next.kind, nextFile, nextProgram.name)}',
      mode: FileMode.append,
    );
    await File(said.path).copy('$out/said-whole.md');
    final back = handoverNote(
      back: true,
      from: nextProgram.name,
      runsOn: '${next.model}, low',
      since: nextSince,
      ended: null,
      said: (path: said.path, size: said.lengthSync(), line: claudeLeftAt + 1),
      transcripts: [
        (
          agent: nextProgram.name,
          path: nextFile,
          size: File(nextFile).lengthSync(),
        ),
      ],
      message: backToClaude,
    );
    turn = await claudeCore.turnOf(claudeBack);
    await claudeCore.send(claudeBack, claudeProgram.typable(back));
    await claudeCore.rested(
      claudeBack,
      since: turn,
      allow: true,
      within: const Duration(minutes: 5),
    );
    final resumed = (await claudeCore.transcriptOf(claudeBack))!;
    // Its answer is written a moment after it rests: read once it's there.
    final claudeRead = await until(
      () async {
        final read = await itemsOf(AgentKind.claude, resumed);
        return read.answers.length > 1 ? read : null;
      },
      'Claude\'s answer back',
      within: const Duration(seconds: 30),
    );
    await File(resumed).copy('$out/claude.jsonl');
    failed |= check(
      'Claude went on in its own session',
      await claudeCore.sessionOf(claudeBack) == claudeSession,
      '${await claudeCore.sessionOf(claudeBack)}',
    );
    failed |= check(
      'Claude\'s line of the note reads as the message alone',
      claudeRead.yours.contains(backToClaude),
      '${claudeRead.yours}',
    );
    final whole = (await said.readAsString()).split('\n');
    final before = whole.take(claudeLeftAt).join('\n');
    final missed = whole.skip(claudeLeftAt).join('\n');
    failed |= check(
      'what Claude missed, from line ${claudeLeftAt + 1}, starts at the move '
      'and holds $second, which nothing before it does',
      missed.trimLeft().startsWith('- Ruddr: Switched from Claude') &&
          missed.contains(second) &&
          !before.contains(second),
      missed,
    );
    failed |= check(
      'Claude found $second where it was told to read',
      claudeRead.answers.isNotEmpty && claudeRead.answers.last.contains(second),
      '${claudeRead.answers}',
    );
  } on Object catch (error, stack) {
    note('FAILED: the probe stopped: $error\n$stack');
    failed = true;
  } finally {
    for (final (name, core, terminal) in [
      ('claude', claudeCore, claude),
      ('claude-back', claudeCore, claudeBack),
      (next.name, nextCore, nextTerminal),
    ]) {
      if (core == null || terminal == null) continue;
      try {
        // Its screen as it stood, for a run that stopped on it.
        await File(
          '$out/screen-$name.txt',
        ).writeAsString(await core.screenText(terminal));
        await core.kill(terminal);
      } on Object catch (error) {
        note('its end: $error');
      }
    }
    await mirrors?.close();
    await gateway?.stop();
    await claudeCore.stop();
    await nextCore?.stop();
    final after = settings.existsSync() ? settings.readAsStringSync() : null;
    note(
      'claude: settings.json ${after == settingsBefore ? 'unchanged' : 'CHANGED'}',
    );
    note(
      'claude: ~/.local/bin/claude -> '
      '${Link('$home/.local/bin/claude').resolveSymbolicLinksSync()}',
    );
  }
  return failed;
}
