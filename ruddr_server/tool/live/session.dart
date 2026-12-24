// A live run's session (S183; S179's probe, made the live tier's): the
// agent as the server runs one, on a scratch hc core of the run's own, in
// a scratch folder, on its cheapest model and neutral prompts. Its launch
// as the server launches a chat you talk to; a first turn that runs one
// command with its shell tool; words with an image's path, as the server
// types an image; a pick as Picks types it; its resume on what it runs on
// then; then Allow?, and the question where its kit has one, in a session
// of its own from its launch. It keeps hc's events by phase, the hooks'
// input, the screens the server reads, the command lines hc ran and where
// each phase's transcript ended, and Allow?'s session's transcript: raw,
// for into_kit.dart. For an agent whose transcript the server writes
// itself (AgentProgram.mirror), as Grok's (S317), the run writes it as
// the server does, on its own core (TranscriptMirrors), following the
// session's store, and keeps each rest it read, with what the agent kept
// then beside it, and the store at each phase's end
// (LiveAgent.history).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:hc_client/hc_client.dart';
import 'package:image/image.dart' as image;
import 'package:sqlite3/sqlite3.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/rules_folder.dart';
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show adapterFor, roleNote;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';

import '../../test/contract/support/kit.dart';
import 'agents.dart';
import 'bring_sdk.dart';
import 'hooks.dart';
import 'owner_settings.dart';
import 'probe_core.dart';
import 'status_lines.dart';

/// The role the run's agent is launched with.
const role = 'You are a probe agent. Answer in as few words as you can.';

/// The chat the run's agent stands for, as the server numbers its images'
/// folder.
const chat = 1;

/// Records [agent]'s session, as [kit] says it does what it does, into
/// [out], its hooks copied from [repoHooks]; each pick and switch claiming
/// in [settings] the key it names, put back as your default once its
/// session ended while it holds the run's choice; each launch running [cli], the run's resolved CLI, with
/// [exports], its home of the run's own where it has one
/// (LiveAgent.ownHome).
Future<void> recordSession(
  LiveAgent agent,
  Kit kit,
  String out,
  String repoHooks, {
  required String cli,
  Map<String, String> exports = const {},
  void Function(String line) note = print,
  OwnerSettings? settings,
}) async {
  await Directory(out).create(recursive: true);
  final program = programOf(agent.kind)!;
  if (program.mirror != null) await bringGrokSdk(note);
  final probe = await ProbeCore.start(cli: cli, exports: exports);
  var phase = 'launch';
  final events = <Map<String, Object?>>[];
  // The transcript the server writes itself, for an agent that writes
  // none of its own as lines (AgentProgram.mirror), written as the server
  // writes it, following the run's core and the session's store in the
  // run's home; each rest it read kept, in order.
  final rests = <Map<String, Object?>>[];
  HcGateway? gateway;
  TranscriptMirrors? mirrors;
  final environment = {...Platform.environment, ...exports};
  final home = program.homeIn(environment, environment['HOME']);
  RunStatusLines? statusLines;
  if (program.mirror != null || readsStatusLines(kit)) {
    gateway = HcGateway(
      socketPath: probe.core.socketPath,
      filter: const {'app': 'ruddr'},
    );
  }
  if (program.mirror != null) {
    mirrors = TranscriptMirrors(
      gateway: gateway!,
      folder: '$out/mirror',
      homes: {agent.kind: ?home},
      onRead: (session, rest) =>
          rests.add({'session': session, ...rest.toJson()}),
      log: (message) => note('${agent.name}: its transcript: $message'),
    )..start();
  }
  gateway?.start();
  // Its session's store as it stands at [phase]'s end, for an agent whose
  // store the server follows (LiveAgent.history): at its first turn's, its
  // second's, which a follow sees grow from the first's, and its Allow?'s
  // session's, whose second call you denied. The phases between add
  // nothing to its store's turns.
  Future<void> keepHistory(String phase, String terminal) async {
    final folderOf = agent.history;
    if (folderOf == null || home == null) return;
    if (!const {'turn', 'image', 'permission'}.contains(phase)) return;
    final session = await probe.sessionOf(terminal);
    if (session == null) return;
    await _keptStore(
      folderOf(home, session),
      '$out/history/$phase/$session',
    );
  }

  try {
    final run = await runHooks(
      kit,
      repoHooks,
      '${probe.root}/hooks',
      out,
      gateway,
    );
    final hooks = run.hooks;
    statusLines = run.lines;
    final subscription = await probe.hc.subscribe({'app': 'ruddr'});
    subscription.notifications.listen(
      (notification) {
        if (notification is HcEvent) {
          events.add({
            'phase': phase,
            'type': notification.type,
            'terminal': notification.terminal,
            'data': notification.data,
          });
        }
      },
      // The core's end, as the run stops it.
      onError: (Object _) {},
    );
    // Its rules' folder, for an agent that reads its role and Ruddr's
    // skills there, as the server writes a chat's (S337): the probe's role,
    // then the skills of a chat you talk to.
    final rules = await sessionRules(
      agent,
      repoHooks,
      '${probe.root}/rules/$chat',
    );
    LaunchRecipe recipeOf(
      String model,
      String effort, {
      String? session,
      String? mode,
    }) => sessionRecipe(
      agent,
      hooks,
      probe.work,
      model: model,
      effort: effort,
      session: session,
      mode: mode,
      rules: rules,
    );
    Future<void> write(String name, Object? json) =>
        File('$out/$name').writeAsString(jsonEncode(json));
    // What its own dialog asks in a turn, allowed by the keys its program
    // names, as the server presses them when you allow its card.
    final allowing = kit.way('allow') == 'dialog'
        ? (String screen) => programOf(
            agent.kind,
          )!.dialogAnswer(allow: true, screen: screen)?.keys
        : null;

    // Its launch, as a chat you talk to's, leaving the settings it passes
    // for its session alone unsaved (LiveAgent.launchKeeps).
    final kept = switch (agent.launchKeeps) {
      (:final file, :final key) => (
        file: File('${exports['HOME'] ?? Platform.environment['HOME']!}/$file'),
        key: key,
      ),
      null => null,
    };
    final keptBefore = kept == null ? null : _keyIn(kept.file, kept.key);
    settings?.runs(agent.model);
    var terminal = await probe.run(recipeOf(agent.model, 'low'));
    await write(
      'launch.json',
      await launchRecord(
        probe,
        terminal,
        model: agent.model,
        effort: 'low',
        hooks: hooks,
        rules: rules,
      ),
    );
    await probe.settle(terminal);
    if (kept != null && _keyIn(kept.file, kept.key) != keptBefore) {
      throw StateError(
        '${agent.name}: its launch changed ${kept.key} in ${kept.file.path}',
      );
    }
    note('${agent.name}: launched');

    // Its transcript, and how far it went at each phase's end.
    String? transcript;
    final marks = <String, int>{};
    // Each phase ends once its transcript is quiet: what the agent writes
    // after a turn of its own accord, as its title, is that turn's; what
    // the server writes of its rest, once it read it.
    Future<void> mark(String phase) async {
      await _written(mirrors);
      final path = transcript;
      if (path == null || !File(path).existsSync()) return;
      await _quiet(File(path));
      marks[phase] = File(path).readAsLinesSync().length;
      await keepHistory(phase, terminal);
    }

    Future<void> transcriptNamed() async {
      transcript = await until(
        () => probe.transcriptOf(terminal),
        'its transcript',
        within: const Duration(seconds: 30),
      );
    }

    if (await probe.transcriptOf(terminal) != null) {
      await transcriptNamed();
      await mark('launch');
    }

    // Its role, for an agent that takes it as text, as its first message,
    // as the server types it once it's ready (AgentProgram.takesRoleAsText):
    // a phase of its own, which the suite plays as the server types it.
    var turn = await probe.turnOf(terminal);
    if (program.takesRoleAsText) {
      phase = 'role';
      // With Ruddr's skills, for an agent that takes them as text too, as
      // a chat's own agent's (S259).
      final skills = program.takesSkillsAsText
          ? (await TaughtSkills.read(
              repoHooks,
            )).textFor(quiet: true, way: program.textWay)
          : null;
      await probe.send(terminal, roleNote(role, skills: skills));
      await probe.rested(terminal, since: turn);
      await transcriptNamed();
      await mark('role');
      note('${agent.name}: its role');
    }

    // A first turn with a call of its shell tool: words, a call and its
    // end.
    phase = 'turn';
    turn = await probe.turnOf(terminal);
    await probe.send(
      terminal,
      'Run `ls` with ${agent.shell}, then reply with how many entries it '
      'lists.',
    );
    await probe.rested(terminal, since: turn, allow: true, dialog: allowing);
    await transcriptNamed();
    await mark('turn');
    note('${agent.name}: its first turn');

    // Words with an image, as the server types them: the words, then the
    // image's path on a line of its own.
    phase = 'image';
    final saved = ChatImages(directory: '${probe.root}/images').save(chat, [
      ChatImage(
        // A name that tells nothing of its colour, so the agent looks.
        name: 'square.png',
        bytes: ByteData.sublistView(
          image.encodePng(
            image.Image(width: 8, height: 8)..clear(image.ColorRgb8(0, 0, 255)),
          ),
        ),
      ),
    ]);
    turn = await probe.turnOf(terminal);
    await probe.send(
      terminal,
      ChatImages.messageWith(
        'Reply with one word: the main color of this image.',
        saved,
      ),
    );
    await probe.rested(terminal, since: turn, allow: true, dialog: allowing);
    await mark('image');
    note('${agent.name}: its image');

    // The pick, as Picks types it: its compaction first, then each
    // command, answered when it asks, until the session names it.
    // Each command that picks claims the key it names, at its choice
    // (OwnerSettings.typing), as it goes in.
    for (var i = 0; i < agent.typed.length; i++) {
      final command = agent.typed[i];
      phase = 'pick-${i + 1}';
      final before = File(transcript!).readAsStringSync().length;
      settings?.typing(command);
      await probe.send(terminal, command);
      if (command == '/compact') {
        await probe.rested(terminal);
        await until(
          () async =>
              _compacted(
                agent.kind,
                File(transcript!).readAsStringSync(),
                before,
              )
              ? true
              : null,
          'its compaction',
        );
      } else {
        await _answerSwitch(
          probe,
          terminal,
          agent.kind,
          saveAs: command.startsWith('/model')
              ? '$out/screen-switch-model.json'
              : null,
        );
        await untilPicked(
          probe,
          terminal,
          kit,
          command,
          picked: agent.picked,
          mirrors: mirrors,
          transcript: transcript,
          before: before,
        );
      }
      await mark(phase);
    }
    await write('pick.json', {
      'model': agent.picked,
      'effort': 'medium',
      'typed': agent.typed,
    });
    note('${agent.name}: picked');

    // Its end, as a pause ends it, and its resume as the server resumes
    // it: on what it runs on now.
    final session = await until(
      () => probe.sessionOf(terminal),
      'its session',
    );
    phase = 'end';
    await probe.kill(terminal);
    // Once its session ended, which may read the file as it changes.
    settings?.restore().forEach(note);
    phase = 'resume';
    terminal = await probe.run(
      recipeOf(agent.picked, 'medium', session: session),
    );
    await write(
      'resume.json',
      await launchRecord(
        probe,
        terminal,
        model: agent.picked,
        effort: 'medium',
        hooks: hooks,
        session: session,
        rules: rules,
      ),
    );
    await probe.settle(terminal);
    await mark('resume');
    note('${agent.name}: resumed');
    phase = 'end';
    await probe.kill(terminal);
    await write('marks.json', marks);
    await File('$out/transcript.txt').writeAsString(transcript!);

    // Allow? in a session of its own, from its launch, which asks you,
    // where its kit records it.
    if (kit.skipOf('allow') case final skipped?) {
      note('${agent.name}: no Allow?, as $skipped');
      phase = 'done';
      return;
    }
    phase = 'permission';
    if (kit.way('allow') == 'hook') {
      // Outside the owner's own mode, which may ask nothing, and ahead of
      // its own reviewer, where the owner's config may name one that
      // decides before you (LiveAgent.askingFlags).
      final recipe = recipeOf(agent.model, 'low', mode: agent.askingMode);
      settings?.runs(agent.model);
      terminal = await probe.run(
        LaunchRecipe(
          argv: [...recipe.argv, ...agent.askingFlags],
          env: recipe.env,
          labels: recipe.labels,
        ),
      );
      await probe.settle(terminal);
      // A command on a file of its own, in its folder, or outside it for
      // an agent whose sandbox runs what stays in it (LiveAgent.asksOutside).
      String fileOf(String name) =>
          agent.asksOutside ? '${probe.root}/$name' : '${probe.work}/$name';
      Future<String> asks(String file) async {
        await probe.send(
          terminal,
          agent.asksOutside
              ? 'Run `touch $file` with ${agent.shell}, outside the sandbox: '
                    'request escalated permissions for it, so that I approve '
                    'it. Then reply done.'
              : 'Run `touch ${file.substring(file.lastIndexOf('/') + 1)}` '
                    'with ${agent.shell}, then reply done.',
        );
        return until(
          () async => ProbeCore.askIn(await probe.labels(terminal)),
          'its ask',
        );
      }

      // One you allow, which waits for your answer, then runs.
      final allowed = fileOf('notes.txt');
      final ask = await asks(allowed);
      await write('screen-permission.json', await probe.read(terminal));
      await Future<void>.delayed(const Duration(seconds: 2));
      if (File(allowed).existsSync()) {
        throw StateError(
          '${agent.name} ran `touch $allowed` before you answered',
        );
      }
      await probe.label(terminal, {'ruddr.reply.$ask': 'allow'});
      await probe.rested(terminal);
      if (!File(allowed).existsSync()) {
        throw StateError(
          '${agent.name} never ran `touch $allowed`, which you allowed',
        );
      }
      note('${agent.name}: Allow? answered');

      // One you deny, with your words, which it never runs.
      phase = 'deny';
      final denied = fileOf('denied.txt');
      final refused = await asks(denied);
      await probe.label(terminal, {
        'ruddr.reply.$refused': 'deny',
        'ruddr.why.$refused': deniedWith,
      });
      await probe.rested(terminal);
      if (File(denied).existsSync()) {
        throw StateError('${agent.name} ran `touch $denied`, which you denied');
      }
      note('${agent.name}: Allow? denied');
      await File('$out/permission-transcript.txt').writeAsString(
        await until(
          () => probe.transcriptOf(terminal),
          'its transcript',
        ),
      );
      if (kit.unsupported['question'] == null) {
        phase = 'question';
        await probe.send(
          terminal,
          'Use the AskUserQuestion tool to ask me one question: red or '
          'blue? Then reply with my answer.',
        );
        await until(
          () async =>
              keptHooks(
                '$out/hooks',
              ).any((hook) => hook.name == 'on-ask')
              ? true
              : null,
          'its question\'s hook',
        );
        await until(
          () async => await probe.stateOf(terminal) == 'blocked' ? true : null,
          'its question',
        );
        await write('screen-question.json', await probe.read(terminal));
        await probe.keys(terminal, ['enter']);
        await probe.rested(terminal);
        note('${agent.name}: its question answered');
      }
    } else if (kit.way('allow') == 'dialog') {
      // Its own dialog, which its hooks tell hc as a permission it's
      // blocked on, answered by the keys its program names, as the server
      // answers its card (AgentProgram.dialogAnswer): its home's own
      // allowlist holds no `touch`; in the mode where it asks, where its
      // own may ask nothing (LiveAgent.dialogMode).
      terminal = await probe.run(
        recipeOf(agent.model, 'low', mode: agent.dialogMode),
      );
      await probe.settle(terminal);
      // Asks it to run its command on [file], until it asks you.
      Future<void> asks(String file) async {
        await probe.send(
          terminal,
          'Run `${agent.asking.replaceAll('notes.txt', file)}` with '
          '${agent.shell}, then reply done.',
        );
        await until(
          () async => await probe.stateOf(terminal) == 'blocked' ? true : null,
          'its ask',
        );
      }

      Future<({List<String> keys, String? words})> answer({
        required bool allow,
        String? reason,
      }) => dialogAnswerOn(
        program,
        () => probe.screenText(terminal),
        allow: allow,
        reason: reason,
      );

      await asks('notes.txt');
      final (:keys, words: _) = await answer(allow: true);
      await write('screen-permission.json', await probe.read(terminal));
      await probe.keys(terminal, keys);
      await write('permission_keys.json', keys);
      await probe.rested(terminal);
      note('${agent.name}: Allow? answered');
      // One you deny, with your words, which its dialog takes in its own
      // box, typed past hc's block, as the server types them; its turn
      // goes on with them, and never runs it.
      if (program.dialogTakesWords) {
        phase = 'deny';
        await asks('denied.txt');
        final (keys: denying, :words) = await answer(
          allow: false,
          reason: deniedWith,
        );
        await write('screen-deny.json', await probe.read(terminal));
        await probe.keys(terminal, denying);
        if (words != null) await probe.send(terminal, words, force: true);
        await write('deny_keys.json', {'keys': denying, 'words': words});
        await probe.rested(terminal);
        if (File('${probe.work}/denied.txt').existsSync()) {
          throw StateError('${agent.name} wrote denied.txt, which you denied');
        }
        note('${agent.name}: Allow? denied, with your words');
      }
      // Allow?'s session, whole, once the server wrote its last rest.
      await _written(mirrors);
      if (await probe.transcriptOf(terminal) case final told?) {
        await _quiet(File(told));
        await File('$out/permission-transcript.txt').writeAsString(told);
        await keepHistory('permission', terminal);
      }
    } else {
      // Its escalations reviewed by you, rather than by itself.
      final recipe = recipeOf(agent.model, 'low');
      terminal = await probe.run(
        LaunchRecipe(
          argv: [...recipe.argv, '-c', 'approvals_reviewer="user"'],
          env: recipe.env,
          labels: recipe.labels,
        ),
      );
      await probe.settle(terminal);
      await probe.send(
        terminal,
        'Run `touch ${probe.root}/outside.txt` with ${agent.shell}, outside '
        'the sandbox: request escalated permissions for it, so that I '
        'approve it. Then reply done.',
      );
      await until(
        () async => await probe.stateOf(terminal) == 'blocked' ? true : null,
        'its ask',
      );
      await write('screen-permission.json', await probe.read(terminal));
      await probe.keys(terminal, ['enter']);
      await write('permission_keys.json', ['enter']);
      await probe.rested(terminal);
      note('${agent.name}: Allow? answered');
    }
    // A switch of model in a session that has turns to lose its cache
    // of, which its own asks about, where it asks: its screen then.
    if (kit.unsupported['switch'] == null) {
      phase = 'switch';
      final command = '/model ${agent.picked}';
      settings?.typing(command);
      await probe.send(terminal, command);
      await _answerSwitch(
        probe,
        terminal,
        agent.kind,
        saveAs: '$out/screen-switch-model.json',
      );
    }
    phase = 'end';
    await probe.kill(terminal);
    settings?.restore().forEach(note);
    phase = 'done';
    await Future<void>.delayed(const Duration(seconds: 1));
  } finally {
    await File('$out/events.jsonl').writeAsString(jsonLines(events));
    await statusLines?.close();
    await mirrors?.close();
    await gateway?.stop();
    if (mirrors != null) {
      await File('$out/rests.jsonl').writeAsString(jsonLines(rests));
    }
    await probe.stop();
  }
}

/// Whether a live run of [kit]'s agent reads its status line itself, as
/// the server labels a terminal from it (S566): a kit that runs on labels
/// (`runsOn: labels`) sees a pick's model and effort there.
bool readsStatusLines(Kit kit) => kit.way('runsOn') == 'labels';

/// The run's hooks for [kit]'s agent, written from [repoHooks] into
/// [into], each call kept in [out]'s `hooks` (recordingHooks); and, for a
/// kit whose run reads its agent's status line ([readsStatusLines]), the
/// reader of each line they keep in [out]'s `statuslines`, which labels
/// its terminal through [gateway], one of the run's core, as the server
/// does (RunStatusLines): close it before the core stops.
Future<({String hooks, RunStatusLines? lines})> runHooks(
  Kit kit,
  String repoHooks,
  String into,
  String out,
  HcGateway? gateway,
) async {
  final lines = readsStatusLines(kit) ? '$out/statuslines' : null;
  final hooks = await recordingHooks(
    repoHooks,
    into,
    '$out/hooks',
    lines: lines,
  );
  return (
    hooks: hooks,
    lines: lines == null ? null : await RunStatusLines.start(lines, gateway!),
  );
}

/// Until [terminal]'s session names [command], a pick's: [picked], or the
/// effort `medium` for `/effort`, as Picks reads it once typed. A kit that
/// runs on labels (`runsOn: labels`) reads them in [terminal]'s labels, as
/// the server labels them from its status line (RunStatusLines); else in
/// [transcript], past [before], read again by [mirrors] for an agent whose
/// transcript the server writes. Throws [StateError] once it waited 3 min.
Future<void> untilPicked(
  ProbeCore probe,
  String terminal,
  Kit kit,
  String command, {
  required String picked,
  TranscriptMirrors? mirrors,
  String? transcript,
  int before = 0,
}) async {
  final effort = command.startsWith('/effort');
  await until<bool>(() async {
    // Read again, as Picks reads it once typed: hc tells no rest of a pick
    // (S317's probe).
    mirrors?.readNow(terminal);
    if (kit.way('runsOn') == 'labels') {
      final labels = await probe.labels(terminal);
      return effort
          ? labels[LaunchRecipe.effortLabel] == 'medium'
          : labels[LaunchRecipe.modelLabel] == picked
          ? true
          : null;
    }
    return File(
          transcript!,
        ).readAsStringSync().substring(before).contains('"medium"')
        ? true
        : null;
  }, 'its session naming $command');
}

/// Until what [mirrors] read of the rests hc reported by now is written:
/// a moment for the rest to reach it, then its reads' end. Nothing for an
/// agent that writes its own transcript.
Future<void> _written(TranscriptMirrors? mirrors) async {
  if (mirrors == null) return;
  await Future<void>.delayed(const Duration(seconds: 2));
  await mirrors.settled;
}

/// The store in [folder], its `session.sqlite` and its `meta.json`, copied
/// into [into] whole, its write-ahead log written into the copy, so the
/// copy is one file as it stood: for into_kit.dart, which makes it a
/// kit's (`grok/kit_store.mjs`).
Future<void> _keptStore(String folder, String into) async {
  await Directory(into).create(recursive: true);
  for (final name in const [
    'session.sqlite',
    'session.sqlite-wal',
    'meta.json',
  ]) {
    final file = File('$folder/$name');
    if (file.existsSync()) await file.copy('$into/$name');
  }
  final store = sqlite3.open('$into/session.sqlite');
  try {
    store.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    store.execute('PRAGMA journal_mode = DELETE');
  } finally {
    store.close();
  }
  for (final name in const ['session.sqlite-wal', 'session.sqlite-shm']) {
    final file = File('$into/$name');
    if (file.existsSync()) await file.delete();
  }
}

/// Until [file] has been the same length for 4 s, or 30 s went by.
Future<void> _quiet(File file) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  var length = file.lengthSync();
  var since = DateTime.now();
  while (DateTime.now().isBefore(deadline) &&
      DateTime.now().difference(since) < const Duration(seconds: 4)) {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final now = file.lengthSync();
    if (now != length) (length, since) = (now, DateTime.now());
  }
}

/// Whether [text], a transcript of [kind]'s agent, says a compaction past
/// [from]: as Claude's and Codex's lines name it, or as its adapter reads
/// a compaction's line.
bool _compacted(AgentKind kind, String text, int from) {
  final since = text.substring(from);
  if (since.contains('"compact_boundary"') ||
      since.contains('"type":"compacted"')) {
    return true;
  }
  final adapter = adapterFor(kind);
  return since
      .split('\n')
      .any(
        (line) => switch (adapter.parse(line)) {
          ItemEntry(:final item) => item.kind == ChatItemKind.compaction,
          _ => false,
        },
      );
}

/// [key] in the JSON object [file] holds, encoded, to compare.
String _keyIn(File file, String key) =>
    jsonEncode((jsonDecode(file.readAsStringSync()) as Map)[key]);

/// Writes [agent]'s folder of rules at [folder] as the server writes a
/// chat's (S337; AgentProgram.rulesFiles): the probe's [role], then the
/// skills of a chat you talk to, read from [repoHooks]; the folder, or
/// null for an agent that reads none.
Future<String?> sessionRules(
  LiveAgent agent,
  String repoHooks,
  String folder,
) async {
  final program = programOf(agent.kind)!;
  if (program.rulesFiles('') == null) return null;
  final skills = (await TaughtSkills.read(
    repoHooks,
  )).textFor(quiet: true, way: program.textWay);
  await writeWhole(
    folder,
    program.rulesFiles(rulesOf(body: role, skills: skills))!,
  );
  return folder;
}

/// The launch a session's run makes of [agent], as the server would: a
/// chat's, in [work], on [model] and [effort], its hooks in [hooks], quiet,
/// with the probe's [role], and its folder of [rules] where it reads them
/// there; resuming [session] when given.
/// [program]'s answer to its own dialog as the server reads it off its
/// screen, which [screen] reads, once the screen draws what it asks: hc
/// tells it blocked as it starts drawing it, as the server's card waits
/// for its ask (dialogAwaitsItsAsk). The keys that [allow] what it asks,
/// or deny it, with [reason]'s words where it takes them.
///
/// Throws [StateError] when its screen shows no option for that answer
/// within [within].
Future<({List<String> keys, String? words})> dialogAnswerOn(
  AgentProgram program,
  Future<String> Function() screen, {
  required bool allow,
  String? reason,
  Duration within = const Duration(minutes: 3),
}) => until(
  () async => program.dialogAnswer(
    allow: allow,
    screen: await screen(),
    reason: reason,
  ),
  'its dialog\'s ask on its screen',
  within: within,
);

LaunchRecipe sessionRecipe(
  LiveAgent agent,
  String hooks,
  String work, {
  required String model,
  required String effort,
  String? session,
  String? mode,
  String? rules,
}) => LaunchRecipe.forAgent(
  kind: agent.kind,
  chatId: chat,
  hooksDirectory: hooks,
  model: model,
  effort: effort,
  permissionMode: mode,
  instructions: role,
  quiet: true,
  session: session,
  cwd: work,
  rulesFolder: rules,
);

/// What a kit records of [terminal]'s launch in [probe] (`launch.json`,
/// `resume.json`): what it was launched on, its folder of [rules] where it
/// has one (S337), and the argv hc ran, its CLI
/// named as the server's recipe names it (ProbeCore.launchedArgv), as the
/// kit's is.
Future<Map<String, Object?>> launchRecord(
  ProbeCore probe,
  String terminal, {
  required String model,
  required String effort,
  required String hooks,
  String? session,
  String? rules,
}) async => {
  'model': model,
  'effort': effort,
  'role': role,
  'hooks': hooks,
  'cwd': probe.work,
  'session': ?session,
  'rules': ?rules,
  'argv': await probe.launchedArgv(terminal),
};

/// Answers the agent asking to switch its model or effort with Enter, its
/// first choice, as Picks does, when it asks within 10 s: as the server
/// reads that [kind]'s asks (`AgentProgram.asksToSwitch`), its screen kept in [saveAs] when
/// given.
Future<void> _answerSwitch(
  ProbeCore probe,
  String terminal,
  AgentKind kind, {
  String? saveAs,
}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (DateTime.now().isBefore(deadline)) {
    final read = await probe.read(terminal);
    if (programOf(kind)!.asksToSwitch(HcScreen.fromJson(read).text)) {
      if (saveAs != null) await File(saveAs).writeAsString(jsonEncode(read));
      await probe.keys(terminal, ['enter']);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}
