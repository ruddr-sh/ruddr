import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/agents/limit_questions.dart';
import 'package:ruddr_server/src/agents/message_chips.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_part.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/agents/shortcut_lists.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/picks.dart' show asksToSwitch;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';
import 'package:test/test.dart';

import '../../../tool/live/into_kit.dart' show sessionPhases;
import '../../../tool/recordings_hold.dart';
import '../../agents/support/fleet_shows.dart';
import '../../approvals/support/approval_world.dart';
import '../../chats/support/chat_world.dart';
import '../../chats/support/fake_clock.dart';
import '../../chats/support/pause_world.dart';
import '../../chats/support/resume_world.dart';
import '../../decisions/support/decision_world.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../machine/support/subscriptions.dart';
import '../../support/kernel_programs.dart';
import '../../team/support/team_support.dart' show Teammate;
import '../../transcripts/support/fixtures.dart' show scratchFolder;
import '../../transcripts/support/mirror_lists.dart';
import 'kit.dart';
import 'player.dart';

/// The first bytes of a PNG: what the server knows one by.
final _png = ByteData.sublistView(
  Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1]),
);

/// The contract every agent keeps (S179; other-agents.md, Contract tests):
/// one suite, run blind on [kit], the agent's recorded kit, with no branch
/// on the agent's name. Each check plays its recordings through the
/// [Player] into the server, through the path the agent's own run takes
/// there, its real readers the agent's by its kind, and holds what the
/// server makes of them to what the recording holds, read by none of the
/// server's code (tool/recordings_hold.dart); where agents do a thing in
/// more than one way, the kit names the agent's. A check the agent doesn't
/// support, or that its kit holds no recording for, is skipped with its
/// kit's reason, and never fails. Each agent's file runs it:
/// `test/contract/<agent>_test.dart`.
void contract(Kit kit) {
  final adapter = adapterFor(kit.kind);

  /// What plays the agent's programs, compiled here once, as the suite's first
  /// setup: the server waits for a program's answer against a clock of its
  /// own, which its compiling would take from (L716).
  final playing = Directory.systemTemp.createTempSync('contract-plays.');
  final player = Player(kit, process: '${playing.path}/play_process.dill');
  setUpAll(
    () => kernelProgram(
      Player.processScript,
      packages: '.dart_tool/package_config.json',
      folder: playing.path,
    ),
  );
  tearDownAll(() => playing.delete(recursive: true));

  /// What the agent's adapter makes of each line of [recording].
  List<TranscriptEntry> read(String recording) => [
    for (final line in kit.lines(recording)) adapter.parse(line),
  ];

  /// Whether [line] ends the agent's turn short, as its adapter reads it.
  bool stops(String line) => switch (adapter.parse(line)) {
    ItemEntry(failure: _?) || TurnFinished(failure: _?) => true,
    _ => false,
  };

  /// The items of [kind] among [entries], in order.
  List<ChatItem> itemsOf(List<TranscriptEntry> entries, ChatItemKind kind) => [
    for (final entry in entries)
      if (entry case ItemEntry(:final item) when item.kind == kind) item,
  ];

  /// What its models read read in its home besides its answer, as its kit
  /// holds it (ModelPart.readsInHome), by its path there: Grok's model
  /// cache.
  final keptByModels = {
    for (final recording in kit.recordings.keys)
      if (recording.startsWith('models/'))
        recording.substring('models/'.length): recording,
  };

  /// A home holding what [keptByModels] names, at its paths, as its models
  /// read finds it; gone once the suite ends.
  final modelsHome = Directory.systemTemp.createTempSync('contract-models.');
  for (final MapEntry(key: path, value: recording) in keptByModels.entries) {
    File('${modelsHome.path}/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(kit.bytes(recording));
  }
  tearDownAll(() => modelsHome.delete(recursive: true));

  /// The agent's models as the server reads them from its recorded list
  /// (L274), with what its read read in its home, once the suite's first
  /// setup has read it; none for a kit that holds no list.
  final reads = kit.skipOf('models') == null
      ? ModelReads(
          programs: {kit.kind: player.programTaking('models.jsonl')},
          homes: {kit.kind: modelsHome.path},
        )
      : null;
  setUpAll(() async {
    await reads?.read(kit.kind);
  });
  tearDownAll(() async {
    await reads?.close();
  });

  /// The model lists the server reads: its own config's, and the agent's
  /// own list, as recorded.
  ModelLists models() => ModelLists(path: 'config/models.yaml', reads: reads);

  /// Whether the agent blocks while it asks your permission, as Claude does,
  /// rather than working on while its hook waits, as Codex does
  /// (AgentProgram.askingState).
  final blocksToAsk = programOf(kit.kind)?.askingState != 'working';

  /// Where a play of hc's events stops, a test new for each play: at the
  /// agent's wait on its hook's ask, in the state it asks in
  /// (AgentProgram.askingState). For an agent that blocks while it asks, as
  /// Claude does, past both the ask and hc's block, whichever came last, as
  /// an ask whose agent works on is one it moved past, two seconds on
  /// (L234): the two race, the block first in Claude's Allow? recording and
  /// the ask first in its denial's (S246). The ask itself for an agent
  /// that works on while its hook waits, as Codex's does (S189).
  bool Function(Map<String, Object?> event) asking() {
    if (!blocksToAsk) return _asks;
    var asked = false;
    var blocked = false;
    return (event) {
      asked = asked || _asks(event);
      blocked = blocked || _blocks(event);
      return asked && blocked;
    };
  }

  /// The model and effort [recording] names, the model by the lists' name.
  (String, String) named(String recording) {
    final recorded = kit.json(recording);
    return (
      models().nameOf(kit.kind, recorded['model']! as String),
      recorded['effort']! as String,
    );
  }

  test(
    'Given the agent\'s kit, '
    'when the installed CLI says its version, '
    'then the kit is as new as it, or its live run is due.',
    () {},
    skip: kit.liveRunDue(),
  );

  final transcripts = [
    for (final recording in kit.recordings.keys)
      if (recording.startsWith('transcripts/') && recording.endsWith('.jsonl'))
        recording,
  ];

  test(
    'Given each transcript its kit holds, '
    'when its lines are read, '
    'then every name in them is one its reader reads or leaves out on purpose.',
    () {
      final unread = <String>{};
      final reader = adapterFor(
        kit.kind,
        unread: (reader, name) => unread.add('$reader $name'),
      );
      for (final recording in transcripts) {
        kit
            .lines(recording)
            .where((line) => !kit.emptied(line))
            .forEach(reader.parse);
      }

      expect(unread, isEmpty);
    },
    skip: transcripts.isEmpty ? unrecordedYet : null,
  );

  group(
    'Given the agent\'s recorded first turn, which ran a command with its shell tool,',
    () {
      late List<TranscriptEntry> entries;
      late TranscriptHolds holds;

      setUpAll(() {
        entries = read('transcripts/turn.jsonl');
        holds = transcriptHolds(
          kit.way('transcript'),
          kit.lines('transcripts/turn.jsonl'),
        );
      });

      test(
        'when its transcript is read, '
        'then its words read as its own, each as it wrote them, in order, its progress notes among them.',
        () {
          // Each by its id, as the chat draws a line given again as it grew
          // once, as it is now: Grok's reply, then the note it became once
          // a call followed it.
          final words = <String, String?>{
            for (final entry in entries)
              if (entry case ItemEntry(:final item)
                  when item.kind == ChatItemKind.assistantText ||
                      item.kind == ChatItemKind.progressNote)
                item.id: item.text,
          };

          expect(
            words.values.toList(),
            allOf(equals(holds.words), isNotEmpty),
          );
        },
      );

      test(
        'when its transcript is read, '
        'then each line it gave again under its id reads as it gave it last, a reply it then gave as a note a progress note (S505).',
        () {
          final last = <String, ChatItem>{
            for (final entry in entries)
              if (entry case ItemEntry(
                :final item,
              ) when holds.again.containsKey(item.id))
                item.id: item,
          };

          expect(
            {
              for (final MapEntry(key: id, value: item) in last.entries)
                id: (
                  text: item.text,
                  note: item.kind == ChatItemKind.progressNote,
                ),
            },
            equals(holds.again),
          );
        },
        // Read only where the group runs: a kit whose launch it skips
        // holds no first turn to read, and this check takes the group's
        // skip and its reason (kit_test).
        skip:
            kit.skipOf('words', needs: const ['launch']) == null &&
                transcriptHolds(
                  kit.way('transcript'),
                  kit.lines('transcripts/turn.jsonl'),
                ).again.isEmpty
            ? 'its recorded first turn gives no line again'
            : null,
      );

      test('when its transcript is read, '
          'then each tool it called reads as a call.', () {
        expect(
          {
            for (final item in itemsOf(entries, ChatItemKind.toolCall))
              ?item.toolCallId,
          },
          allOf(containsAll(holds.calls), isNotEmpty),
        );
      });

      test('when its transcript is read, '
          'then each turn\'s end reads.', () {
        expect(
          entries.where((entry) => turnEndIn(entry) != null).length,
          allOf(equals(holds.turnEnds), greaterThan(0)),
        );
      });
    },
    // Its launch's first turn.
    skip: kit.skipOf('words', needs: const ['launch']),
  );

  group(
    'Given the agent\'s recorded rests, what it kept of each session beside '
    'its conversation at each rest hc reported,',
    () {
      late List<String> written;
      late List<String> kept;

      setUpAll(() {
        final mirror = programOf(kit.kind)!.mirror!;
        final sessions = <String, List<String>>{};
        for (final line in kit.lines('rests.jsonl')) {
          final json = jsonDecode(line) as Map<String, Object?>;
          final session = json['session']! as String;
          final lines = sessions[session] ??= [];
          lines.addAll(
            mirror.linesFor(
              session,
              written: lines,
              rest: MirrorRest.fromJson(json)!,
            ),
          );
        }
        written = [for (final lines in sessions.values) ...lines];
        kept = [
          for (final phase in [...sessionPhases, 'permission'])
            if (kit.holds('transcripts/$phase.jsonl'))
              for (final line in kit.lines('transcripts/$phase.jsonl'))
                if (jsonDecode(line) case {'grok': _}) line,
        ];
      });

      test(
        'when the server\'s mirror reads each in turn, '
        'then it writes the lines of its own its kit\'s transcripts hold, '
        'line for line, in order.',
        () {
          expect(written, allOf(equals(kept), isNotEmpty));
        },
      );
    },
    // What it keeps beside its conversation, read at each rest, with its
    // words' transcripts: an agent whose transcript the server writes
    // (AgentProgram.mirror).
    skip:
        kit.skipOf('words', needs: const ['launch']) ??
        (programOf(kit.kind)?.mirror == null
            ? 'the agent writes its own transcript'
            : null),
  );

  test(
    'Given the agent\'s recorded session, compacted as a pick compacts it, '
    'when its transcript is read, '
    'then the compaction reads as its line.',
    () {
      expect(
        itemsOf(read('transcripts/pick-1.jsonl'), ChatItemKind.compaction),
        hasLength(1),
      );
    },
    // Its pick's compaction.
    skip: kit.skipOf('compaction', needs: const ['pick']),
  );

  test(
    'Given the agent\'s recorded screen as you pick another model, '
    'when the server reads it, '
    'then it asks whether to switch, as a pick answers.',
    () {
      expect(
        asksToSwitch(
          kit.json('screens/switch_model.json')['text']! as String,
        ),
        isTrue,
      );
    },
    skip: kit.skipOf('switch'),
  );

  test(
    'Given the agent\'s recorded models list, '
    'when the server reads it, '
    'then each model it lists reads, by its id, with its own efforts, in order.',
    () async {
      final reads = ModelReads(
        programs: {kit.kind: player.programTaking('models.jsonl')},
        homes: {kit.kind: modelsHome.path},
      );
      addTearDown(reads.close);

      final listed = await reads.read(kit.kind);

      expect(
        [
          for (final model in listed ?? const <ReadModel>[])
            [model.id, ...model.efforts],
        ],
        allOf(
          equals([
            for (final (id, efforts) in modelsAnswered(
              kit.lines('models.jsonl'),
              kept: {
                for (final MapEntry(key: path, value: recording)
                    in keptByModels.entries)
                  path: utf8.decode(kit.bytes(recording)),
              },
            ))
              [id, ...efforts],
          ]),
          isNotEmpty,
        ),
      );
    },
    skip: kit.skipOf('models'),
  );

  test(
    'Given the agent\'s recorded screen as its usage limit asks what to do, '
    'when the server reads it, '
    'then it answers with the keys that answered it, its option that waits and goes on.',
    () {
      final answer = limitQuestionOf(kit.kind)?.waitOn(
        kit.json('screens/limit_question.json')['text']! as String,
      );

      expect(
        [?answer?.key],
        jsonDecode(utf8.decode(kit.bytes('keys/limit_question.json'))),
      );
    },
    skip: kit.skipOf('limit_question'),
  );

  group(
    'Given its account\'s recorded windows, '
    'when the server reads its usage,',
    () {
      late UsageReading? reading;
      late ({
        List<Answered> windows,
        int? resetsLeft,
        DateTime? firstResetExpiresAt,
      })
      answered;

      setUpAll(() async {
        final program = player.program('usage/logged_in.jsonl');
        final accounts = ProviderAccounts(reads: {kit.kind: program});
        addTearDown(accounts.close);
        answered = usageAnswered(kit.lines('usage/logged_in.jsonl'));
        reading = await accounts.read(kit.kind);
      });

      test(
        'then each window the account answered reads, with its use, its reset, its length, its kind and its model, in order.',
        () {
          expect(
            [
              for (final window in reading?.windows ?? const <UsageWindow>[])
                (
                  window.usedPercent,
                  window.resetsAt,
                  window.minutes,
                  window.kind?.name,
                  window.name,
                ),
            ],
            allOf(
              equals([
                for (final window in answered.windows)
                  (
                    window.used,
                    window.resetsAt,
                    window.minutes,
                    window.kind,
                    window.name,
                  ),
              ]),
              isNotEmpty,
            ),
          );
        },
      );

      test('then the resets the account holds read as it answered.', () {
        expect(reading?.resetsLeft, answered.resetsLeft);
      });

      test(
        'then when the first of its resets expires reads as it answered (S363).',
        () {
          expect(reading?.firstResetExpiresAt, answered.firstResetExpiresAt);
        },
      );
    },
    skip: kit.skipOf('usage'),
  );

  /// What the probe's role, which turns probe-kiwi off, leaves out of the
  /// agent's launch, and so of its lists' talk (S230): nothing, for an
  /// agent whose launch can't leave a skill out.
  final probeLeftOut = LeftOut.of(
    AgentRole(
      name: 'probe',
      agent: kit.kind,
      skillsOff: const ['probe-kiwi'],
    ),
    kit.kind,
  );

  group(
    'Given the agent\'s recorded lists, asked in a folder holding the probe\'s skills, in a role that leaves out probe-kiwi (S230), '
    'when the server asks for them as a box does,',
    () {
      late ChatShortcuts listed;
      late String answers;

      setUpAll(() async {
        final lists = ShortcutLists(
          programs: {kit.kind: player.programTaking('shortcuts.jsonl')},
        );
        addTearDown(lists.close);
        answers = kit.lines('shortcuts.jsonl').join('\n');
        listed = await lists
            .watch(kit.kind, (await scratchFolder()).path, probeLeftOut)
            .last;
      });

      test('then the probe\'s skill is among its skills.', () {
        expect([
          for (final skill in listed.skills) skill.name,
        ], contains('probe-pineapple'));
      });

      test(
        'then the skill its role leaves out is in neither list.',
        () {
          expect([
            for (final shortcut in [...listed.skills, ...listed.commands])
              shortcut.name,
          ], isNot(contains('probe-kiwi')));
        },
        skip: kit.skipOf('skills_off'),
      );

      test('then each skill listed is one the agent\'s answer names.', () {
        expect(
          [
            for (final skill in listed.skills)
              if (!answers.contains('\\"${skill.name}\\"')) skill.name,
          ],
          isEmpty,
        );
      });

      test(
        'then no command its terminal keeps is in either list, and each it keeps is named apart.',
        () {
          expect([
            for (final shortcut in [...listed.skills, ...listed.commands])
              if (listed.kept.contains(shortcut.name)) shortcut.name,
          ], isEmpty);
          expect(listed.kept, isNotEmpty);
        },
      );
    },
    skip: kit.skipOf('shortcuts'),
  );

  test(
    'Given the agent\'s marks, as its kit names them, '
    'when your message names a command, a skill and a file, '
    'then each reaches it in those marks, the file as its path.',
    () {
      final program = programOf(kit.kind)!;
      const text = 'compact then use probe-pineapple on docs/notes.md';

      final written = MessageChips.write(text, [
        MessageChip(
          kind: MessageChipKind.command,
          start: 0,
          end: 7,
          value: 'compact',
        ),
        MessageChip(
          kind: MessageChipKind.skill,
          start: 17,
          end: 32,
          value: 'probe-pineapple',
        ),
        MessageChip(
          kind: MessageChipKind.file,
          start: 36,
          end: text.length,
          value: 'docs/notes.md',
        ),
      ], program);

      expect(
        written,
        '${kit.way('commandMark')}compact then use '
        '${kit.way('skillMark')}probe-pineapple '
        'on ${kit.way('fileMark')}docs/notes.md',
      );
    },
    skip: kit.skipOf('shortcuts'),
  );

  withServerpod(
    'The contract, through the server',
    (builder, _) {
      /// What [world]'s chat of [agent] runs on now: its model and effort.
      (String, String)? runsOn(PauseWorld world, int chatId) =>
          switch (world.agents.runsOnOf(chatId)) {
            final runs? => (runs.model, runs.effort),
            null => null,
          };

      /// The session a launched chat's replay runs, as its labels and its
      /// command lines name it, in place of the recorded run's.
      const replaySession = 'contract-session';

      /// Plays [phase]'s recordings on [agentId], as the agent's run had
      /// them then: hc's events, then what its transcript gained, at
      /// [transcript], each that its kit holds, as the replay's session.
      Future<void> play(
        PauseWorld world,
        String agentId,
        String phase,
        String transcript, {
        Duration? later,
      }) async {
        if (kit.holds('events/$phase.jsonl')) {
          player.events(
            world.terminals,
            agentId,
            'events/$phase.jsonl',
            transcript: transcript,
            session: replaySession,
          );
        }
        if (kit.holds('transcripts/$phase.jsonl')) {
          await player.transcript(
            'transcripts/$phase.jsonl',
            transcript,
            later: later,
          );
        }
      }

      /// A chat of the agent the server launches on its recorded launch's
      /// model, effort and role, in a folder of its own, its hooks the
      /// recorded run's; its launch, its role's turn where its kit holds
      /// one, played as the server types its role (AgentProgram
      /// .takesRoleAsText), none for an agent whose rules are in its folder
      /// (S337), and its first turn played, as the replay's session, once
      /// it runs on them.
      Future<
        ({PauseWorld world, AgentView agent, String folder, String transcript})
      >
      launched() async {
        final launch = kit.json('launch.json');
        final roles = await scratchFolder();
        await File('${roles.path}/contract.md').writeAsString(
          '---\nagent: ${kit.kind.name}\n---\n${launch['role']}\n',
        );
        final world = await PauseWorld.start(
          builder,
          models: models(),
          roles: Roles(directory: roles.path),
          hooksDirectory: launch['hooks']! as String,
          picking: (
            compactionLimit: const Duration(seconds: 10),
            takeWithin: const Duration(seconds: 10),
          ),
        );
        final folder = (await scratchFolder()).path;
        final agent = await world.agents.launch(
          LaunchRequest(
            kind: kit.kind,
            cwd: folder,
            model: launch['model'] as String?,
            effort: launch['effort'] as String?,
            role: 'contract',
          ),
        );
        await until(() => world.agents.agents.containsKey(agent.id));
        final transcript = '${(await scratchFolder()).path}/session.jsonl';
        await File(transcript).writeAsString('');
        // Its role's turn, as the agent wrote it once the server typed its
        // role, its times from then on, and the turns after it too, so its
        // transcript keeps their order.
        Duration? later;
        world.terminals.answeringSend = (terminal, text) async {
          if (isRoleNote(text)) {
            final typed = DateTime.now().toUtc();
            final recorded = player.firstAt('transcripts/role.jsonl') ?? typed;
            await play(
              world,
              terminal,
              'role',
              transcript,
              later: typed.difference(recorded),
            );
            later = typed.difference(recorded);
          }
        };
        await play(world, agent.id, 'launch', transcript);
        await world.labelSession(
          agent.id,
          sessionId: replaySession,
          path: transcript,
        );
        // Only an agent the server types its role into has a turn of it;
        // one whose rules are in its folder has none (S337).
        if (programOf(kit.kind)!.takesRoleAsText &&
            kit.holds('events/role.jsonl')) {
          await until(() => later != null, what: 'its role\'s turn');
        }
        await play(world, agent.id, 'turn', transcript, later: later);
        await until(
          () => runsOn(world, agent.chatId) == named('launch.json'),
          what: 'its chat to run on its launch',
        );
        return (
          world: world,
          agent: agent,
          folder: folder,
          transcript: transcript,
        );
      }

      /// Has [session]'s agent answer each command its recorded pick typed
      /// with what that command's phase recorded, and picks what it
      /// picked, as you pick it; for an agent whose pick relaunches it
      /// (AgentProgram.picksByRelaunch), its relaunch plays as its recorded
      /// resume, which relaunched it on the pick. Returns once the chat's
      /// line says how the pick went, with what the server typed into its
      /// agent from the pick on.
      Future<List<String>> pickAsRecorded(
        ({PauseWorld world, AgentView agent, String folder, String transcript})
        session,
      ) async {
        final (:world, :agent, folder: _, :transcript) = session;
        final pick = kit.json('pick.json');
        final typed = (pick['typed']! as List).cast<String>();
        world.terminals.answeringSend = (terminal, text) async {
          final at = typed.indexOf(text);
          if (at >= 0) {
            await play(world, terminal, 'pick-${at + 1}', transcript);
          }
        };
        final before = world.typedInto(agent.id).length;
        final runs = world.runsOf(agent.chatId).length;
        final (model, effort) = named('pick.json');
        await world.picks!.pick(agent.chatId, model: model, effort: effort);
        if (programOf(kit.kind)!.picksByRelaunch) {
          await until(
            () => world.runsOf(agent.chatId).length > runs,
            what: 'its relaunch',
          );
          await until(
            () => (world.agentOf(agent.chatId)?.id ?? agent.id) != agent.id,
            what: 'its relaunched agent',
          );
          await play(
            world,
            world.agentOf(agent.chatId)!.id,
            'resume',
            transcript,
          );
        }
        await until(
          () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
          what: 'its pick\'s line',
        );
        return world.typedInto(agent.id).sublist(before);
      }

      /// [argv], a command line the server had hc run in [folder] for
      /// [session]'s chat, with the recorded run's folder, session and
      /// folder of rules (S337), [recorded]'s, in place of the replay's:
      /// for an agent whose launch names its new session, the one the
      /// server picked for it (AgentProgram.picksSession) as the recorded
      /// one.
      List<String> normalized(
        List<String> argv,
        String folder,
        Map<String, Object?> recorded, {
        required ({
          PauseWorld world,
          AgentView agent,
          String folder,
          String transcript,
        })
        session,
      }) {
        final program = programOf(kit.kind)!;
        final picked = program.sessionIn(argv);
        final ran = program.sessionIn([
          for (final word in recorded['argv']! as List) '$word',
        ]);
        final rules =
            '${session.world.agents.rulesFolders}/${session.agent.chatId}';
        return [
          for (final word in argv)
            if (picked != null &&
                ran != null &&
                !picked.resumed &&
                word == picked.id)
              ran.id
            else
              word
                  .replaceAll(rules, '${recorded['rules']}')
                  .replaceAll(folder, '${recorded['cwd']}')
                  .replaceAll(replaySession, '${recorded['session']}'),
        ];
      }

      group(
        'Given the agent\'s recorded launch, its model, effort and role, '
        'when the server launches a chat of it on them, and its launch plays,',
        () {
          late ({
            PauseWorld world,
            AgentView agent,
            String folder,
            String transcript,
          })
          session;

          setUpAll(() async {
            session = await launched();
          });

          test(
            'then hc ran the command line the agent was launched with.',
            () {
              final launch = kit.json('launch.json');

              expect(
                normalized(
                  session.world.runsOf(session.agent.chatId).single,
                  session.folder,
                  launch,
                  session: session,
                ),
                launch['argv'],
              );
            },
          );

          test('then the chat runs on its launch\'s model and effort.', () {
            expect(
              runsOn(session.world, session.agent.chatId),
              named('launch.json'),
            );
          });

          // SPEC §8.3: a launch in its folder starts trusted, as
          // Antigravity's `trustedWorkspaces` trusts it (L314).
          test(
            'then its agent came to its prompt blocked on nothing, no trust question on the way.',
            () {
              expect(
                [
                  for (final line in kit.lines('events/launch.jsonl'))
                    if (jsonDecode(line) case {
                      'type': 'status',
                      'data': {
                        'status': {'state': 'blocked'} && final status,
                      },
                    })
                      status,
                ],
                isEmpty,
              );
            },
          );
        },
        skip: kit.skipOf('launch'),
      );

      // Part 11 (S203; other-agents.md, The contract): an agent whose
      // program takes a credential by process offers its subscriptions,
      // and one that doesn't says so once, in its kit.
      group(
        'Given a subscription of the agent\'s besides Main, its token made up, and new chats starting on it, '
        'when the server launches a chat of it,',
        () {
          const token = 'sk-ant-oat01-contract-made-up';
          late Map<String, Object?> run;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final other = (await subscriptions.add('Other', token)).id!;
            final world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => other,
            );
            final agent = await world.agents.launch(
              LaunchRequest(kind: kit.kind, cwd: (await scratchFolder()).path),
            );
            run = world.core.calls
                .lastWhere(
                  (call) =>
                      call.$1 == 'terminal.run' &&
                      (call.$2['labels'] as Map?)?['ruddr.chat'] ==
                          '${agent.chatId}',
                )
                .$2;
          });

          test(
            'then hc is given no token, in its command line, its environment or its labels.',
            () {
              expect('$run', isNot(contains(token)));
            },
          );

          test(
            'then its launch\'s shell reads the token from a file that holds it alone.',
            () {
              final argv = (run['argv']! as List).cast<String>();
              final shell = LoginShell.bash.credential(
                LaunchRecipe.credentialVariable,
              );

              expect(
                [
                  argv.take(shell.length),
                  File(argv[shell.length]).readAsStringSync(),
                ],
                [shell, token],
              );
            },
          );
        },
        skip: kit.skipOf('subscriptions', needs: const ['launch']),
      );

      test(
        'Given the agent\'s recorded check of a token its login refused, played only in a process given that token, '
        'when Ruddr adds a subscription with that token, '
        'then it\'s refused with the status the agent answered, and none is kept.',
        () async {
          const token = 'a-token-its-login-refused';
          final accounts = ProviderAccounts(
            claudeCheck: player.programUnder(
              'usage/token_refused.jsonl',
              variable: LaunchRecipe.credentialVariable,
              value: token,
            ),
          );
          addTearDown(accounts.close);
          final subscriptions = await keptSubscriptions(
            builder,
            check: accounts.checkClaudeToken,
          );
          final status = refusedStatus(kit.lines('usage/token_refused.jsonl'));
          Object? refused;
          try {
            await subscriptions.add('Other', token);
          } on AgentException catch (error) {
            refused = error.message;
          }

          expect(
            [refused, subscriptions.all],
            ["Claude didn't accept the token ($status)", isEmpty],
          );
        },
        skip: kit.skipOf('subscriptions'),
      );

      test(
        'Given the agent\'s recorded check of a token its login takes, played only in a process given that token, '
        'when Ruddr adds a subscription with that token, '
        'then it\'s kept, with its name and that token, confirmed (S779).',
        () async {
          const token = 'a-token-its-login-takes';
          final accounts = ProviderAccounts(
            claudeCheck: player.programUnder(
              'usage/token_taken.jsonl',
              variable: LaunchRecipe.credentialVariable,
              value: token,
            ),
          );
          addTearDown(accounts.close);
          final subscriptions = await keptSubscriptions(
            builder,
            check: accounts.checkClaudeToken,
          );

          await subscriptions.add('Other', token);

          expect(
            [
              for (final row in subscriptions.all)
                (row.name, row.token, row.unconfirmedSince),
            ],
            [('Other', token, null)],
          );
        },
        skip: kit.skipOf('subscriptions'),
      );

      group(
        'Given a chat of the agent launched and its first turn played, its compaction switch on, whose agent answers each command its recorded pick typed with what it recorded then,',
        () {
          late ({
            PauseWorld world,
            AgentView agent,
            String folder,
            String transcript,
          })
          session;

          setUpAll(() async {
            session = await launched();
            // As the recording ran: the switch off, as a Codex chat's is
            // unless set on, stops a pick's compaction (compaction-path/p3
            // A).
            final (:world, :agent, folder: _, transcript: _) = session;
            await world.agents.setAutoCompact(agent.chatId, true);
            await until(
              () => world.list.rowOf(agent.chatId)?.autoCompact == true,
              what: 'its compaction switch on',
            );
          });

          group('when you pick what it picked,', () {
            late List<String> typed;

            setUpAll(() async {
              typed = await pickAsRecorded(session);
            });

            test(
              'then the server typed each command it recorded, in order.',
              () {
                expect(typed, kit.json('pick.json')['typed']);
              },
            );

            test(
              'then hc ran the command line its recorded resume came back with on the pick.',
              () {
                final resume = kit.json('resume.json');

                expect(
                  normalized(
                    session.world.runsOf(session.agent.chatId).last,
                    session.folder,
                    resume,
                    session: session,
                  ),
                  resume['argv'],
                );
              },
              skip:
                  kit.skipOf('pick', needs: const ['launch']) ??
                  (programOf(kit.kind)!.picksByRelaunch
                      ? null
                      : 'its pick goes into its session, which goes on'),
            );

            test('then the chat runs on the pick.', () {
              expect(
                runsOn(session.world, session.agent.chatId),
                named('pick.json'),
              );
            });
          });
        },
        skip: kit.skipOf('pick', needs: const ['launch']),
      );

      group(
        'Given a chat of the agent launched, picked as its session was when its kit records a pick, and paused,',
        () {
          late ({
            PauseWorld world,
            AgentView agent,
            String folder,
            String transcript,
          })
          session;

          setUpAll(() async {
            session = await launched();
            if (kit.skipOf('pick') == null) await pickAsRecorded(session);
            await session.world.pauses.pause(session.agent.chatId);
            await until(
              () =>
                  session.world.agents.rowOf(session.agent.chatId)?.pausedAt !=
                  null,
              what: 'its chat to be paused',
            );
          });

          group('when you resume it, and its resume plays,', () {
            late List<String> argv;
            late (String, String)? resumedOn;

            setUpAll(() async {
              final world = session.world;
              final chatId = session.agent.chatId;
              final resumed = await world.agents.resume(chatId);
              await play(world, resumed.id, 'resume', session.transcript);
              await until(
                () => runsOn(world, chatId) == named('resume.json'),
                what: 'its chat to run on its resume',
              );
              argv = world.runsOf(chatId).last;
              resumedOn = runsOn(world, chatId);
            });

            test(
              'then hc ran the command line the agent came back with.',
              () {
                final resume = kit.json('resume.json');

                expect(
                  normalized(
                    argv,
                    session.folder,
                    resume,
                    session: session,
                  ),
                  resume['argv'],
                );
              },
            );

            test('then it runs on the model and effort it ran with.', () {
              expect(resumedOn, named('resume.json'));
            });
          });
        },
        skip: kit.skipOf('resume', needs: const ['launch']),
      );

      group(
        'Given a watched chat of the agent, and its recorded session from its launch through a turn that asked your permission,',
        () {
          late List<AgentState> recorded;
          late List<AgentState> shown;

          setUpAll(() async {
            final world = await ChatWorld.start(builder);
            final agent = await world.launch(kind: kit.kind);
            final events = <ChatEvent>[];
            final watching = world.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            recorded = _states([
              for (final line in kit.lines('events/permission.jsonl'))
                if (jsonDecode(line) case {
                  'type': 'status',
                  'data': {'status': {'state': final String state}},
                })
                  AgentState.fromJson(state),
            ]);
            player.events(world.terminals, agent.id, 'events/permission.jsonl');
            List<AgentState> states() => _states([
              for (final event in events)
                if (event.kind == ChatEventKind.status) ?event.status?.state,
            ]);
            await until(
              () => _endsWith(states(), recorded),
              what: 'the chat to show the recorded states',
            );
            shown = states();
          });

          test(
            'when its states play, '
            'then the chat shows it at rest, then working, then blocked.',
            () {
              expect(
                shown,
                containsAllInOrder([
                  AgentState.idle,
                  AgentState.working,
                  AgentState.blocked,
                ]),
              );
            },
            skip:
                kit.skipOf('status') ??
                (blocksToAsk
                    ? null
                    : 'it works on while its hook asks (AgentProgram.askingState)'),
          );

          test(
            'when its states play, '
            'then the chat shows it at rest, then working, and never blocked while its hook asks.',
            () {
              expect(
                shown,
                allOf(
                  containsAllInOrder([AgentState.idle, AgentState.working]),
                  isNot(contains(AgentState.blocked)),
                ),
              );
            },
            skip:
                kit.skipOf('status') ??
                (blocksToAsk || kit.way('allow') != 'hook'
                    ? 'it blocks to ask, or asks on its screen'
                    : null),
          );

          test(
            'when its states play, '
            'then the chat shows each state it reported, in order, to its last.',
            () {
              expect(shown.skip(shown.length - recorded.length), recorded);
            },
          );
        },
        skip: kit.skipOf('status'),
      );

      group(
        'Given the agent, whose Allow? asks through its hook, and its recorded turn that asked to run a command,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late Map<String, Object?> asked;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            final folder = await scratchFolder();
            agent = await world.agents.launch(
              LaunchRequest(kind: kit.kind, cwd: folder.path),
            );
            await until(() => world.agents.agents.containsKey(agent.id));
            asked = kit.json('hooks/permission.json');
          });

          group('when its hook\'s ask plays, and you allow it,', () {
            late ApprovalRequest? card;
            late Map<String, String> labels;

            setUpAll(() async {
              player.events(
                world.terminals,
                agent.id,
                'events/permission.jsonl',
                through: asking(),
              );
              ApprovalRequest? pending() => world
                  .agents
                  .agents[agent.id]
                  ?.pendingApprovals
                  .where((approval) => approval.kind == ApprovalKind.hook)
                  .firstOrNull;
              await until(() => pending() != null);
              card = pending();
              await world.approvals.answer(card!.id, allow: true);
              labels = (world.terminals.records[agent.id]!['labels'] as Map)
                  .cast<String, String>();
            });

            test('then its card names the tool and the command it asked.', () {
              expect(
                (card?.tool, card?.summary),
                (
                  asked['tool_name'],
                  (asked['tool_input']! as Map)['command'],
                ),
              );
            });

            test('then its hook is told you allowed it.', () {
              expect(
                labels.entries
                    .where((label) => label.key.startsWith('ruddr.reply.'))
                    .map((label) => label.value),
                ['allow'],
              );
            });
          });
        },
        skip:
            kit.skipOf('allow') ??
            (kit.way('allow') == 'hook' ? null : 'its kit asks on its screen'),
      );

      group(
        'Given the agent, whose Allow? asks through its hook, and its recorded turn that asked to run a command you denied,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late Map<String, Object?> asked;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            final folder = await scratchFolder();
            agent = await world.agents.launch(
              LaunchRequest(kind: kit.kind, cwd: folder.path),
            );
            await until(() => world.agents.agents.containsKey(agent.id));
            asked = kit.json('hooks/deny.json');
          });

          group(
            'when its hook\'s ask plays, and you deny it with your words,',
            () {
              late ApprovalRequest? card;
              late Map<String, String> labels;

              setUpAll(() async {
                player.events(
                  world.terminals,
                  agent.id,
                  'events/deny.jsonl',
                  through: asking(),
                );
                ApprovalRequest? pending() => world
                    .agents
                    .agents[agent.id]
                    ?.pendingApprovals
                    .where((approval) => approval.kind == ApprovalKind.hook)
                    .firstOrNull;
                await until(() => pending() != null);
                card = pending();
                await world.approvals.answer(
                  card!.id,
                  allow: false,
                  reason: deniedWith,
                );
                labels = (world.terminals.records[agent.id]!['labels'] as Map)
                    .cast<String, String>();
              });

              test(
                'then its card names the tool and the command it asked.',
                () {
                  expect(
                    (card?.tool, card?.summary),
                    (
                      asked['tool_name'],
                      (asked['tool_input']! as Map)['command'],
                    ),
                  );
                },
              );

              test('then its hook is told you denied it, with your words.', () {
                expect(
                  [
                    for (final MapEntry(:key, :value) in labels.entries)
                      if (key.startsWith('ruddr.reply.') ||
                          key.startsWith('ruddr.why.'))
                        value,
                  ],
                  unorderedEquals(['deny', deniedWith]),
                );
              });
            },
          );
        },
        skip:
            kit.skipOf('deny', needs: const ['allow']) ??
            (kit.way('allow') == 'hook' ? null : 'its kit asks on its screen'),
      );

      group(
        'Given the agent\'s recorded Allow? session, through its hook: a command you allowed, then one you denied with your words,',
        () {
          late CommandsHeld held;
          late String allowed;
          late String denied;

          setUpAll(() {
            held = commandsHeld(
              kit.way('transcript'),
              kit.lines('transcripts/permission.jsonl'),
            );
            allowed =
                (kit.json('hooks/permission.json')['tool_input']!
                        as Map)['command']!
                    as String;
            denied =
                (kit.json('hooks/deny.json')['tool_input']! as Map)['command']!
                    as String;
          });

          test('when its transcript is read, '
              'then it ran the command you allowed.', () {
            expect(held.ran, contains(allowed));
          });

          test('when its transcript is read, '
              'then it never ran the command you denied.', () {
            expect(held.ran, allOf(isNotEmpty, isNot(contains(denied))));
          });

          test('when its transcript is read, '
              'then it was told your words for the command you denied.', () {
            expect(held.told, contains(contains(deniedWith)));
          });
        },
        skip:
            kit.skipOf('deny', needs: const ['allow']) ??
            (kit.way('allow') == 'hook' ? null : 'its kit asks on its screen'),
      );

      group(
        'Given a watched chat of the agent, whose Allow? asks on its screen, and its recorded turn that asked to run a command,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            final folder = await scratchFolder();
            agent = await world.agents.launch(
              LaunchRequest(kind: kit.kind, cwd: folder.path),
            );
            await until(() => world.agents.agents.containsKey(agent.id));
            events = [];
            final watching = world.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
          });

          group(
            'when its screen and its block play, and you press the keys that answered it,',
            () {
              late List<String?> attention;
              late List<String> pressed;

              setUpAll(() async {
                player.screen(
                  world.terminals,
                  agent.id,
                  'screens/permission.json',
                );
                player.events(
                  world.terminals,
                  agent.id,
                  'events/permission.jsonl',
                  through: (event) => _blocks(event),
                );
                await until(
                  () => events.any(
                    (event) => event.kind == ChatEventKind.needsAttention,
                  ),
                );
                attention = [
                  for (final event in events)
                    if (event.kind == ChatEventKind.needsAttention)
                      event.screenText,
                ];
                final keys =
                    jsonDecode(
                          utf8.decode(kit.bytes('keys/permission.json')),
                        )
                        as List;
                for (final key in keys) {
                  await world.agents.keys(agent.id, key as String);
                }
                pressed = [...world.terminals.pressed];
              });

              test('then the chat brings its screen\'s question to you.', () {
                expect(attention, [
                  kit.json('screens/permission.json')['text'],
                ]);
              });

              test('then your keys reach its terminal.', () {
                expect(pressed, [
                  for (final key
                      in jsonDecode(
                            utf8.decode(kit.bytes('keys/permission.json')),
                          )
                          as List)
                    '${agent.id} $key',
                ]);
              });
            },
          );
        },
        skip:
            kit.skipOf('allow') ??
            switch (kit.way('allow')) {
              'screen' => null,
              'dialog' => 'its kit\'s own dialog comes as Allow?\'s card',
              _ => 'its kit asks through its hook',
            },
      );

      // An agent whose own dialog it tells hc as a permission it's blocked
      // on, as Antigravity's (other-agents/p12 A): its card, and its keys,
      // which its live run pressed and saw take (AgentProgram
      // .dialogAnswer).
      group(
        'Given a watched chat of the agent, whose Allow? is its own dialog\'s card, and its recorded turn that asked to run a command,',
        () {
          late ApprovalWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            agent = await world.launch(kind: kit.kind);
          });

          group(
            'when its screen and its block play, and you allow its card,',
            () {
              late ApprovalRequest card;
              late List<String> pressed;

              setUpAll(() async {
                // Its screen as hc read it, which its program reads its keys
                // off (AgentProgram.dialogAnswer).
                player.screen(
                  world.terminals,
                  agent.id,
                  'screens/permission.json',
                );
                player.events(
                  world.terminals,
                  agent.id,
                  'events/permission.jsonl',
                  through: _blocks,
                );
                await until(
                  () => world.pendingIds(agent.id).isNotEmpty,
                  what: 'its card',
                );
                card = world.agents.agents[agent.id]!.pendingApprovals.single;
                await world.approvals.answer(card.id, allow: true);
                pressed = [...world.terminals.pressed];
              });

              test(
                'then its card names the tool and the command it asked, '
                'as its words to hc name them, or its screen, for an agent '
                'whose card reads it there (S430).',
                () {
                  final words = [
                    for (final line in kit.lines('events/permission.jsonl'))
                      if (jsonDecode(line) case final Map<String, Object?> event
                          when _blocks(event))
                        ((event['data']! as Map)['status']! as Map)['msg']
                            as String,
                  ].first;

                  final (tool, summary) = switch (kit.way('dialogAsk')) {
                    'screen' => _screenAsk(
                      kit.json('screens/permission.json')['text']! as String,
                    ),
                    _ => _dialogAsk(words),
                  };

                  expect(
                    (card.kind, card.tool, card.summary),
                    (ApprovalKind.dialog, tool, summary),
                  );
                },
              );

              test('then the keys its run pressed reach its terminal.', () {
                expect(pressed, [
                  for (final key
                      in jsonDecode(
                            utf8.decode(kit.bytes('keys/permission.json')),
                          )
                          as List)
                    '${agent.id} $key',
                ]);
              });
            },
          );
        },
        skip:
            kit.skipOf('allow') ??
            (kit.way('allow') == 'dialog'
                ? null
                : 'its kit asks no dialog of its own as a card'),
      );

      // An agent whose own dialog takes a deny's words in its own box,
      // typed past hc's block (AgentProgram.dialogTakesWords), as Grok's:
      // the keys and words its live run gave it, its file not written and
      // its turn gone on with them.
      group(
        'Given a watched chat of the agent, whose dialog takes a deny\'s words, and its recorded turn that asked to run a second command,',
        () {
          late ApprovalWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            agent = await world.launch(kind: kit.kind);
          });

          group(
            'when its screen and its block play, you deny its card with your words, and the rest of its recorded turn plays,',
            () {
              late List<String> pressed;
              late List<Map<String, Object?>> sent;
              late String? endedAt;
              late ApprovalEnd? end;

              setUpAll(() async {
                player.screen(world.terminals, agent.id, 'screens/deny.json');
                player.events(
                  world.terminals,
                  agent.id,
                  'events/deny.jsonl',
                  through: _blocks,
                );
                await until(
                  () => world.pendingIds(agent.id).isNotEmpty,
                  what: 'its card',
                );
                final card =
                    world.agents.agents[agent.id]!.pendingApprovals.single;
                await world.approvals.answer(
                  card.id,
                  allow: false,
                  reason: deniedWith,
                );
                pressed = [...world.terminals.pressed];
                sent = [
                  for (final (method, params) in world.core.calls)
                    if (method == 'terminal.send' &&
                        params['terminal'] == agent.id)
                      params,
                ];
                player.events(
                  world.terminals,
                  agent.id,
                  'events/deny.jsonl',
                  after: _blocks,
                );
                await until(
                  () =>
                      world.agents.agents[agent.id]?.status?.word != 'blocked',
                  what: 'the end of its block',
                );
                end = (await world.lineOnce(agent.chatId, card.id)).approvalEnd;
                await until(
                  () => switch (world.agents.agents[agent.id]?.status?.word) {
                    'done' || 'idle' => true,
                    _ => false,
                  },
                  what: 'its rest',
                );
                endedAt = world.agents.agents[agent.id]!.status!.word;
              });

              test(
                'then its turn goes on with your words to its end, done, never cancelled at the deny.',
                () {
                  expect(endedAt, 'done');
                },
              );

              test('then its Allow?\'s line reads Denied.', () {
                expect(end, ApprovalEnd.denied);
              });

              test(
                'then the keys its run pressed reach its terminal, in one press.',
                () {
                  expect(pressed, [
                    '${agent.id} '
                        '${(kit.json('keys/deny.json')['keys']! as List).join(' ')}',
                  ]);
                },
              );

              test(
                'then your words go into its dialog as its run typed them, '
                'past its block.',
                () {
                  expect(sent, [
                    {
                      'terminal': agent.id,
                      'text': kit.json('keys/deny.json')['words'],
                      'force': true,
                    },
                  ]);
                },
              );
            },
          );
        },
        skip:
            kit.skipOf('allow') ??
            (kit.way('allow') == 'dialog' &&
                    programOf(kit.kind)!.dialogTakesWords
                ? null
                : 'its kit\'s dialog takes no words of a deny in its own box'),
      );

      group(
        'Given a chat of the agent in a project, and its recorded call that asks you questions, '
        'when the server takes the call as its hook sends it,',
        () {
          late List<Map<String, Object?>> questions;
          late List<Decision> rows;
          late List<String> versions;

          setUpAll(() async {
            final world = await DecisionWorld.start(builder);
            final Teammate caller = await world.coordinatorOf('contract');
            final call = kit.json('hooks/question.json')['tool_input']! as Map;
            questions = [
              for (final question in call['questions']! as List)
                (question as Map).cast<String, Object?>(),
            ];
            await world.decisions.ask(caller.token, jsonEncode(call));
            rows = await world.rowsOf(caller);
            versions = [
              for (final row in rows)
                await File(
                  '${world.folderOf(caller, row.topic, row.code)}/v1.md',
                ).readAsString(),
            ];
          });

          test(
            'then each question opens a decision of its own, waiting for your answer.',
            () {
              expect(
                [for (final row in rows) row.state],
                allOf(
                  equals([for (final _ in questions) DecisionState.waiting]),
                  isNotEmpty,
                ),
              );
            },
          );

          test('then each decision is headed by its question\'s words.', () {
            expect(
              [for (final version in versions) version.split('\n').first],
              [for (final question in questions) '# ${question['question']}'],
            );
          });
        },
        skip:
            kit.skipOf('question') ??
            (kit.way('question') == 'hook'
                ? null
                : 'its kit asks no question through a hook'),
      );

      group(
        'Given a ready chat of the agent, its images kept in a folder,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String images;

          setUpAll(() async {
            images = '${(await scratchFolder()).path}/images';
            world = await ChatWorld.start(
              builder,
              images: ChatImages(directory: images),
            );
            agent = await world.launch(kind: kit.kind);
            await statusShown(
              world.agents,
              world.terminals,
              agent.id,
              'idle',
            );
          });

          group('when you send it words with an image,', () {
            late String typed;
            late List<String> saved;
            late List<List<int>> held;

            setUpAll(() async {
              await world.agents.sendToChat(
                agent.chatId,
                'Reply with one word: the main color of this image.',
                images: [ChatImage(name: 'blue.png', bytes: _png)],
              );
              typed = [
                for (final (method, params) in world.core.calls)
                  if (method == 'terminal.send' &&
                      params['terminal'] == agent.id)
                    params['text']! as String,
              ].last;
              saved = [
                for (final file in Directory(
                  '$images/${agent.chatId}',
                ).listSync().whereType<File>())
                  if (file.path.endsWith('.png')) file.path,
              ];
              held = [for (final path in saved) File(path).readAsBytesSync()];
            });

            test(
              'then the agent is typed its words, then the image\'s path on a line of its own.',
              () {
                expect(
                  typed,
                  [
                    'Reply with one word: the main color of this image.',
                    ...saved,
                  ].join('\n'),
                );
              },
            );

            test('then that path holds the image you sent, byte for byte.', () {
              expect(held, [_png.buffer.asUint8List()]);
            });
          });

          group(
            'when its recorded session, sent an image by its path, plays into its transcript,',
            () {
              late List<String> sent;
              late List<String> shown;

              setUpAll(() async {
                final recorded = kit.lines('transcripts/image.jsonl');
                final paths = RegExp(r'(/[^"\s\\]+)/([^/"\s\\]+\.png)');
                sent = {
                  for (final line in recorded)
                    for (final match in paths.allMatches(line)) match.group(2)!,
                }.toList();
                final folders = {
                  for (final line in recorded)
                    for (final match in paths.allMatches(line)) match.group(1)!,
                };
                // The images where the server keeps the chat's: the probe's
                // folder, in the recording, is the chat's.
                String moved(String line) => folders.fold(
                  line,
                  (line, folder) =>
                      line.replaceAll(folder, '$images/${agent.chatId}'),
                );
                final path = '${(await scratchFolder()).path}/images.jsonl';
                await File(
                  path,
                ).writeAsString(
                  [for (final line in recorded) '${moved(line)}\n'].join(),
                );
                await world.labelSession(
                  agent.id,
                  sessionId: 'contract-images',
                  path: path,
                );
                final items = (await world.streams.page(agent.chatId)).items;
                shown = {for (final item in items) ...?item.images}.toList();
              });

              test('then the chat shows each image it was sent, in order.', () {
                expect(shown, allOf(equals(sent), isNotEmpty));
              });
            },
          );
        },
        // A turn of its launch's session.
        skip: kit.skipOf('image', needs: const ['launch']),
      );

      /// A new chat of the agent's in a world that keeps its images, whose
      /// session wrote [recorded], each image it names where the server keeps
      /// that chat's (mechanics only).
      Future<(ChatWorld, AgentView)> chatOf(Iterable<String> recorded) async {
        final images = '${(await scratchFolder()).path}/images';
        final world = await ChatWorld.start(
          builder,
          images: ChatImages(directory: images),
        );
        final agent = await world.launch(kind: kit.kind);
        await statusShown(world.agents, world.terminals, agent.id, 'idle');
        final paths = RegExp(r'(/[^"\s\\]+)/[^/"\s\\]+\.png');
        final folder = recorded
            .map((line) => paths.firstMatch(line)?[1])
            .nonNulls
            .first;
        final path = '${(await scratchFolder()).path}/session.jsonl';
        await File(path).writeAsString(
          [
            for (final line in recorded)
              '${line.replaceAll(folder, '$images/${agent.chatId}')}\n',
          ].join(),
        );
        await world.labelSession(agent.id, sessionId: 'images', path: path);
        return (world, agent);
      }

      /// Your messages in chat [chatId]'s thread, each its words and its images
      /// (mechanics only).
      Future<List<(String?, String?)>> yoursIn(
        ChatWorld world,
        int chatId,
      ) async => [
        for (final item in (await world.streams.page(chatId)).items)
          if (item.kind == ChatItemKind.userText)
            (item.text, item.images?.join(' ')),
      ];

      test(
        'Given a chat of the agent whose session took its skill harbor, with words and the images red and blue, '
        'when its thread is read, '
        'then your message stands once, as you sent it, with both.',
        () async {
          final (world, agent) = await chatOf(
            kit.lines('transcripts/skill_images.jsonl'),
          );

          final yours = await yoursIn(world, agent.chatId);

          expect(yours, [
            (
              '${kit.way('skillMark')}harbor Name the main colour of each picture, one word each, then stop.',
              '20261226T150000.000Z-red.png 20261226T150000.001Z-blue.png',
            ),
          ]);
        },
        skip: kit.skipOf('image', needs: const ['launch']),
      );

      test(
        'Given a Claude session whose skill with a picture was queued during a turn and then ran, '
        'when its thread is read, '
        'then both your messages stand once and the skill keeps its picture.',
        () async {
          final (world, agent) = await chatOf(
            kit.lines('transcripts/skill_image_mid_turn.jsonl'),
          );

          final yours = await yoursIn(world, agent.chatId);

          expect(yours, [
            (
              'Run the shell command `sleep 12` in the foreground, then reply with the word slept.',
              null,
            ),
            (
              '/harbor Name the main colour of each picture, one word each, then stop.',
              '20261226T150000.000Z-red.png',
            ),
          ]);
        },
        skip:
            kit.skipOf('image', needs: const ['launch']) ??
            (kit.holds('transcripts/skill_image_mid_turn.jsonl')
                ? null
                : 'The kit has no recorded skill taken from its queue.'),
      );

      group(
        'Given a chat of the agent whose session took a goal, with words and the images red and blue, and works at it still,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            (world, agent) = await chatOf(
              whileGoalStands(
                kit.lines('transcripts/goal_images.jsonl'),
              ).toList(),
            );
          });

          test(
            'when its thread is read, '
            'then your goal stands once, its words alone, with both.',
            () async {
              final yours = await yoursIn(world, agent.chatId);

              expect(yours, [
                (
                  'Name the main colour of each picture, one word each, then stop.',
                  '20261226T150000.000Z-red.png 20261226T150000.001Z-blue.png',
                ),
              ]);
            },
          );

          test(
            'when its strip is read, '
            'then it says your words alone.',
            () async {
              final stand = await world.transcripts.goals(agent.chatId);

              expect(
                stand.goal?.objective,
                'Name the main colour of each picture, one word each, then stop.',
              );
            },
          );
        },
        skip: kit.skipOf('goal', needs: const ['image', 'launch']),
      );

      /// An idle agent of [session] in [world], its live tail following its
      /// transcript: what plays into it then is told as it's written, with no
      /// error of hc's to have it read back.
      Future<({String agentId, int chatId, String path})> followed(
        ResumeWorld world,
        String session,
      ) async {
        final agent = await world.idleAgent(session, kind: kit.kind);
        await until(
          () => world.chats.list.follows(agent.chatId),
          what: 'its tail following its transcript',
        );
        return agent;
      }

      /// How an idle agent's turn stopped once its [session]'s [recording]
      /// played into its transcript, through the line that stopped it, as
      /// the agent had written it then.
      Future<Interruption?> stopped(String session, String recording) async {
        final world = await ResumeWorld.start(
          builder,
          clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
        );
        final agent = await followed(world, session);
        await player.transcript(recording, agent.path, through: stops);
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its interruption',
        );
        return world.interruptionOf(agent.chatId);
      }

      group(
        'Given an idle agent of a project, and the decisions where its checks open,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
              checks: true,
            );
            agent = await followed(world, 'contract-login');
          });

          group(
            'when its recorded session, refused its login, plays into its transcript through its stop,',
            () {
              late Decision? check;

              setUpAll(() async {
                await player.transcript(
                  'transcripts/login.jsonl',
                  agent.path,
                  through: stops,
                );
                await until(() => world.interruptionOf(agent.chatId) != null);
                final projectId = world.chats.agents
                    .chat(agent.chatId)!
                    .projectId!;
                check = world.decisions!.decisionIn(projectId, 'login/c1');
              });

              test(
                'then its turn stops on its login, with no next try but your check.',
                () {
                  expect(
                    (
                      world.interruptionOf(agent.chatId)?.cause,
                      world.interruptionOf(agent.chatId)?.nextTryAt,
                    ),
                    (InterruptionCause.login, null),
                  );
                },
              );

              test('then a check opens in its chat, for you to log it in.', () {
                expect(
                  (check?.kind, check?.state, check?.chatId),
                  (DecisionKind.check, DecisionState.waiting, agent.chatId),
                );
              });
            },
          );
        },
        skip: kit.skipOf('login'),
      );

      group(
        'Given an idle agent, and its recorded session whose connection was lost mid-turn,',
        () {
          late Interruption? interruption;

          setUpAll(() async {
            interruption = await stopped(
              'contract-connection',
              'transcripts/connection.jsonl',
            );
          });

          test(
            'when it plays into its transcript through its stop, '
            'then its turn stops on its connection, with its next try.',
            () {
              expect(
                (interruption?.cause, interruption?.nextTryAt != null),
                (InterruptionCause.connection, true),
              );
            },
          );
        },
        skip: kit.skipOf('connection'),
      );

      group(
        'Given an idle agent, and its recorded session stopped by a usage limit,',
        () {
          late Interruption? interruption;

          setUpAll(() async {
            interruption = await stopped(
              'contract-usage-limit',
              'transcripts/usage_limit.jsonl',
            );
          });

          test(
            'when it plays into its transcript through its stop, '
            'then its turn stops on the limit, with its next try at the reset.',
            () {
              expect(
                (
                  interruption?.cause,
                  interruption?.resetsAt != null,
                  interruption?.nextTryAt == interruption?.resetsAt,
                ),
                (InterruptionCause.usageLimit, true, true),
              );
            },
          );
        },
        skip: kit.skipOf('usage_limit'),
      );

      group(
        'Given an idle agent, and its recorded session stopped by a full service,',
        () {
          late Interruption? interruption;

          setUpAll(() async {
            interruption = await stopped(
              'contract-capacity',
              'transcripts/capacity.jsonl',
            );
          });

          test(
            'when it plays into its transcript through its stop, '
            'then its turn stops on the capacity, with its next try.',
            () {
              expect(
                (interruption?.cause, interruption?.nextTryAt != null),
                (InterruptionCause.capacity, true),
              );
            },
          );
        },
        skip: kit.skipOf('capacity'),
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [states] with each that repeats the one before it left out.
List<AgentState> _states(List<AgentState> states) => [
  for (var i = 0; i < states.length; i++)
    if (i == 0 || states[i] != states[i - 1]) states[i],
];

/// Whether [states] end with [tail], in order.
bool _endsWith(List<AgentState> states, List<AgentState> tail) =>
    states.length >= tail.length &&
    [
      for (var i = 0; i < tail.length; i++)
        states[states.length - tail.length + i] == tail[i],
    ].every((same) => same);

/// Whether hc [event] puts a hook's ask on its terminal: a label under
/// `ruddr.ask.`.
bool _asks(Map<String, Object?> event) => switch (event) {
  {'type': 'labels', 'data': {'labels': final Map labels}} => labels.keys.any(
    (key) => '$key'.startsWith('ruddr.ask.'),
  ),
  _ => false,
};

/// Whether hc [event] is a status that blocks on a permission.
bool _blocks(Map<String, Object?> event) => switch (event) {
  {
    'type': 'status',
    'data': {'status': {'state': 'blocked', 'kind': 'permission'}},
  } =>
    true,
  _ => false,
};

/// What a dialog's [words], those its agent reported to hc while it asked,
/// name of its ask, read as its recordings say them:
/// `approve <tool>: <what>`, Claude's and Antigravity's;
/// `Allow <tool> to <what>?`, Grok's to change a file; else no tool, its
/// words whole, as its card shows them.
/// What a dialog asks, as the screen [screen] shows it, read by none of
/// the server's code: the last head of its frame, `┃  ›  <words>`, a
/// file's `Allow <tool> to <what>?`, else the command its `│` lines show
/// under it, each one's `┆` lines after it, a `·` at a wrap its space,
/// each of its lines on a line of its own, Run.
(String, String) _screenAsk(String screen) {
  final framed = [
    for (final line in screen.split('\n'))
      if (RegExp(r'^\s*┃\s?(.*)$').firstMatch(line) case final match?)
        match[1]!.trim(),
  ];
  final head = framed.lastIndexWhere((line) => line.startsWith('›'));
  final words = framed[head].substring(1).trim();
  if (RegExp(r'^Allow (\S+) to (.+)\?$').firstMatch(words) case final match?) {
    return (match[1]!, match[2]!);
  }
  final lines = <String>[];
  for (final line in framed.skip(head + 1)) {
    if (line.startsWith('│')) {
      lines.add(line.substring(1).trim());
    } else if (line.startsWith('┆') && lines.isNotEmpty) {
      final part = line.substring(1).trim();
      final last = lines.removeLast();
      lines.add(
        last.endsWith('·')
            ? '${last.substring(0, last.length - 1)} $part'
            : part.startsWith('·')
            ? '$last ${part.substring(1)}'
            : '$last$part',
      );
    } else {
      break;
    }
  }
  return ('Run', lines.join('\n'));
}

(String, String) _dialogAsk(String words) {
  if (RegExp(
        r'^approve ([^:]+):\s*(.*)$',
        caseSensitive: false,
      ).firstMatch(words)
      case final match?) {
    return (match[1]!, match[2]!);
  }
  if (RegExp(r'^Allow (\S+) to (.+)\?$').firstMatch(words) case final match?) {
    return (match[1]!, match[2]!);
  }
  return ('?', words);
}
