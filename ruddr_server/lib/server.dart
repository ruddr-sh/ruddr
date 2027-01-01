import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    as cloud
    show Client;
import 'package:serverpod/protocol.dart' as serverpod show RuntimeSettings;
import 'package:serverpod/serverpod.dart';
// Serverpod's reader of its arguments, which it doesn't export: the run
// mode is read by it, the one parser of the server's arguments (S308).
// ignore: implementation_imports
import 'package:serverpod/src/server/command_line_args.dart'
    show CommandLineArgs;

import 'src/account/cloud_account.dart';
import 'src/account/machine_id.dart';
import 'src/agents/agent_programs.dart';
import 'src/agents/agent_service.dart';
import 'src/agents/agent_versions.dart';
import 'src/agents/agents_here.dart';

import 'src/agents/taught_skills.dart';
import 'src/agents/feature_reads.dart';
import 'src/agents/found_agents.dart';
import 'src/agents/credential_files.dart';
import 'src/agents/launch_recipe.dart';
import 'src/agents/model_lists.dart';
import 'src/agents/outside_sessions.dart';
import 'src/agents/own_defaults.dart';
import 'src/agents/owner_voice.dart';
import 'src/agents/queue_pulls.dart';
import 'src/agents/server_hc.dart';
import 'src/agents/settings_follow.dart';
import 'src/agents/shortcut_lists.dart';
import 'src/agents/unread_names.dart';
import 'src/agents/version_moves.dart';
import 'src/approvals/approval_lines.dart';
import 'src/approvals/approval_service.dart';
import 'src/backups/backups.dart';
import 'src/backups/way_back.dart';
import 'src/calls/call_service.dart';
import 'src/calls/devices.dart';
import 'src/calls/fcm_sender.dart';
import 'src/calls/push_sender.dart';
import 'src/own_server.dart';
import 'src/pairing/anywhere_endpoint.dart';
import 'src/pairing/anywhere_record.dart';
import 'src/pairing/endpoint_key.dart';
import 'src/pairing/here_key.dart';
import 'src/pairing/pairing.dart';
import 'src/pairing/wifi_certificate.dart';
import 'src/pairing/wifi_listener.dart';
import 'src/changes/baked_changes.dart';
import 'src/chats/auto_resume.dart';
import 'src/chats/chat_deletes.dart';
import 'src/chats/background_views.dart';
import 'src/chats/chat_finds.dart';
import 'src/chats/chat_images.dart';
import 'src/chats/chat_list.dart';
import 'src/chats/chat_goals.dart';
import 'src/chats/chat_marks.dart';
import 'src/chats/chat_models.dart';
import 'src/chats/chat_views.dart';
import 'src/chats/chat_streams.dart';
import 'src/chats/chat_warming.dart';
import 'src/chats/row_reads.dart';
import 'src/chats/compactions.dart';
import 'src/chats/not_seen_lines.dart';
import 'src/chats/history_expiry.dart';
import 'src/chats/met_goals.dart';
import 'src/chats/pauses.dart';
import 'src/chats/pictures_endpoint.dart';
import 'src/chats/picks.dart';
import 'src/chats/place_drafts.dart';
import 'src/chats/relaunches.dart';
import 'src/chats/skill_lines.dart';
import 'src/decisions/decision_service.dart';
import 'src/disk_turns.dart';
import 'src/ends_in_time.dart';
import 'src/feedback/answer_reports.dart';
import 'src/feedback/reported_answers.dart';
import 'src/files/files_service.dart';
import 'src/files_at_once.dart';
import 'src/former_migrations.dart';
import 'src/generated/endpoints.dart';
import 'src/generated/protocol.dart';
import 'src/github/github_client.dart';
import 'src/github/github_pictures.dart';
import 'src/grok/grok_sdk.dart';
import 'src/grok/grok_sdk_here.dart';
import 'src/projects/agent_keeps.dart';
import 'src/projects/project_archives.dart';
import 'src/projects/project_deletes.dart';
import 'src/projects/project_places.dart';
import 'src/projects/project_renames.dart';
import 'src/projects/project_service.dart';
import 'src/projects/rail_numbers.dart';
import 'src/projects/ruddr_folder.dart';
import 'src/local_proxy.dart';
import 'src/loopback.dart';
import 'src/answer_compression.dart';
import 'src/stream_compression.dart';
import 'src/machine/awake.dart';
import 'src/machine/awake_holder.dart';
import 'src/machine/awake_reads.dart';
import 'src/machine/linux_power.dart';
import 'src/machine/app_gone.dart';
import 'src/machine/app_holder.dart';
import 'src/machine/app_restart.dart';
import 'src/machine/carried_server.dart';
import 'src/machine/core_start.dart';
import 'src/machine/installers.dart';
import 'src/machine/machine_adds.dart';
import 'src/machine/cursor_hooks_left.dart';
import 'src/machine/disk_note.dart';
import 'src/machine/disk_service.dart';
import 'src/machine/disk_troubles.dart';
import 'src/machine/disk_writes.dart';
import 'src/machine/libc.dart' show allowOpenFiles;
import 'src/machine/last_run.dart';
import 'src/machine/late_start.dart';
import 'src/machine/libc.dart' show exitNow;
import 'src/machine/machine_holders.dart';
import 'src/machine/login_folders.dart';
import 'src/machine/machine_service.dart';
import 'src/machine/memory_log.dart';
import 'src/machine/server_log.dart';
import 'src/machine/process_reads.dart';
import 'src/machine/provider_accounts.dart';
import 'src/machine/subscription_limits.dart';
import 'src/machine/plan_questions.dart';
import 'src/machine/status_lines.dart';
import 'src/machine/sign_ins.dart';
import 'src/machine/subscriptions.dart';
import 'src/machine/system_reader.dart';
import 'src/machine/this_machine.dart';
import 'src/machine/token_reads.dart';
import 'src/machine/wsl_distro.dart';
import 'src/machine/wsl_hold.dart';
import 'src/machine/yours_alone.dart';
import 'src/numbered_rows.dart';
import 'src/one_zone.dart';
import 'src/pages/page_pictures.dart';
import 'src/raw_bodies.dart';
import 'src/reads_aside.dart';
import 'src/reviews/review_git.dart';
import 'src/roles/roles.dart';
import 'src/routines/routine_calls.dart';
import 'src/routines/routines.dart';
import 'src/rows/rule_rows.dart';
import 'src/services.dart';
import 'src/sleeps.dart';
import 'src/star/star_asks.dart';
import 'src/state/state_service.dart';
import 'src/team/fresh_lines.dart';
import 'src/team/housekeeping.dart';
import 'src/team/member_answers.dart';
import 'src/team/member_asks.dart';
import 'src/team/team_service.dart';
import 'src/team/worktrees.dart';
import 'src/terminals/chat_terminals.dart';
import 'src/threads/thread_service.dart';
import 'src/transcripts/chat_addresses.dart';
import 'src/transcripts/chat_links.dart';
import 'src/transcripts/handover_note.dart' show sizeWords;
import 'src/transcripts/recorded_lines.dart';
import 'src/transcripts/packed_transcript.dart' show brokenTranscript;
import 'src/transcripts/transcript_mirrors.dart';
import 'src/transcripts/chat_tokens.dart';
import 'src/transcripts/goal_reader.dart';
import 'src/transcripts/chat_work.dart';
import 'src/transcripts/chat_map.dart';
import 'src/transcripts/kept_scans.dart';
import 'src/transcripts/last_words.dart';
import 'src/transcripts/launch_reads.dart' show firstReadApart, stopReadsApart;
import 'src/transcripts/session_files.dart';
import 'src/transcripts/session_titles.dart';
import 'src/transcripts/kept_words.dart';
import 'src/transcripts/said_files.dart';
import 'src/transcripts/transcript_readings.dart';
import 'src/transcripts/transcript_service.dart';
import 'src/units/landing.dart';
import 'src/units/nightly.dart';
import 'src/units/review_worktrees.dart';
import 'src/units/team_settings.dart';
import 'src/timing/call_chat.dart';
import 'src/timing/call_times.dart';
import 'src/timing/call_timing.dart' show CallPart;
import 'src/timing/calls_that_read.dart' show endpointsWithNoChats;
import 'src/timing/frame_times.dart';
import 'src/timing/loop_watch.dart';
import 'src/timing/own_writes.dart';
import 'src/timing/timed_database.dart';
import 'src/timing/timed_endpoints.dart';
import 'src/units/unit_files.dart';
import 'src/starts/spawner.dart';
import 'src/starts/starts.dart';
import 'src/units/units.dart';
import 'src/units/tries.dart';
import 'src/units/wakes.dart';
import 'src/pages/save_lines.dart';
import 'src/agents/model_reads.dart';
import 'src/word_list.dart';

/// Builds the server and starts it on the loopback only, then follows hc.
///
/// Builds the server and starts it on the loopback only, then follows hc.
///
/// This machine is found first (S137; ThisMachine): its data folder, the
/// server's own for a development run, the port, your login shell and each
/// tool, which every part below asks. The port it serves on is written in
/// that folder ([portFileName]), for the agents' CLI and the app.
///
/// hc's socket is the one the `hc` CLI would reach: `HC_SOCKET`, else the
/// session's in `XDG_RUNTIME_DIR` (SPEC §7.1). Before its gateway connects,
/// the server starts hc's core for that session when none answers, hc's
/// default for the service, through a clean login shell and only where
/// hc gives it a unit of its own (S232; CoreStart); it serves while none
/// answers.
///
/// The server the Mac app carries, started with `--from-app`, finds its log
/// and its data folder itself, which it fills from the app first (S308;
/// CarriedServer).
///
/// With `--starts` alone, it's the server's spawner instead (S546;
/// [serveStarts]), until its stdin ends, whatever executable runs it, the
/// server's main or a test's fixture: a built server starts its own
/// executable so to start its git runs (`Starts.spawnerHere`), and one
/// that ran as a second server instead would start its own, without end.
///
/// It finds itself on [os], its system's own files under [root]: the system
/// it runs on, unless a test gives another (ThisMachine.find).
///
/// An update that put it in is done once its whole start has gone through,
/// every step that [_start] awaits, and it answers (S814): what a start needs
/// goes in there, so nothing the server awaits can come after the update is
/// told as done. Where a step throws before that, the server ends as one that
/// can't start ([WayBack.ends]), and the one before it can come back.
///
/// Returns the started [Serverpod], whose API port is `pod.server.port`.
Future<Serverpod> run(
  List<String> args, {
  MachineOs? os,
  String root = '',
}) async {
  if (args case [startsArgument]) exit(await serveStarts(stdin, stdout));
  return inOneZone(
    () => _run(args, os: os, root: root),
    log: (message) => stderr.writeln('server: $message'),
  );
}

/// [run]'s server, in the one zone it lives in ([inOneZone]).
Future<Serverpod> _run(
  List<String> args, {
  required MachineOs? os,
  required String root,
}) async {
  // Its spawner stands as long as it does, so no start ever forks it (S825).
  Starts.here.keep();
  WayBack? update;
  final Serverpod pod;
  try {
    pod = await _start(
      args,
      os: os,
      root: root,
      tellWayBack: (wayBack) => update = wayBack,
    );
  } on Object catch (error, stack) {
    final wayBack = update;
    if (wayBack == null || !wayBack.underWay) rethrow;
    stderr.writeln('update: a step of its start failed: $error\n$stack');
    await _cantStart(
      wayBack,
      'a step of its start failed'
      // Else its install says where.
      '${CarriedServer.startedBy(args) ? ', and its log says why: '
                '${CarriedServer.logIn('~')}' : ''}',
    );
  }
  if (update case final wayBack?) _updateDone(wayBack);
  return pod;
}

/// Says that the update which put this server in is done, once it answers
/// ([WayBack.answered]), or as it can't be said ends it where its install
/// waits to hear it. Until then, what you and your agents do waits (S871;
/// [holdWrites]).
void _updateDone(WayBack wayBack) {
  unawaited(
    wayBack
        .answered()
        .then((_) => wayBack.stands())
        .onError<FileSystemException>((error, _) async {
          final why =
              'saying that it answers failed: '
              '${error.osError?.message ?? error.message}';
          // Its install would take it for one that never answered.
          if (wayBack.installing) await _cantStart(wayBack, why);
          stderr.writeln('update: $why');
          wayBack.stays();
        }),
  );
}

/// Ends a server an update put in that can't start, saying [why]
/// ([WayBack.ends]).
Future<Never> _cantStart(WayBack wayBack, String why) async {
  stderr.writeln('update: this server can\'t start: $why');
  final status = await wayBack.ends(why);
  await stderr.flush();
  exit(status);
}

/// The files the server may have open at once, as far as the system lets it
/// (S981).
const _openFiles = 65536;

/// The whole start of [run]'s server, each step it awaits, with [os] and
/// [root] as there. Tells its way back from an update, where it has one
/// ([tellWayBack]), before anything changes your data.
Future<Serverpod> _start(
  List<String> args, {
  required MachineOs? os,
  required String root,
  required void Function(WayBack wayBack) tellWayBack,
}) async {
  // Before it opens anything, whoever started it: a system gives a program
  // 1,024 files open at once, or a Mac's launchd 256, and at that many a
  // server takes no connection and opens no file (S981).
  final filesRefused = allowOpenFiles(_openFiles);
  final environment = Platform.environment;
  final carried = CarriedServer.startedBy(args);
  // Serverpod drops every argument when it meets one it doesn't know, the
  // run mode with them, so the app's is taken out (S308): from here on,
  // these alone are the server's arguments, for its run mode and for
  // Serverpod.
  args = CarriedServer.serverpodArguments(args);
  if (carried) {
    // Its log, in ~/Library/Logs, and its data folder, which it runs in,
    // filled from the app's build, before anything reads either (S308).
    final started = await CarriedServer.start(
      environment: environment,
      executable: Platform.resolvedExecutable,
      log: (message) => stderr.writeln('app: $message'),
    );
    if (!started) {
      await stderr.flush();
      exit(1);
    }
  } else {
    // On macOS, the log launchd writes the server's output to, rolled at
    // 20 MB at this start and at each day's turn (S277; ServerLog).
    ServerLog.of(
      environment,
      log: (message) => stderr.writeln('log: $message'),
    )?.start();
  }
  if (filesRefused case final why?) {
    stderr.writeln('files: this server can\'t have $_openFiles open: $why');
  }
  final installed = _runModeOf(args, environment) == 'production';
  // First, so every buffer after it follows it: the installed server's
  // glibc gives back the large buffers it frees (S196), and what it holds
  // free every 10 minutes (S214).
  final trims = setAllocator(
    installed: installed,
    log: (line) => stderr.writeln('memory: $line'),
  )?..start();
  // The WSL distro the server runs in, found once (S141): the machine's
  // loop finds WSL's disk image by it, Files and the reviews name it for
  // Open in VS Code (S184), Machine names it for the Windows app's Start the
  // WSL (S250), and a restart's pause line names WSL (S233).
  final wslDistro = await WslDistro.here(environment);
  // And held up for as long as the server runs (S644), before anything
  // that takes time: WSL stops it 15 s after the last `wsl.exe` that runs
  // something in it, as the app's Start the WSL, whatever runs inside.
  final wslHold = switch (wslDistro) {
    final distro? => WslHold(
      distro: distro,
      log: (message) => stderr.writeln('wsl: $message'),
    )..start(),
    null => null,
  };
  final ThisMachine thisMachine;
  try {
    thisMachine = await ThisMachine.find(
      environment: environment,
      installed: installed,
      serverFolder: Directory.current.absolute.path,
      os: os,
      root: root,
      log: (message) => stderr.writeln('machine: $message'),
    );
  } on MachineException catch (error) {
    stderr.writeln('machine: $error');
    await stderr.flush();
    exit(1);
  }
  // What the installed server keeps is yours alone (S952), before it writes
  // any of it; a development run's folder is its checkout, as you have it.
  if (installed) {
    await closeToOthers([
      thisMachine.dataFolder,
    ], log: (message) => stderr.writeln('machine: $message'));
  }
  // The one reader of the system's processes (S271): the machine's
  // readings, the agents' sessions outside the app, and every process
  // asked of by its pid.
  final system = SystemReader.here();
  // All of them at once, off this loop (S726): the machine's figures, and
  // what the agents' terminals left running.
  final processes = IsolateReads(
    SystemReader.here,
    log: (message) => stderr.writeln('machine: $message'),
  );
  // Whether your PC's disk takes what the server writes (S749), known from
  // the first of its own writes that fails for it.
  final diskWrites = DiskWrites.here = DiskWrites(
    folder: thisMachine.dataFolder,
    log: (message) => stderr.writeln('disk: $message'),
  );
  // Every call's time, kept a day in the data folder (S155).
  final callTimes = CallTimes(
    folder: '${thisMachine.dataFolder}/call-times',
    log: diskWrites.once((message) => stderr.writeln('timing: $message')),
  );
  // How long the event loop is held, beside them, each time it is (S629).
  final loop = LoopWatch(onStall: callTimes.recordStall)..start();
  // The computer's sleeps, which the times to come go by (S866).
  Sleeps.here.watch(log: (message) => stderr.writeln('clock: $message'));
  // Each write's turn on the database's one writer, whichever session asks.
  final writer = WriterTurns(loop: loop);
  // What the server writes for itself stands behind them all (S811).
  final ownWrites = OwnWrites(writer);
  // What ends it in time however busy it is (S983), once it serves.
  EndsInTime? inTime;
  // Its way back from an update, where it has one, below.
  WayBack? wayBack;
  final pod = _RuddrPod(
    args,
    Protocol(),
    _TimedEndpoints(
      callTimes,
      loop,
      diskWrites,
      settled: () => wayBack?.settled,
      read: () => chatsRead(RuddrServices.agents),
    ),
    serverDirectory: Directory(thisMachine.dataFolder),
    databaseInterceptor: (session, database) => TimedDatabase(
      database,
      writer,
      by: TimedDatabase.nameOf(session),
      disk: diskWrites,
    ),
    // Every call carries a token (S446; SPEC §15): a paired app's, its
    // scope the owner's (S269), or an agent's own, its chat's.
    authenticationHandler: (session, token) async =>
        await RuddrServices.pairingIfSet?.authenticate(session, token) ??
        await RuddrServices.agentsIfSet?.authenticate(token),
    // On dart:io's adapter, whose sockets bind the loopback alone
    // (onDartIo; S550).
    configOverride: (config) => switch ((onDartIo(config), thisMachine.port)) {
      (final served, final port?) => served.copyWith(
        apiServer: served.apiServer.withResolvedPort(port),
      ),
      (final served, null) => served,
    },
  );
  if (wslHold != null) {
    pod.experimental.shutdownTasks.addTask('WSL', wslHold.close);
  }
  // A device's streams go compressed, as they did before Serverpod 4.2.0
  // and relic_io 2.1 stopped asking (S550; SPEC §5.3), and its calls'
  // answers, for a caller that takes them gzipped (S616): on another
  // machine, this one's own going as they are (S622).
  compressStreams(pod.server, asItIs: requestFromThisMachine);
  compressAnswers(pod.server, asItIs: requestFromThisMachine);
  // A picture goes up as its own bytes (S795).
  RawBodies.leave(pod.server, PictureBytesEndpoint.path);
  // Your data as it was, kept before a migration changes it, so an update
  // whose server doesn't start can be taken back (S814): the installed
  // server's alone, as its backups are. With no copy, nothing is migrated,
  // and the server ends.
  wayBack = switch (pod.config.database) {
    final SqliteDatabaseConfig database
        when installed && pod.config.applyMigrations =>
      WayBack(
        database: database
            .withResolvedLocalPath(pod.serverDirectory.path)
            .filePath,
        server: pod.serverDirectory,
      ),
    _ => null,
  };
  // How its last run ended, where nobody asked it to (S862): that one's
  // log couldn't say.
  if (installed) {
    final lastRun = LastRun(thisMachine.dataFolder);
    try {
      if (await lastRun.began() case final how?) {
        stderr.writeln('start: the last run ended with nobody asking: $how');
      }
      pod.experimental.shutdownTasks.addTask('Last run', lastRun.asked);
    } on FileSystemException catch (error) {
      stderr.writeln('start: how the last run ended isn\'t kept: $error');
    }
  }
  if (wayBack != null) {
    tellWayBack(wayBack);
    if (await wayBack.keep() case final why?) await _cantStart(wayBack, why);
  }
  if (adoptFormerMigrations(
    database: pod.config.database,
    serverDirectory: pod.serverDirectory,
    module: Protocol().getModuleName(),
  )) {
    stderr.writeln(
      'migrations: the database\'s record of "$formerModule", from before '
      'the rename, is now "${Protocol().getModuleName()}"',
    );
  }
  // hc's core, the one the gateway connects to, started when none answers
  // (S232; startup.md): by the script beside the hooks, which the install
  // runs too, in your login shell with a clean environment. Its socket is
  // where hc's start puts it, in the folders your profile names, if any
  // (S277).
  final startCore = '${pod.serverDirectory.path}/hooks/start-core.sh';
  // What Ruddr adds to this machine while it runs (S580; startup.md, The
  // first minutes): hc by itself, as it starts without it, and the agent
  // you pick, each with its maker's own installer, as the list beside the
  // server names it, the one install.sh offers from; and each tool added,
  // found where its installer put it, for every part below that runs it,
  // with no restart.
  final adds = RuddrServices.adds = MachineAdds(
    machine: thisMachine,
    installers: Installers('${pod.serverDirectory.path}/config/installers'),
    environment: environment,
    log: (message) => stderr.writeln('adds: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Adds', adds.close);
  final hcEnvironment = await CoreStart.environmentFor(
    script: startCore,
    shell: thisMachine.shell,
    environment: environment,
    log: (message) => stderr.writeln('hc: $message'),
  );
  // The titles the agents keep beside their sessions (S197), Codex's
  // index, read once for every session and followed from here, for the
  // rail's rows and Bring in.
  final titles = SessionTitles.inHomes(
    thisMachine.homes,
    log: (message) => stderr.writeln('titles: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Session titles', titles.close);
  // Where the agents keep their sessions, and which file each is in now
  // (S778), whatever its agent named at its start.
  // The start of each session outside Ruddr is read on a core of its own, one
  // after another, apart from the chats' reads and the pages you wait for, and
  // where each ran is kept for the next start (S1004).
  final sessionsAside = ReadsAside(
    most: 1,
    log: (message) => stderr.writeln('sessions: $message'),
  );
  pod.experimental.shutdownTasks.addTask(
    'Sessions aside',
    sessionsAside.close,
  );
  final outside = OutsideSessions.ofHomes(
    thisMachine.homes,
    system: system,
    paths: thisMachine.paths,
    titles: titles,
    readAside: sessionsAside.run,
    keptAt: '${thisMachine.dataFolder}/sessions-outside.jsonl',
    log: diskWrites.once((message) => stderr.writeln('sessions: $message')),
  );
  final sessionFiles = SessionFiles(
    outside: outside,
    log: (message) => stderr.writeln('sessions: $message'),
  );
  // One an agent packed away is read as it was (S780), what's before its
  // break where it breaks off.
  brokenTranscript = (path, read) => stderr.writeln(
    'sessions: $path breaks off: what it holds after ${sizeWords(read)} '
    "can't be read",
  );
  // With the sessions each SessionStart hook tells on its terminals as
  // they came, stamped as the server takes them (S268), those told while
  // it was away at its first snapshot.
  // Where each login file Ruddr signs in is kept (S351): a folder of its
  // own per subscription, in the server's data.
  final logins = LoginFolders('${thisMachine.dataFolder}/logins');
  final serverGateway = ServerGateway.follow(
    hcSocketPath(hcEnvironment),
    log: (message) => stderr.writeln('hc: $message'),
    sessionsLog: (message) => stderr.writeln('sessions: $message'),
    // A transcript an agent names under a subscription's own folder is
    // kept where it stays once that folder goes (S572's round 1).
    keptTranscriptOf: (terminal, path) => keptTranscriptOn(
      terminal.labels,
      path,
      loginsOf: logins.of,
      homes: thisMachine.homes,
    ),
    files: sessionFiles,
  );
  final gateway = serverGateway.gateway;
  final core = RuddrServices.core = CoreStart(
    script: startCore,
    hc: thisMachine[Tool.hc],
    hcAdded: () => adds[Tool.hc],
    shell: thisMachine.shell,
    environment: environment,
    asHcHasIt: hcEnvironment,
    log: (message) => stderr.writeln('hc: $message'),
  );
  // Its statements count as the call's database time, and their waits for
  // the writer apart (S155, S629; TimedDatabase).
  Future<T> withSession<T>(Future<T> Function(Session) action) async {
    final session = await pod.createSession(enableLogging: false);
    try {
      return await action(session);
    } finally {
      await session.close();
    }
  }

  // [withSession] for one service, whose writes are its [name]'s where a
  // call's record says who held the writer (L598), as its lock's is.
  WithSession sessionsOf(String name) =>
      <T>(action) => WriterTurns.as(name, () => withSession<T>(action));

  // A try of the disk writes in the database too: a row that goes with it.
  diskWrites.tries.add(
    () => withSession(
      (session) => session.db.transaction((transaction) async {
        final row = await DiskOutage.db.insertRow(
          session,
          DiskOutage(
            kind: DiskTroubleKind.unknown,
            since: DateTime.now().toUtc(),
            chatIds: [],
          ),
          transaction: transaction,
        );
        await DiskOutage.db.deleteRow(session, row, transaction: transaction);
      }),
    ),
  );
  pod.experimental.shutdownTasks.addTask('Disk', diskWrites.close);

  final home = thisMachine.home;
  // The folder of the chats in no project (S353), there from the start,
  // before anything can ask about it: a draft's lists in No project are
  // asked in it before any chat there has started (L354). What your agents
  // write there is yours alone too (S952).
  if (home != null) {
    try {
      await RuddrFolder.makeNoProject(home);
    } on FileSystemException catch (error) {
      stderr.writeln(
        'agents: couldn\'t make ${RuddrFolder.noProjectIn(home)}: '
        '${error.osError?.message ?? error.message}',
      );
    }
    await closeToOthers([
      '$home/${RuddrFolder.name}',
    ], log: (message) => stderr.writeln('agents: $message'));
  }
  // Each tool by the full path the machine found it at (S137); git by its
  // name when it found none, so each part that reads a repository fails
  // as it did, its gap named at the start.
  final git = thisMachine[Tool.git] ?? 'git';
  // Only the app speaks for you (§20): its refusals are logged.
  RuddrServices.ownerVoice = OwnerVoice(
    log: (message) => stderr.writeln('owner: $message'),
  );
  // Its build and its changes, as its bundle baked them beside its config
  // (S90; tool/build_bundle.sh): none for a checkout's development run.
  final changes = RuddrServices.changes = BakedChanges(
    path: '${pod.serverDirectory.path}/config/changes.json',
    log: (message) => stderr.writeln('changes: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Changes', changes.close);
  // What you wait for that's read as you ask, off this loop (S808): a page
  // of a chat's history, a page's picture (S815).
  final readsAside = ReadsAside(
    log: (message) => stderr.writeln('reads: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Reads aside', readsAside.close);
  // What a long history's map is cut from (S945), and the chats' kept maps, each
  // of some megabytes (S840), one after another on a core of their own: a page
  // you wait for never stands in line behind them.
  final mapsAside = ReadsAside(
    most: 1,
    log: (message) => stderr.writeln('maps: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Maps aside', mapsAside.close);
  // What a start reads of every chat, its row's last lines and its tail's open
  // turn, on two cores at most, apart from the pages for the same reason (S840).
  final rowsAside = ReadsAside(
    most: 2,
    log: (message) => stderr.writeln('rows: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Rows aside', rowsAside.close);
  // Beside the hooks: the checkout's own, or the service's (README).
  // Yours everywhere, and your team templates beside them (S101); each
  // project's own are in its repository's .agents/.
  final roles = RuddrServices.roles = Roles(
    directory: '${pod.serverDirectory.path}/roles',
    teams: '${pod.serverDirectory.path}/teams',
    log: (message) => stderr.writeln('roles: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Roles', roles.close);
  // Your messages' images, in the data directory beside the decisions
  // (S72): the service's own folder, or the checkout's for a development
  // run (README). Your notes' are kept there too (L114).
  final images = ChatImages(directory: '${pod.serverDirectory.path}/images');
  // GitHub as your gh login: a PR's review reads it (S115; §26), and Post
  // as an issue writes to it (S150). A test's server reads a stand-in on
  // this machine in its place, which its environment names (S618).
  final github = GitHubClient.started(
    environment,
    gh: thisMachine[Tool.gh],
    log: (message) => stderr.writeln('github: $message'),
  );
  // The pictures in the words said there, each once a device shows it (S1037).
  final gitHubPictures = RuddrServices.gitHubPictures = GitHubPictures(
    directory: '${pod.serverDirectory.path}/github-pictures',
    github: github,
    log: (message) => stderr.writeln('github: $message'),
  )..start();
  pod.experimental.shutdownTasks.addTask(
    'Pictures of GitHub',
    () async => gitHubPictures.close(),
  );
  final projects = RuddrServices.projects = ProjectService(
    withSession: sessionsOf('projects'),
    images: images,
    // The folder New project reads `~` as (S106).
    home: home,
    windowsHome: wslDistro == null ? null : WslDistro.userFolder,
    git: git,
    gitHub: github,
    log: (message) => stderr.writeln('projects: $message'),
  );
  // Ruddr's entries in your Cursor's `hooks.json`, which its launches
  // added (L242), taken back out now that Cursor is gone (S316), by the
  // installed server alone; yours stay.
  await retireRuddrCursorEntries(
    installed: installed,
    home: home,
    log: stderr.writeln,
  );
  // Each agent's own settings, read only: its own model and effort (S98),
  // and the auto-compact windows they give its models (§22).
  final settings = {
    for (final program in agentPrograms)
      program.kind: program.settingsIn(
        thisMachine.homes[program.kind],
        log: (message) => stderr.writeln('settings: $message'),
      ),
  };
  // What a chat's card lists to pick (S85): beside the server's config,
  // the checkout's or the service's (tool/install.sh); and what
  // each agent runs on when nothing names it (S98).
  final own = OwnDefaults(
    settings: settings,
    withSession: sessionsOf('session defaults'),
    log: (message) => stderr.writeln('models: $message'),
  );
  // Each agent's own models, each with its efforts, asked through its own
  // CLI, as the machine runs it, at the start and as its version moves
  // (L274), the last list kept for a start with it unreachable.
  final modelReads = ModelReads(
    programs: adds.byAgent(
      (program, command) => program.models == null
          ? null
          : [...thisMachine.loginShell.exec, command],
    ),
    homes: thisMachine.homes,
    keptAt: '${pod.serverDirectory.path}/models.json',
    log: (message) => stderr.writeln('models: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Models', modelReads.close);
  final models = RuddrServices.models = ModelLists(
    path: '${pod.serverDirectory.path}/config/models.yaml',
    roles: roles,
    own: own,
    reads: modelReads,
    log: (message) => stderr.writeln('models: $message'),
  );
  await models.start();
  pod.experimental.shutdownTasks.addTask('Model lists', models.close);
  // Every launch goes through your login shell, in its form, bash's, zsh's
  // or fish's (S267): an agent's, a land's, and each read run as a launch
  // runs it. An agent's is given full paths besides: the server's address,
  // the CLI's and hc's, so neither its hooks nor the agent lean on PATH.
  final loginShell = thisMachine.loginShell;
  final launchPaths = LaunchPaths(
    shell: loginShell,
    server: 'http://localhost:${pod.config.apiServer.port}/',
    cli: thisMachine.cli,
    hc: thisMachine[Tool.hc],
    hcAdded: () => adds[Tool.hc],
    agents: (kind) => switch (programOf(kind)) {
      final program? => adds.commandOf(program),
      null => null,
    },
  );
  // The versions of Claude Code and Codex installed, read as a launch
  // runs them, as the server starts and every 30 minutes (S147).
  final versions = AgentVersions(
    shell: loginShell.exec,
    mayBeHere: adds.mayHave,
    log: (message) => stderr.writeln('versions: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Versions', versions.close);
  // Cursor's SDK, which reads Grok's chats, fetched from npm where Grok is
  // (S575), into the data folder, which an update of Ruddr leaves.
  final grokSdk = GrokSdk.here = GrokSdk(
    lock: GrokSdk.lockHere(),
    folder: '${thisMachine.dataFolder}/grok-sdk',
    clearsOld: true,
    log: (message) => stderr.writeln('grok: $message'),
  )..follow(versions, home: thisMachine.homes[AgentKind.grok]);
  pod.experimental.shutdownTasks.addTask('Cursor\'s SDK', grokSdk.close);
  // Each agent's models, read as its version is first found and each time
  // it moves (L274), in the background: the versions' reads go on.
  modelReads.follow(versions);
  // The late start after a boot (S278): on its first start since a boot,
  // an installed server outside WSL answers at once, but reaches for hc,
  // and resumes the agents, once the machine has been up 3 minutes, or once
  // an app connects.
  final lateStart = RuddrServices.lateStart = LateStart.of(
    installed: installed,
    onWsl: wslDistro != null,
    dataFolder: thisMachine.dataFolder,
    log: (message) => stderr.writeln('start: $message'),
  );
  // What the agents keep by a folder's path, as they find it themselves.
  final keeps = AgentKeeps.of(
    environment,
    home,
    userId: system.userId,
    repositories: projects.repositories,
    log: (message) => stderr.writeln('projects: $message'),
  );
  // Which of the features a launch turns off each agent has, as its program,
  // run as a launch runs it, says (S631).
  final features = FeatureReads(
    programs: {
      for (final program in agentPrograms)
        if (program.features != null)
          program.kind: ?thisMachine.commandOf(program),
    },
    shell: loginShell.exec,
    log: (message) => stderr.writeln('features: $message'),
  );
  final agents = RuddrServices.agents = AgentService(
    gateway: gateway,
    // The folder a launch's `~` names.
    home: home,
    hooksDirectory: '${pod.serverDirectory.path}/hooks',
    withSession: sessionsOf('agents'),
    ownWrites: ownWrites,
    roles: roles,
    projectOf: projects.projectFor,
    projectHeld: projects.projectHolding,
    projectFolder: projects.folderOf,
    // A chat's folder, trusted for each agent before one runs there (S353,
    // S604).
    trust: keeps.trust,
    // In your home, Claude asks, and is answered Yes for its session (S612).
    asksTrust: keeps.asksIn,
    images: images,
    models: models,
    // Where a launch on another of Claude's subscriptions leaves its
    // token's file for its shell (S203): the server's own folder, swept as
    // it starts.
    credentials: '${thisMachine.dataFolder}/credentials',
    // Where each chat of an agent that reads its role and Ruddr's skills in
    // a folder of rules has its own (S337): the server's data, never a
    // project or the agent's home.
    rulesFolders: '${thisMachine.dataFolder}/rules',
    // What each agent's home gives a launch of it (S189), as its labels
    // mark it.
    homes: thisMachine.homes,
    // Where the agents keep their sessions: read only, to bring a session
    // in (SPEC §8.5); each agent's whose home was found.
    outside: outside,
    onWsl: wslDistro != null,
    launchPaths: launchPaths,
    // What a chat's terminal left running ends with it (S628), read of
    // this system's processes.
    system: system,
    processes: processes,
    log: (message) => stderr.writeln('agents: $message'),
  )..features = features;
  serverGateway.sessionStarts
    ..unread = agents.restsUnread
    ..lacks = agents.startLacks;
  // The names an agent's new version writes that no reader knows (S848), each
  // told once, then counted each hour and as the server stops.
  final unreadNames = agents.unreadNames = UnreadNames(
    log: (line) => stderr.writeln('new names: $line'),
  )..start();
  pod.experimental.shutdownTasks.addTask(
    'New names',
    () async => unreadNames.close(),
  );
  // The windows each agent's settings save for its models (S596), which
  // each running chat's record types into its session at its rest.
  agents.settings = settings;
  // What the server types goes in no agent while that can't be kept (S749).
  agents.disk = diskWrites;
  // The server's stop stops its agents' service (S216): nothing from hc
  // squares the records any more, each move under way is stored, and what
  // it began reading and writing lands before the database closes.
  // What reads the processes ends after it, as an end under way of what a
  // terminal left running still asks it (S726).
  pod.experimental.shutdownTasks.addTask(
    'Agents',
    () => agents.close().whenComplete(processes.close),
  );
  // A rename holds its project: no process starts in its folders but the
  // rename's own moves (S129; S156, ruling 4).
  agents.renaming = projects.isRenaming;
  // What a Codex agent is taught: Claude's plugins' text (S45), from the
  // hooks beside the roles; a server without them teaches Codex nothing.
  try {
    agents.taughtSkills = await TaughtSkills.read(
      '${pod.serverDirectory.path}/hooks',
    );
  } on FileSystemException catch (error) {
    final taught = wordList([
      for (final program in agentPrograms)
        if (program.takesSkillsAsText || program.rulesFiles('') != null)
          program.name,
    ]);
    stderr.writeln(
      'agents: no skills for $taught agents: ${error.message}, '
      '${error.path}',
    );
  }
  final team = RuddrServices.team = TeamService(
    agents: agents,
    worktrees: Worktrees(git: git, repositoryIn: projects.repositoryIn),
    log: (message) => stderr.writeln('team: $message'),
  );
  // Your sessions by repository, for the app's Bring in (S100): read from
  // the agents' homes, git and Orca's CLI, never written. Orca's worktrees
  // are read in the background from the start, so that Bring in never
  // waits on its CLI (S123), and so are New project's folders, so that the
  // first New project rarely waits on them (S126): once the first
  // snapshots can be served (S545), below. Bring in's list is read once it
  // looks (L594).
  final found = switch (agents.outside) {
    final outside? => RuddrServices.found = FoundAgents(
      agents: agents,
      outside: outside,
      projects: projects,
      orca: OrcaWorktrees(
        orca: thisMachine[Tool.orca],
        log: (message) => stderr.writeln('found: $message'),
      ),
    ),
    null => null,
  };
  // A coordinator's `agent found` and `agent bring` read the same list
  // (S565).
  team.found = found;
  // The coordinators' units (S79): their briefs and queues in the data
  // directory's units/, and the team's workflow in its team.yaml, beside
  // the roles; the checkout's own for a development run (README).
  // What's tidied in the data folder at rest runs beside no land and no
  // backup (S863).
  final turns = DiskTurns();
  final units = RuddrServices.units = Units(
    withSession: sessionsOf('units'),
    disk: turns,
    team: team,
    files: UnitFiles(directory: pod.serverDirectory.path),
    // A land's git, and a review's worktree's, run as yours does (S303):
    // with your login shell's PATH, so a land's commit's hooks and signing
    // find what they do in your terminal. Their three-way applies merge
    // with git's own merge alone, whatever driver yours has (S325).
    worktrees: ReviewWorktrees(
      git: git,
      repositoryIn: projects.repositoryIn,
      environment: thisMachine.toolEnvironment,
    ),
    // A land's commands at a low CPU weight (S155).
    landing: Landing(
      git: git,
      // A land by pull request's gh, as your login (S425).
      gh: thisMachine[Tool.gh],
      environment: thisMachine.toolEnvironment,
      lowered: await Landing.lowFound(
        environment: thisMachine.toolEnvironment,
      ),
      shell: loginShell,
    ),
    settings: TeamSettings(
      path: '${pod.serverDirectory.path}/team.yaml',
      log: (message) => stderr.writeln('units: $message'),
    ),
    log: (message) => stderr.writeln('units: $message'),
  );
  // The agents' asks to be woken once a land ends or an agent rests
  // (S157), a land's fired with the units' steps.
  final wakes = RuddrServices.wakes = units.wakes = Wakes(
    withSession: sessionsOf('wakes'),
    team: team,
    units: units,
    log: (message) => stderr.writeln('wakes: $message'),
  );
  // The members' tests on GitHub's machines (S679; team/p33 A), each one's
  // end a wake of its asker's; closed before the wakes it fires.
  final tries = RuddrServices.tries = Tries(
    withSession: sessionsOf('tries'),
    team: team,
    units: units,
    wakes: wakes,
    log: (message) => stderr.writeln('tries: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Tries', tries.close);
  // Each project's nightly (S473; lands-speed/p5 C): all its tests at its
  // branch's tip each night, beside the checkers, waking its coordinator.
  final nightlies = Nightlies(
    withSession: sessionsOf('nightlies'),
    units: units,
    log: (message) => stderr.writeln('nightly: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Nightlies', nightlies.close);
  // A member's Allow?s and stops, which reach its coordinator first (S55).
  final asks = MemberAsks(
    withSession: sessionsOf('member asks'),
    agents: agents,
    log: (message) => stderr.writeln('asks: $message'),
  );
  // A running Claude told a skill of Ruddr's changed since it loaded it
  // (S289): looked at at its idle moment with the relaunches, its line ahead
  // of its next work (S782), from the skills its transcript holds.
  final skillLines = agents.changedSkills = SkillLines(
    hooksDirectory: '${pod.serverDirectory.path}/hooks',
    log: (message) => stderr.writeln('skills: $message'),
  );
  // The lines your saves of a Markdown file owe its chat (S408), kept
  // until typed in at its agent's rest, as a wake's fires.
  final saves = SaveLines(
    withSession: sessionsOf('save lines'),
    agents: agents,
  );
  // A member's compaction its coordinator asked, not seen (S483).
  final notSeen = NotSeenLines(agents);
  // The routines agents set (S682), each one's time a Future Call's.
  final routines = RuddrServices.routines = Routines(
    withSession: sessionsOf('routines'),
    team: team,
    times: RoutineFutureCalls(pod, withSession: sessionsOf('routine times')),
    log: (message) => stderr.writeln('routines: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Routines', routines.close);
  // The files the chats' models read at once, at most, the decisions' and
  // the state's together (S352): one bound for the server.
  final files = filesBound();
  // In the data directory, beside the roles: the service's own folder, or
  // the checkout's for a development run (README).
  final decisions = RuddrServices.decisions = DecisionService(
    directory: pod.serverDirectory.path,
    disk: turns,
    withSession: sessionsOf('decisions'),
    team: team,
    agents: agents,
    asks: asks,
    // The units' lines, owed as your notes are (S79).
    units: units,
    // A team's review reads its units (S131).
    teamUnits: units,
    // A member's Start fresh, told to its coordinator (S101).
    freshes: FreshLines(agents),
    // A member's move to another agent, told to its coordinator (S650).
    handovers: HandoverLines(agents),
    // A message of an agent's that never went in, told to it (S766).
    notSent: NotSentLines(agents),
    // An agent's asks to be woken, once fired (S157).
    wakes: wakes,
    // Your saves of a Markdown page, told its chat (S408).
    saves: saves,
    // A member's compaction not seen, told to its coordinator (S483).
    notSeen: notSeen,
    // A member New team couldn't start, told to its coordinator (L698).
    notStarted: team.notStarted,
    // A routine's run, a message of its own (S682).
    runs: routines,
    // Your notes' images, with their chat's (S84).
    images: images,
    // A review's git runs as yours does too (S303), its worktrees' and
    // its unit's patches applied three-way.
    git: git,
    environment: thisMachine.toolEnvironment,
    // A PR's review reads it as your gh login (S115; §26).
    github: github,
    gitHubPictures: gitHubPictures,
    // A review's code, by its languages' servers, Dart's first (S116):
    // those this machine has, and the settings file's (S149).
    languages: thisMachine.languages,
    // Each review names it beside its folder (S184).
    wslDistro: wslDistro,
    // Work's read adopts a folder that became a repository (S212).
    projects: projects,
    // Each page version's pictures (S93), by this machine's Chromium, its
    // profile under the home folder; none without either.
    pictures: PagePictures(
      chromium: home == null ? null : thisMachine[Tool.chromium],
      home: home ?? '',
      system: system,
      letters: PagePictures.lettersBeside(pod.serverDirectory.path),
      readAside: readsAside.run,
      log: (message) => stderr.writeln('pages: $message'),
    ),
    // The models' reads of a decision or a page, within the server's bound.
    files: files,
    log: (message) => stderr.writeln('decisions: $message'),
  );
  // Beside the decisions.
  final state = RuddrServices.state = StateService(
    directory: pod.serverDirectory.path,
    withSession: sessionsOf('state'),
    team: team,
    // Your questions on a block, in the form its chat's agent takes them.
    agents: agents,
    // An item shows the decision it waits on while it waits; and your
    // questions go in with your notes (S893).
    decisions: decisions,
    // Each open's context and chat, as the rail's rows read them (S87),
    // set up below, before any call comes.
    rowOf: (chatId) => RuddrServices.chatList.rowOf(chatId),
    // A chat's items' newest versions, together (S1040).
    readAside: readsAside.run,
    // The agents' notes, the flags filed as notes before round 3 (S150),
    // which its start clears once (S367).
    notes: projects,
    // Your questions' images, with their chat's (S192).
    images: images,
    // The models' reads of a block, within the server's bound.
    files: files,
    log: (message) => stderr.writeln('state: $message'),
  );
  // Windows' figures from its own PowerShell, WSL's, and each vendor's
  // windows, as its program reads them (S180, part 8): Claude's from its
  // status line's label, Codex's from its rollouts, read only (§23), and
  // both from their accounts (S145), each read by its own program through
  // your login shell, as the agents launch. Who holds the memory and the
  // CPU, from this system's processes and Windows' (S143), under the
  // machine's own name.
  // Each read by the agent's own command as the machine has it now, so
  // one Ruddr added is read too, with no restart (S580).
  Map<AgentKind, List<String>> accountOf(
    List<String>? Function(AgentProgram program) flags,
  ) => adds.byAgent(
    (program, command) => switch (flags(program)) {
      final flags? => [...loginShell.exec, command, ...flags],
      null => null,
    },
  );
  final accounts = ProviderAccounts(
    reads: accountOf((program) => program.account?.flags),
    checks: accountOf((program) => program.account?.checkFlags),
    logins: accountOf((program) => program.account?.loginFlags),
    // Whether each agent's own login is in (S580; Machine.signedOut), as
    // cheaply as it allows.
    signedIns: accountOf((program) => program.account?.signedInFlags),
    // Its models on each of its subscriptions, where they say what its chats
    // can do (S534).
    models: accountOf((program) => program.models?.flags),
    // A login file's sign-out as its subscription is removed (S411), as
    // Grok's `logout`.
    logouts: accountOf((program) => program.signOutFlags),
    // A subscription's token's, read as its launch runs (S371): the
    // token's file read into its variable once your profile ran.
    tokenLogins: adds.byAgent(
      (program, command) =>
          switch ((program.account?.loginFlags, program.credentialVariable)) {
            (final flags?, final variable?) when !program.credentialIsFile =>
              (String file) => [
                ...loginShell.credential(variable),
                file,
                command,
                ...flags,
              ],
            _ => null,
          },
    ),
    credentials: CredentialFiles('${thisMachine.dataFolder}/credentials'),
    // A read on a login file shares its Main's home, and sets its login's
    // variables again once your profile ran (S572).
    homes: thisMachine.homes,
    shell: loginShell,
    log: (message) => stderr.writeln('machine: $message'),
  );
  // Claude's subscriptions besides Main (S203): each token checked once
  // as it's added, and given to the chats on it as their processes start;
  // and Grok's (S319), each a login file, signed out (S411), then gone
  // with its folder.
  final subscriptions = RuddrServices.subscriptions = Subscriptions(
    withSession: sessionsOf('subscriptions'),
    check: (token) => accounts.checkToken(tokenAgent, token),
    logins: logins,
    signOut: accounts.signOut,
    log: (message) => stderr.writeln('subscriptions: $message'),
  );
  agents.subscriptions = subscriptions;
  pod.experimental.shutdownTasks.addTask(
    'Accounts\' models',
    modelReads.followAccounts(subscriptions, read: accounts.modelsOn),
  );
  // A new subscription signed in from Ruddr (S351): its login in a
  // terminal the app shows you, launched as the chats' are (S267), kept
  // once its program reads it logged in, named by its account (S411).
  // And each agent's own login (S580; startup.md, The first minutes): its
  // program's own login in a terminal no view shows, its browser Ruddr's,
  // which keeps the address for the app to open; and which agents found
  // here are signed out, each read as cheaply as it allows.
  bool isHere(AgentKind kind) => switch (programOf(kind)) {
    final program? => adds.commandOf(program) != null,
    null => false,
  };
  final signIns = RuddrServices.signIns = SignIns(
    gateway: gateway,
    subscriptions: subscriptions,
    folders: logins,
    // Named by its account (S411, S572): Grok's `whoami`, Codex's
    // `account/read`.
    status: accounts.signedInAs,
    sizes: agents.terminalSizes,
    paths: launchPaths,
    homes: thisMachine.homes,
    own: LoginFolders('${thisMachine.dataFolder}/sign-ins'),
    opener: '${pod.serverDirectory.path}/hooks/sign-in-page.sh',
    signedIn: accounts.signedIn,
    isHere: isHere,
    onMac: thisMachine.os == MachineOs.macOS,
    log: (message) => stderr.writeln('sign-ins: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Sign-ins', signIns.close);
  // Which agents are here, and signed in, as the machine has them now: what
  // the app lists to run on, and what a role's agent that isn't here gives way
  // to (A652).
  agents.here = AgentsHere(
    has: isHere,
    signedIn: signIns.isIn,
    look: adds.look,
    gone: (kind) async => switch (programOf(kind)) {
      final program? => adds.gone(program),
      null => false,
    },
    onMac: thisMachine.os == MachineOs.macOS,
  );
  // A chat's own terminals (S378): your login shell in hc, its team's,
  // found where your profile puts it, as the chats' launches are (S267);
  // they run on in hc as the server stops.
  final terminals = RuddrServices.terminals = ChatTerminals(
    agents: agents,
    shell: launchPaths.shell,
    log: (message) => stderr.writeln('terminals: $message'),
  )..start();
  pod.experimental.shutdownTasks.addTask('Terminals', terminals.close);
  // Each project's numbers in the rail (S621), counted from what the
  // decisions, the reviews and the terminals hold.
  RuddrServices.railNumbers = RailNumbers(
    decisions: decisions,
    terminals: terminals,
    log: (message) => stderr.writeln('numbers: $message'),
  );
  // The server's shutdown ends the reads under way and removes their
  // folder, once it takes no more calls.
  pod.experimental.shutdownTasks.addTask(
    'Provider accounts',
    accounts.close,
  );
  // The calls' times that wait are written as the server stops (S155).
  pod.experimental.shutdownTasks.addTask('Call times', () async {
    loop.stop();
    Sleeps.here.close();
    return callTimes.close();
  });
  // Each subscription no chat runs on, read with no message (S223): a
  // hidden terminal on its token, in a folder of the server's own, its
  // token's file where the chats' launches leave theirs, launched as
  // theirs are (S267).
  final tokenReads = TokenReads(
    gateway: gateway,
    subscriptions: subscriptions,
    hooksDirectory: '${pod.serverDirectory.path}/hooks',
    folder: '${thisMachine.dataFolder}/reads',
    credentials: CredentialFiles('${thisMachine.dataFolder}/credentials'),
    paths: launchPaths,
    log: (message) => stderr.writeln('machine: $message'),
  );
  // The server's stop ends each read under way, its terminal removed,
  // before the agents' service stops hc's connection, which they share:
  // Serverpod runs its shutdown tasks at once, in no order.
  agents.beforeHcStops = tokenReads.close;
  final machine = RuddrServices.machine = MachineService(
    gateway: gateway,
    processes: processes,
    // Windows' figures, inside WSL alone: a plain script beside the
    // server, run by its path, or why it can't run (S270).
    loop: thisMachine.vm == 'WSL'
        ? await MachineService.defaultLoop(
            distro: wslDistro,
            folder: pod.serverDirectory.path,
            log: diskWrites.once(
              (message) => stderr.writeln('machine: $message'),
            ),
          )
        : null,
    homes: thisMachine.homes,
    accounts: accounts,
    subscriptions: subscriptions,
    tokenReads: tokenReads,
    // What ran out of each subscription, read back at its start (S219).
    limits: SubscriptionLimits(withSession: sessionsOf('subscription limits')),
    // Main's plan, as its login names it (S222).
    loginPlan: () async =>
        programOf(tokenAgent)?.loginPlanIn(environment, home),
    // What the machine's start couldn't find, as the app reads it (S137).
    missing: thisMachine.missing,
    grokGap: () => grokSdk.gap,
    host: thisMachine.host,
    // What a phone calls this PC, kept in the settings file (S448).
    named: thisMachine.name,
    settingsFile: thisMachine.settingsFile,
    os: thisMachine.system,
    vm: thisMachine.vm,
    // Its own main disk's name, and the app's process's, off WSL (S271).
    diskName: thisMachine.diskName,
    appName: thisMachine.appName,
    // The distro the Windows app starts WSL in (S250; startup.md).
    wslDistro: wslDistro,
    log: (message) => stderr.writeln('machine: $message'),
  );
  // What's added, who's signed in, and why hc's core didn't start, in
  // every reading, told at once as each changes (S580, L554).
  machine
    ..adds = adds
    ..signIns = signIns
    ..core = core;
  core.onChange = () => unawaited(machine.tellNow());
  // Once a tool is in: hc's core started, as the server's start would
  // have (S232), or the agent's version and own login read, so its models
  // are read, and its tile says whether it's signed in.
  // One you installed or removed yourself goes the same way (S864), found as
  // the app asks, and before each read of the versions.
  Future<void> readAgent(Tool tool) async {
    await versions.read();
    if (tool.agent case final kind?) await signIns.readOwn(only: [kind]);
  }

  versions.lookFirst = () => adds.look(anew: true);
  adds.onGone = readAgent;
  adds.onAdded = (tool, path) async {
    if (tool == Tool.hc) {
      try {
        await core.start();
        machine.coreAsked(true);
      } on CoreStartException catch (error) {
        stderr.writeln('hc: no core started: $error');
        machine.coreAsked(core.socket == null ? null : false);
      }
      return;
    }
    await readAgent(tool);
  };
  // The phones calls are pushed to (§24).
  final devices = RuddrServices.devices = Devices(
    withSession: sessionsOf('devices'),
  );
  // What each device counts of its frames as you scroll, kept a week in the
  // data folder (S965).
  final frameTimes = RuddrServices.frameTimes = FrameTimes(
    folder: '${thisMachine.dataFolder}/frame-times',
    withSession: sessionsOf('frame times'),
    log: diskWrites.once((message) => stderr.writeln('timing: $message')),
  )..start();
  pod.experimental.shutdownTasks.addTask('Frame times', frameTimes.close);
  final compactions = CompactionLog(withSession: sessionsOf('compactions'));
  // The lines of the Allow?s that went (S31).
  final approvalLines = ApprovalLines(
    agents: agents,
    withSession: sessionsOf('approval lines'),
    log: (message) => stderr.writeln('approvals: $message'),
  );
  // Claude's status lines as their hook sends them (S268), which label
  // their terminals only as what they show changes.
  final statusLines = RuddrServices.statusLines = StatusLines(
    labelsOf: (terminal) => gateway.terminals[terminal]?.labels,
    label: gateway.label,
    answeredAt: (terminal, transcript) =>
        RuddrServices.chatList.lastAnswerOn(terminal, transcript),
    readsBefore: (terminal) =>
        RuddrServices.chatList.readsBeforeAnswerOn(terminal),
    named: serverGateway.sessionStarts.named,
    unreadOn: agents.unreadOn,
  );
  // What it knows of a terminal goes with the terminal.
  final linesGone = statusLines.follow(gateway.changes);
  final scans = KeptScans(
    DatabaseScanKeeps(sessionsOf('transcript scans')),
    writes: ownWrites,
    log: diskWrites.once((message) => stderr.writeln('transcripts: $message')),
  );
  // What the scans read and haven't kept yet is kept as the server stops.
  // Begun in a function that's async, as each of the stop's tasks is: they're
  // begun one after another, and one that threw there would leave the rest of
  // the stop undone (S930).
  pod.experimental.shutdownTasks.addTask(
    'Transcript scans',
    () async => scans.keepNow(),
  );
  final metGoals = MetGoals(
    withSession: sessionsOf('goals met'),
    tellLine: agents.tellLine,
    log: (message) => stderr.writeln('goals: $message'),
  );
  late final DiskTroubles troubles;
  // What was said in a chat that only the server's record holds: yours that went
  // in with no line its transcript draws (S752), and its agent's last words
  // your PC's disk took none of (S749). A new kind of them goes here.
  List<ChatItem> saidLinesOf(int chatId) => [
    ...agents.sentLinesOf(chatId),
    ...RuddrServices.lastWords.linesOf(chatId),
  ];
  final transcripts = RuddrServices.transcripts = TranscriptService(
    gateway: gateway,
    withSession: sessionsOf('transcripts'),
    chatOf: agents.chat,
    addressOf: agents.addressOf,
    files: sessionFiles,
    senderChat: agents.chatAt,
    teamTarget: team.lineTarget,
    compactionLine: compactions.lineAt,
    // Its pauses' lines, its picks' (S85), its decisions' cards and lines,
    // its Allow?s that went, and its threads' lines (§21, §25, S31, S94),
    // the threads set up below, before any page is read; its Start
    // freshes' (S101); and its compactions not seen (compaction-path/p2 A).
    recordedLines: (chatId) => recordedAtOnce(
      approvals: () => approvalLines.linesOf(chatId),
      records: () => decisions.chatLinesOf(chatId),
      others: () => [
        ...agents.pauseLinesOf(chatId),
        ...agents.freshLinesOf(chatId),
        // Its moves to another agent (S650).
        ...agents.handoverLinesOf(chatId),
        ...agents.pickLinesOf(chatId),
        // Its switches' at a limit (S204).
        ...agents.switchLinesOf(chatId),
        // Your housekeeping its agent did on your ask (S358).
        ...agents.houseLinesOf(chatId),
        ...saidLinesOf(chatId),
        // Its routines, set, changed, turned off or on, or deleted (S682).
        ...routines.linesOf(chatId),
        // Its runs of tries of a lost connection or capacity (S244).
        ...agents.lostConnectionLinesOf(chatId),
        // Its moves onto a newer Claude Code or Codex (S147).
        ...agents.moveLinesOf(chatId),
        // The features its role turns off that its agent doesn't have (S631).
        ...agents.unknownFeatureLinesOf(chatId),
        // Its agent's stops that are over (S747).
        ...agents.stopLinesOf(chatId),
        // Its goals met that only its agent's own store says so of (S534).
        ...metGoals.linesOf(chatId),
        ...RuddrServices.threads.chatLinesOf(chatId),
        ...compactions.notSeenLinesOf(chatId),
        // When your PC's disk took no writes (S749).
        ...troubles.linesOf(chatId),
      ],
    ),
    saidLines: saidLinesOf,
    // The lines its usage limits' lines take the place of, whose notice of
    // its agent's after them draws nothing (S549).
    limitLines: agents.limitLinesOf,
    // And its error of a limit they stand for (S855).
    limitsStandFor: agents.limitsStandForItem,
    images: images,
    homes: thisMachine.homes,
    loginsOf: logins.of,
    // Only a message Ruddr typed shows queued as yours (S220).
    typedByRuddr: agents.typedQueued,
    // A message of yours whose line proved a send typed carries its id
    // (S307).
    withSendId: agents.sendOnce.withSendId,
    // And the line that came late for one its record drew (S752, S805).
    drawnNow: agents.sendOnce.drawnNow,
    // Each transcript's scan of the commands left running and the skills
    // held, kept as it moves, which a start reads on from (S354).
    scans: scans,
    // What each chat's transcripts told of links, kept across restarts
    // (S103).
    links: ChatLinkReader(
      directory: '${pod.serverDirectory.path}/links',
      keepAfter: TranscriptReadings.keptAfter,
      log: diskWrites.once((message) => stderr.writeln('links: $message')),
    ),
    // What each chat's transcripts told of its work, kept as its links
    // are (S130).
    work: ChatWorkReader(
      directory: '${pod.serverDirectory.path}/work',
      keepAfter: TranscriptReadings.keptAfter,
      log: diskWrites.once((message) => stderr.writeln('work: $message')),
    ),
    // What each chat's transcripts told of its requests' tokens, kept as
    // its links are (S357).
    tokens: ChatTokensReader(
      directory: '${pod.serverDirectory.path}/tokens',
      keepAfter: TranscriptReadings.keptAfter,
      log: diskWrites.once((message) => stderr.writeln('tokens: $message')),
    ),
    // What each chat's transcripts told of its goal and loop, kept as its
    // links are (S531).
    goals: ChatGoalReader(
      directory: '${pod.serverDirectory.path}/goals',
      keepAfter: TranscriptReadings.keptAfter,
      log: diskWrites.once((message) => stderr.writeln('goals: $message')),
    ),
    // What each chat's words name of GitHub's, of those a device had in front,
    // kept as its links are (S1027).
    addresses: ChatAddressReader(
      directory: '${pod.serverDirectory.path}/addresses',
      keepAfter: TranscriptReadings.keptAfter,
      log: diskWrites.once((message) => stderr.writeln('addresses: $message')),
    ),
    // Each chat's map, kept across restarts as its links are (S119).
    maps: MapKeeper(
      directory: '${pod.serverDirectory.path}/maps',
      readAside: mapsAside.run,
      log: diskWrites.once((message) => stderr.writeln('maps: $message')),
    ),
    readAside: readsAside.run,
    readPartsAside: mapsAside.run,
    readRowsAside: rowsAside.run,
    log: (message) => stderr.writeln('transcripts: $message'),
  );
  // A stop keeps what they told and isn't kept yet, and lets go of whoever
  // waits for a chat to be read (S828): the agents' own close is among them.
  pod.experimental.shutdownTasks.addTask('Transcripts', transcripts.close);
  // The agents' last words, by their own hook's call, for a turn whose record
  // your PC's disk doesn't take (S749).
  final lastWords = RuddrServices.lastWords = LastWords(
    disk: diskWrites,
    agents: agents,
    withSession: sessionsOf('last words'),
    newestOf: (chatId) async => (await transcripts.page(chatId)).items,
    log: (message) => stderr.writeln('disk: $message'),
  );
  // A chat's review reads its folders from its work (S130), which began as
  // the chat did (S1001).
  decisions
    ..chatWork = transcripts.work
    ..chatBegan = transcripts.beganAt
    // What a chat is on takes the addresses its words name (S1027), those of a
    // line that comes in at once.
    ..chatAddresses = transcripts.addresses;
  transcripts.newestItems.listen((told) {
    if (told.event.items.any(mayName)) decisions.chatNamed(told.chatId);
  });
  // `ruddr team report` reads each member's requests (S357).
  units.tokensOf = transcripts.tokens;
  // The skills a session holds, as its transcript tells (S289).
  skillLines
    ..held = transcripts.skillsHeld
    ..nameOf = transcripts.skillNameOf;
  // What a chat's agent last ran with, read at each handover (S48), and for
  // a chat paused before it kept its launch's: its resume passes it.
  agents.launchInTranscript = transcripts.launchIn;
  agents.transcriptEnd = transcripts.endOf;
  // Each launch labels its terminal with the version it runs (S147).
  agents.installedVersion = versions.installed;
  // A box's skills and commands, each agent asked headless through its own
  // CLI, as the machine runs it, and kept (S230); the talks under way end
  // as the server stops.
  final shortcutLists = agents.shortcutLists = ShortcutLists(
    programs: adds.byAgent(
      (program, command) =>
          program.shortcuts == null ? null : [...loginShell.exec, command],
    ),
    versionOf: versions.installed,
    features: features,
    log: (message) => stderr.writeln('lists: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Lists', shortcutLists.close);
  // A fresh session's transcript leaves its chat with Undo (S101), and one
  // brought in is its chat's as its row is written (S944).
  agents
    ..forgetTranscript = transcripts.forgetSession
    ..nameTranscript = (chatId, session, {required kind, required path}) =>
        transcripts.comesIn(
          chatId,
          session,
          path: path,
          agent: kind,
          at: DateTime.now().toUtc(),
        );
  // The note of a move to another agent names each agent's own transcript
  // (S650).
  agents.chatTranscripts = transcripts.transcriptsOf;
  // A restart at a limit takes Claude's queue along (S204).
  agents.letQueueGo = transcripts.letQueueGo;
  // A limit met in a thread's turn is that thread's too (S549).
  agents.threadRunning = transcripts.threadRunningIn;
  final approvals = RuddrServices.approvals = ApprovalService(
    agents: agents,
    lines: approvalLines,
    log: (message) => stderr.writeln('approvals: $message'),
  );
  // Claude's own settings, read only: when it deletes a chat's history.
  final history = HistoryExpiry(
    transcripts: transcripts,
    chatOf: agents.chat,
    home: home,
    log: (message) => stderr.writeln('history: $message'),
  );
  final chatList = RuddrServices.chatList =
      ChatList(
          agents: agents,
          transcripts: transcripts,
          settings: settings,
          // Each row's headline, from its chat's state.
          state: state,
          asks: asks,
          titles: titles,
          // Each row's read, kept as it changes, which a start serves at once
          // (S301).
          reads: DatabaseRowReads(sessionsOf('row reads')),
          writes: ownWrites,
          log: diskWrites.once((message) => stderr.writeln('chats: $message')),
        )
        ..routines = routines
        ..lastWords = lastWords
        ..writesStay = () => wayBack?.settled;
  // What you look at is read before what nobody asked for (S945).
  firstReadApart = () => chatList.transcriptsShown;
  // Told at once as each changes, in the machine's reading and in the agents
  // each device lists to run on (A652).
  void agentsMoved() {
    unawaited(machine.tellNow());
    chatList.agentsHereMoved();
  }

  adds.onChange = agentsMoved;
  signIns.onChange = agentsMoved;
  // What the rows read and haven't kept yet is kept as the server stops.
  pod.experimental.shutdownTasks.addTask(
    'Chat rows',
    () async => chatList.keepNow(),
  );
  // An agent's message to another names its chat as the list does (S684).
  agents.shownName = chatList.shownNameOf;
  // A project's kept list sends its pages beside its artifacts (S173),
  // in the way its watch takes them, each read apart (S545).
  chatList.artifacts
    ..pages = decisions.projectPages
    ..wholePages = decisions.wholeProjectPages;
  // Each row names the threads where its agent answered you (S356), as
  // the decisions' start tells them, then as they move.
  chatList.followAnswers(decisions);
  // Each member's row names the unit it's on, as the units' steps move it
  // (A480).
  chatList.followUnits(units);
  // Each chat's row names the issues started in it (S579).
  chatList.issuesOf = decisions.reviews.issuesOfChat;
  chatList.givenOf = decisions.reviews.givenTo;
  decisions.chatIssuesMoved = chatList.issuesMoved;
  // An issue's reply an agent drafted names its chat (S591).
  decisions.chatName = chatList.shownNameOf;
  // The cards of the PRs in the chats the devices show are kept up from GitHub
  // (S1022).
  decisions.chatsShown = () => chatList.startReads.shown;
  chatList.startReads.showed = decisions.chatShown;
  // Every chat but an archived one keeps its current turn (S151): as the
  // server starts, each one's and its map are built in the background, for
  // its model (S154).
  final warming = ChatWarming(
    list: chatList,
    transcripts: transcripts,
    log: (message) => stderr.writeln('chats: $message'),
  );
  transcripts.keepsNewest = warming.isKept;
  // The names its lines hold that no reader knows, as its hooks' (S848).
  transcripts.onUnread = agents.metUnread;
  transcripts.wakesSince = wakes.askedSince;
  // A listed chat's turn keeps the history above it that fills the
  // devices' largest view, but a member's (A170), each form's last view
  // kept while none of it is connected (S614) and across a restart. A view
  // that moved lets go of no turn: each is told again for it, at the
  // warming's pace, to the devices that hold less or more of it, and only
  // a fill read for a view that needs less is read again, behind it (S521).
  final views = ChatViews(
    path: '${pod.serverDirectory.path}/views.json',
    log: diskWrites.once((message) => stderr.writeln('chats: $message')),
  );
  transcripts
    ..fillsAbove = warming.fills
    ..fillView = (() => views.view);
  views.moved.listen((_) => transcripts.fillsMoved());
  // Beside the decisions; the rows' tails tell their lines.
  final threads = RuddrServices.threads = ThreadService(
    directory: pod.serverDirectory.path,
    withSession: sessionsOf('threads'),
    agents: agents,
    transcripts: transcripts,
    team: team,
    list: chatList,
    log: (message) => stderr.writeln('threads: $message'),
  );
  // What was said in each chat, kept apart as it's said (S836), so that a
  // Find looks through every chat at once.
  final words = KeptWords(
    folder: '${pod.serverDirectory.path}/words',
    transcripts: transcripts,
    threads: threads,
    log: diskWrites.once((message) => stderr.writeln('words: $message')),
  );
  pod.experimental.shutdownTasks.addTask('Words', words.close);
  // What was said in a chat, found by its words, with its decisions, pages,
  // issues and threads by their names (S758), and in every one (S836).
  final finds = RuddrServices.finds = ChatFinds(
    transcripts: transcripts,
    kept: words,
    threads: threads,
    list: chatList,
    nameOf: (card) => card.kind == ChatItemKind.threadLine
        ? threads.nameOf(card)
        : decisions.cardNameOf(card),
    log: (message) => stderr.writeln('find: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Finds', finds.close);
  // What was said in each chat, a file for the agent that takes it over
  // (S649), beside the decisions, read through the chats' and their
  // threads' pages.
  final said = RuddrServices.said = SaidFiles(
    directory: '${pod.serverDirectory.path}/said',
    transcripts: transcripts,
    threadsOf: threads.threadsOf,
    threadPage: threads.page,
    threadsRead: () => threads.ready,
    log: (message) => stderr.writeln('said: $message'),
  );
  // A move to another agent tells its next agent where to read what was
  // said, and one going back where what it missed starts (S656).
  agents.said = said.write;
  agents.transcriptGoesOn = transcripts.goesOn;
  agents.nameWriter = transcripts.nameWriter;
  // Files reads the projects' repositories as they stand, with the git
  // this machine found (S137), in the decisions' languages, who works where
  // from the chats' work, and its notes on lines are threads (S132). Its
  // files name the WSL distro they live in (S141).
  // The git Files and the disk's walk list a project's worktrees with.
  final reviewGit = ReviewGit(git: git);
  RuddrServices.files = FilesService(
    projects: projects,
    agents: agents,
    threads: threads,
    languages: decisions.languages,
    // The reviews' language servers, one pool (S161).
    servers: decisions.servers,
    chatWork: transcripts.work,
    wslDistro: wslDistro,
    // A file's blame names the units that landed its lines (S199).
    teamUnits: units,
    // Find in a review's code, by its folder's key (S209).
    reviewFolder: decisions.reviews.codeFolderOf,
    // Your saves of a Markdown file, told the chat working there (S408).
    saves: saves,
    git: reviewGit,
    log: (message) => stderr.writeln('files: $message'),
  );
  // What the agents' processes and the server's run for, as Machine's
  // parts name it (S163): a member's unit in hand, a land's runs, and the
  // language servers, Files' and the reviews' one pool, with the reviews
  // each serves.
  machine.isAgentOf = agents.isAgentOf;
  machine.known = () => MachineKnown(
    unitOf: units.inHandOf,
    lands: units.landRuns,
    languageServers: decisions.servers.running,
    reviews: decisions.reviews.languageServers,
  );
  // Each chat's goal and loop (S531), from its transcripts, read again as
  // its tail reads on.
  final chatGoals = ChatGoals(
    read: transcripts.goals,
    // One its agent's own store tells, as it changes there, read off this
    // loop (S868); and each met that only that store says so of (S534).
    heldAt: (chatIds) => agents.goalsHeldAt(chatIds, aside: readsAside.run),
    met: metGoals,
    log: (message) => stderr.writeln('goals: $message'),
  )..follow(chatList.tailEvents);
  // How a pause finds the goal of an agent with no store that tells it (S787).
  agents.goalOf = (chatId) => chatGoals.standOf(chatId)?.goal;
  agents.goalWasRead = (chatId) => chatGoals.standOf(chatId) != null;
  agents.goalRead = chatGoals.readNow;
  agents.goalReading = chatGoals.reading;
  chatGoals.moved.listen(agents.goalMoved);
  // Every listed chat as it stands, one stream per device (S154), built
  // from the stores above, what moves followed once for every device.
  final chatModels = RuddrServices.chatModels = ChatModels(
    agents: agents,
    list: chatList,
    transcripts: transcripts,
    decisions: decisions,
    threads: threads,
    state: state,
    history: history,
    approvalLines: approvalLines,
    views: views,
    // Each model a device's stream builds keeps its time among the calls'
    // (S342).
    times: callTimes,
    goals: chatGoals,
    // Kept with the server's data, so that a device that comes back after a
    // restart reads only the chats that changed (S819).
    marksKey: await MarkMaker.keyAt(
      thisMachine.dataFolder,
      log: (message) => stderr.writeln('chats: $message'),
    ),
    log: (message) => stderr.writeln('chats: $message'),
  );
  RuddrServices.chats = ChatStreams(
    agents: agents,
    models: chatModels,
    transcripts: transcripts,
    history: history,
    list: chatList,
    decisions: decisions,
    threads: threads,
    approvalLines: approvalLines,
    // An artifact pictured as a page's version is, by the same browser,
    // kept beside the pages (S113).
    pictures: decisions.pictures,
    artifactPictures: '${pod.serverDirectory.path}/artifacts',
    log: (message) => stderr.writeln('chats: $message'),
  );
  // Where a chat's subagents are, their runs, and what its commands printed,
  // as you look at them (S976).
  final background = RuddrServices.background = BackgroundViews(
    agents: agents,
    list: chatList,
    transcripts: transcripts,
    log: (message) => stderr.writeln('background: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Background', background.close);
  final compactor = RuddrServices.compactor = Compactor(
    agents: agents,
    transcripts: transcripts,
    list: chatList,
    log: compactions,
    logLine: (message) => stderr.writeln('compaction: $message'),
  );
  // A coordinator compacts its member through the team (S165, S175).
  team.compactor = compactor;
  // This machine's Ruddr account (S418; payments.md, Signing in and the
  // plan): its sign-in through your browser, and what the account holds, as
  // Ruddr's cloud says it (S576), read back as the server starts. The desk is
  // never gated by it (go-to-market/p1 A); Anywhere's endpoint follows it
  // (S479).
  final account = RuddrServices.account = CloudAccount(
    client: cloud.Client(thisMachine.cloud),
    folder: '${thisMachine.dataFolder}/account',
    machineId: MachineId(
      os: thisMachine.os,
      vm: thisMachine.vm,
      log: (message) => stderr.writeln('account: $message'),
    ).read,
    name: thisMachine.host ?? 'Ruddr',
    log: (message) => stderr.writeln('account: $message'),
  );
  await account.start();
  pod.experimental.shutdownTasks.addTask('Account', account.close);
  // An agent's answer you report to Ruddr's makers (S581; feedback.md, How
  // it travels): on the account's client, with no credential, signed in or
  // not, and Ruddr's version as this build names it.
  RuddrServices.feedback = AnswerReports(
    client: account.client,
    version: RuddrServices.changes.version,
    sendOnce: agents.sendOnce,
    log: (message) => stderr.writeln('feedback: $message'),
  );
  // Those ruddr.sh keeps, for an admin's own `ruddr feedback` (S652).
  RuddrServices.reportedAnswers = ReportedAnswers(
    account: account,
    folder: '${thisMachine.dataFolder}/feedback',
    log: (message) => stderr.writeln('feedback: $message'),
  );
  // Whether Ruddr asks you for a star on GitHub (S642; stars.md), and the
  // star, which goes as your gh login; your answer stays in the data folder.
  final star = RuddrServices.star = StarAsks(
    github: github,
    path: '${thisMachine.dataFolder}/${StarAsks.fileName}',
    withSession: sessionsOf('star asks'),
    log: (message) => stderr.writeln('star: $message'),
  );
  await star.start(
    yours: StarAsks.yoursOf(
      agents: agents,
      decisions: decisions,
      approvals: approvals,
    ),
  );
  pod.experimental.shutdownTasks.addTask('Star', star.stop);
  // What needs you, told once per item where you are (§24): pushed through
  // Anywhere's relay alone while this machine is signed in, sealed to the
  // phone's key (S449), and told gone to the phones it reached once it no
  // longer waits (S112).
  final fcm = FcmSender(
    devices: devices,
    relay: account.push,
    log: (message) => stderr.writeln('calls: $message'),
  );
  // Each push that couldn't leave goes again, the disk's as a call's (S894).
  final sender = PushSender(push: fcm.push, gone: fcm.gone);
  // The apps that answer as you, each by its own token (S269).
  final pairing = RuddrServices.pairing = Pairing(
    withSession: sessionsOf('pairing'),
    log: (message) => stderr.writeln('pairing: $message'),
  )..machineName = (() => machine.name ?? 'Ruddr');
  pairing.unpaired.listen((_) => views.unpaired());
  // The key of the server's Anywhere endpoint (S477; anywhere.md, How the
  // two meet), made once in the data folder: its EndpointId goes in each
  // pairing's QR and each claim's answer.
  final endpointKey = await EndpointKey.inFolder(
    thisMachine.dataFolder,
    log: (message) => stderr.writeln('anywhere: $message'),
  );
  pairing.endpointId = endpointKey?.id;
  // As the server stops, each app here is kept as last here then (S574).
  pod.experimental.shutdownTasks.addTask('Pairing', pairing.close);
  final calls = RuddrServices.calls = CallService(
    withSession: sessionsOf('calls'),
    agents: agents,
    list: chatList,
    decisions: decisions,
    transcripts: transcripts,
    projects: projects,
    asks: asks,
    threads: threads,
    sender: sender,
    phonesOf: devices.ofApp,
    log: (message) => stderr.writeln('calls: $message'),
  );
  // A push that couldn't leave by then is the next start's (S834), which a
  // cloud that says nothing never holds the stop for. The calls close
  // whatever became of the pushes' close (S930).
  pod.experimental.shutdownTasks.addTask('Calls', () async {
    sender.close();
    return fcm
        .close()
        .whenComplete(calls.close)
        .timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        );
  });
  // Whether this computer is kept awake while your agents work, by the pick in
  // the settings file (S892; machine.md, Awake while your agents work). Inside
  // Windows its own app holds it; a Mac or a Linux machine the server does
  // itself, the installed one alone, as a development run stands beside it.
  final awakeReads = AwakeReads(
    agents: agents,
    list: chatList,
    decisions: decisions,
    landsFor: () => units.landsFor,
    wakeAt: wakes.timeOf,
    loopAt: (chatId) => chatGoals.standOf(chatId)?.loop?.nextAt,
  );
  void awakeLog(String message) => stderr.writeln('awake: $message');
  late final Awake awake;
  awake = RuddrServices.awake = Awake(
    facts: awakeReads.facts,
    holder: switch (thisMachine) {
      ThisMachine(vm: 'WSL') => AppHolder(),
      _ when !installed => const NoHolder(),
      ThisMachine(os: MachineOs.macOS) => MacHolder(log: awakeLog),
      ThisMachine(os: MachineOs.linux) => LinuxHolder(
        goesToSleep: () => awake.goesToSleep(),
        woke: () => awake.wokeUp(),
        log: awakeLog,
      ),
    },
    tell: machine.tellAwake,
    sleeps: machine.sleeps,
    woke: machine.woke,
    push: (at) => fcm.asleep(
      at: at,
      name: machine.name ?? 'Ruddr',
      pc: endpointKey?.id,
    ),
    pick: thisMachine.awake,
    settingsFile: thisMachine.settingsFile,
    log: awakeLog,
  );
  machine.awake = () => awake.now;
  awakeReads.follow(awake.moved);
  units.onLands = awake.moved;
  wakes.onTimes = awake.moved;
  chatGoals.moved.listen((_) => awake.moved());
  // What it holds goes with the server, killed too: this lets go no later.
  pod.experimental.shutdownTasks.addTask(
    'Awake',
    () => awakeReads
        .close()
        .then((_) => awake.close())
        .timeout(const Duration(seconds: 2), onTimeout: () {}),
  );
  // What's wrong with your PC's disk, told on the machine's stream, by one
  // call to your phone, and in each chat something was lost in (S749). What
  // a server that starts meanwhile goes on from is noted off that disk: on
  // Windows' beside it, or in the system's memory.
  troubles = DiskTroubles(
    disk: diskWrites,
    lastWords: lastWords,
    agents: agents,
    withSession: sessionsOf('disk'),
    note: DiskNote(
      dataFolder: thisMachine.dataFolder,
      folders: () async => [
        if (wslDistro != null)
          if (await WslDistro.localAppData() case final windows?)
            '$windows/ruddr',
        ?environment['XDG_RUNTIME_DIR'],
      ],
      log: (message) => stderr.writeln('disk: $message'),
    ),
    sender: sender,
    log: (message) => stderr.writeln('disk: $message'),
  );
  machine.troubles = troubles;
  troubles.moves.listen((_) => machine.tellDisk());
  pod.experimental.shutdownTasks.addTask(
    'Disk troubles',
    () => lastWords.close().whenComplete(troubles.close),
  );
  RuddrServices.pulls = QueuePulls(
    agents: agents,
    transcripts: transcripts,
    log: (message) => stderr.writeln('pulls: $message'),
  );
  RuddrServices.memberAnswers = MemberAnswers(
    withSession: sessionsOf('member answers'),
    team: team,
    agents: agents,
    approvals: approvals,
    list: chatList,
    asks: asks,
    log: (message) => stderr.writeln('asks: $message'),
  );
  final pauses = RuddrServices.pauses = Pauses(
    agents: agents,
    list: chatList,
    compactor: compactor,
    team: team,
    // The machine's restart lifts a Pause all that stands (S700).
    restart: lateStart,
    logLine: (message) => stderr.writeln('pause: $message'),
  );
  // Pause all stops every language server, and none starts until its hold
  // ends: Resume all, or the last chat it held resuming on its own (S161).
  pauses.allMoves.listen(
    (held) => held
        ? unawaited(decisions.servers.pauseAll())
        : decisions.servers.resumeAll(),
  );
  // An agent whose turn ended short resumes on its own (S146): a lost
  // connection, capacity, a usage limit by the reset the Providers panel
  // reads, or a login, whose check is the decisions' and whose files say
  // when it works again.
  final autoResume = RuddrServices.autoResume = AutoResume(
    agents: agents,
    list: chatList,
    decisions: decisions,
    loginFiles: {
      for (final program in agentPrograms)
        if (thisMachine.homes[program.kind] case final home?)
          program.kind: ?program.loginFileIn(home),
    },
    // Each login's status, where its program reads it (S318, S371): at a
    // login's stop, ahead of any, and as its file changes.
    loginStatus: accounts.loginStatus,
    // A chat a usage limit stops goes on with another of its agent's
    // subscriptions that has room (S204, S319), or where it runs once its
    // window reads room again, Reset now's included (S394, S539): every
    // agent's, Main's alone for one that takes none (S640), its reset as
    // its agent named it, else as its windows read it.
    rooms: machine,
    // The time the machine was off isn't time a lost connection was tried
    // (S866).
    restart: lateStart,
    log: (message) => stderr.writeln('resume: $message'),
  );
  // The account of an agent a usage limit holds is read on the machine's
  // timer, its chat's process gone or not, so its window read back ends
  // the wait (S539).
  machine.holdsLimit = autoResume.holdsLimit;
  // The server's own question of a subscription's plan (S222): it takes
  // the machine's readings from its start, and asks once the chats are read.
  final planQuestions = RuddrServices.planQuestions = PlanQuestions(
    subscriptions: subscriptions,
    decisions: decisions,
    reads: machine.subscriptionReads,
    askIn: (chatId) => agents.chat(chatId)?.coordinatorChatId ?? chatId,
    log: (message) => stderr.writeln('plans: $message'),
  );
  // Where a project whose folder you moved could point (S837): among the
  // folders New project offers.
  final places = RuddrServices.places = ProjectPlaces(
    projects: projects,
    folders: () async => await found?.folders() ?? const [],
  );
  projects.placeOf = places.find;
  // A project's rename (S129): its folder, what its agents keep by its
  // path, and its agents with it.
  RuddrServices.renames = ProjectRenames(
    places: places,
    projects: projects,
    agents: agents,
    pauses: pauses,
    keeps: keeps,
    // The team's settings name each project's land by its name (S80).
    teamSettings: units.settings.path,
    // Files' notes on lines move with their folder (S132).
    threads: threads,
    // So do the folders the pages' files are in (S845).
    pages: decisions.pages,
    git: git,
    // Files' reads of the project's folder are dropped as it moves, and
    // read again there (S185).
    folderMoved: RuddrServices.files.moved,
    log: (message) => stderr.writeln('projects: $message'),
  );
  // What you're writing in every box but a chat's own and an issue's, and
  // all the boxes' pictures, each gone once nothing has held it for a day
  // (S748).
  final drafts = RuddrServices.drafts = PlaceDrafts(
    withSession: sessionsOf('drafts'),
    agents: agents,
    chatOfThread: threads.chatOf,
    issuePictures: decisions.reviews.issuePictures,
    images: images,
    log: (message) => stderr.writeln('drafts: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Drafts', drafts.close);
  // Delete: each service forgets the chat (S101).
  RuddrServices.deletes = ChatDeletes(
    agents: agents,
    list: chatList,
    transcripts: transcripts,
    threads: threads,
    state: state,
    units: units,
    asks: asks,
    wakes: wakes,
    saves: saves,
    said: said,
    words: words,
    routines: routines,
    drafts: drafts,
    lastWords: lastWords,
    metGoals: metGoals,
    decisions: decisions,
  );
  // A project put away with its chats, and forgotten with all it kept (S837).
  final archives = RuddrServices.archives = ProjectArchives(
    projects: projects,
    agents: agents,
    pauses: pauses,
    log: (message) => stderr.writeln('projects: $message'),
  );
  pod.experimental.shutdownTasks.addTask('Project archives', archives.close);
  final projectDeletes = RuddrServices.projectDeletes = ProjectDeletes(
    projects: projects,
    agents: agents,
    chats: RuddrServices.deletes,
    decisions: decisions,
    drafts: drafts,
    forgotten: () => unawaited(found?.readFolders()),
    log: (message) => stderr.writeln('projects: $message'),
  );
  // Undo of New reviewer deletes the chat it started (S567).
  decisions.deleteChat = RuddrServices.deletes.delete;
  // Your housekeeping, done by an agent on your ask (S358): the app's own
  // Rename, Archive, Delete, New project, Colour and notes, from its token.
  RuddrServices.housekeeping = Housekeeping(
    team: team,
    agents: agents,
    pauses: pauses,
    deletes: RuddrServices.deletes,
    list: chatList,
    projects: projects,
    renames: RuddrServices.renames,
    archives: archives,
    projectDeletes: projectDeletes,
    // A member's rename renames its units (S525).
    units: units,
    log: (message) => stderr.writeln('housekeeping: $message'),
  );
  // Each agent launched before the launch now follows it with its next work
  // (§8.6, S782), and so does one whose role's file changed what it leaves
  // out, on Claude or Codex (S121, S124).
  final relaunches = Relaunches(
    agents: agents,
    compactor: compactor,
    rolesWritten: roles.written,
    skills: skillLines,
    logLine: (message) => stderr.writeln('relaunch: $message'),
  );
  // An agent on an older Claude Code or Codex than the one installed
  // moves onto it with its next work (S782), or at its rest for Update all
  // now, those a minute apart (S147).
  final versionMoves = RuddrServices.versionMoves = VersionMoves(
    agents: agents,
    versions: versions,
    log: (message) => stderr.writeln('versions: $message'),
  );
  // Your picks of what an agent runs on, typed into its session (S85).
  final picks = RuddrServices.picks = Picks(
    agents: agents,
    compactor: compactor,
    logLine: (message) => stderr.writeln('pick: $message'),
  );
  // A coordinator's picks for its members go through the same (L213).
  team.picks = picks;
  // A unit's member rests, compacts and has its context by the compactor's
  // reading, and its item is the coordinator's state's (S79); a parked
  // one's release reads its ruling from the decisions (L205), and a land
  // reads a page's settled decisions to tell once its units have all
  // landed (S373).
  units
    ..pageOf = decisions.pages.settledOf
    ..compactor = compactor
    ..state = state
    ..rulingOf = decisions.ruling;
  // The settled rules as rows (S372): a brief's Builds: line names them, a
  // land marks them, and the coordinator hears of those left open or found
  // gaps, its wakes the units'; their clocks start at their decisions'
  // settles.
  final rows = RuddrServices.rows = units.rows = RuleRows(
    withSession: sessionsOf('rules'),
    team: team,
    wake: units.wakeWith,
    decisionIn: decisions.decisionIn,
    decisions: decisions.rowChanges,
    log: (message) => stderr.writeln('rows: $message'),
  );
  projectDeletes.rules = rows;
  // Its timer and its follow of the decisions end with the server.
  pod.experimental.shutdownTasks.addTask('Rows', rows.close);
  // A note an agent left names its chat as the rail does (S150).
  projects
    ..chatName = chatList.shownNameOf
    ..sendOnce = agents.sendOnce;
  // A planned stop says so (S301; startup.md): each machine watch hears
  // the server is restarting before the stop closes the streams.
  // Then nothing more is read (S828): what waits for a read is told so at once,
  // before Serverpod waits for the calls under way, some of them such reads;
  // and so is a call that waits for the update to be done (S871), or for the
  // chats to be read (S901). What Ruddr reads by itself, as what was said in
  // each chat, ends with them (S983).
  pod.beforeShutdown = () async {
    try {
      await machine.restarting();
    } finally {
      stderr.writeln('server: it stops, and its reads under way end here');
      wayBack?.close();
      agents.stopLoading();
      transcripts.stopReading();
      stopReadsApart();
      unawaited(words.close());
      unawaited(finds.close());
      await Future.wait([
        warming.close(),
        readsAside.close(),
        mapsAside.close(),
        rowsAside.close(),
        sessionsAside.close(),
      ]);
    }
  };
  // What stands in memory alone is written as the stop begins, and a launch hc
  // has by then is waited for, whose answer nothing tells again (S983): each
  // again, or on its own, as the services close.
  pod.drains = () => Future.wait([
    agents.launchesAnswered,
    chatList.keepNow(),
    scans.keepNow(),
    ?outside?.keepNow(),
  ]);
  // A Mac app newer than the server it carries asks it, once as it starts,
  // to restart from the app's binary (S309): a planned stop, then an end
  // its LaunchAgent starts again.
  final appRestart = RuddrServices.appRestart = AppRestart(
    carried: carried,
    stop: () {
      inTime?.ends(AppRestart.exitCode);
      return pod.shutdown(exitProcess: false);
    },
    // Its stop flushed the log, or was past its time (S983).
    exit: (code) async => exit(code),
  );
  // So does a server that opened its database while your PC's disk could
  // only be read, once it's back (S749).
  diskWrites.restart = appRestart.now;
  // The app it goes with takes it along: the Mac app it came in, gone to the
  // Trash (A539), or the one on Windows or Linux that put it in, by the name
  // its unit keeps (A554). Once it's been gone a minute, its agents end, and
  // it stops for good, unless the app is back by then.
  final gone = carried && Platform.isMacOS
      ? AppGone.of(Platform.resolvedExecutable)
      : installed
      ? AppGone.named(
          environment[AppGone.variable],
          onWsl: wslDistro != null,
          dataFolder: thisMachine.dataFolder,
        )
      : null;
  if (gone != null) {
    Future<void> leave() async {
      void say(String message) => stderr.writeln('app: $message');
      say('Ruddr is gone from this computer, ${gone.app}: its server stops');
      final left = await leaveWithApp(
        stopAgents: pauses.stopAll,
        isBack: gone.isBack,
        leaveAgents: () => leaveAgentHomes(thisMachine.homes, say),
        cli: CarriedServer.cliIn(environment['HOME'] ?? ''),
        endsInTime: (within) =>
            inTime?.ends(AppRestart.exitCode, within: within),
        stop: () => pod.shutdown(exitProcess: false),
        forgetBoot: lateStart.forget,
        letGo: () => carried
            ? bootOut(CarriedServer.job, userId: system.userId!)
            : uninstallService(
                thisMachine.dataFolder,
                environment: environment,
              ),
        log: say,
      );
      if (!left) return gone.watch(leave);
      await stdout.flush();
      await stderr.flush();
      exit(0);
    }

    gone.watch(leave);
    pod.experimental.shutdownTasks.addTask('App', () async => gone.close());
  }
  // Your account's key on this computer (S956), before anything can ask for
  // it: an app that finds the server finds it too.
  if (installed) {
    RuddrServices.hereKey = await HereKey.make(
      thisMachine.dataFolder,
      log: (message) => stderr.writeln('pairing: $message'),
    );
  }
  await _serve(pod);
  // From here Serverpod hears a signal, and has it wait for its stop: before,
  // one ends the process as it comes.
  inTime = await EndsInTime.start();
  // Serverpod says that a migration failed, and serves on the data of the
  // version before: this server ends instead, that data as it was (S814).
  if (wayBack != null && await wayBack.migrates()) {
    try {
      await pod
          .shutdown(exitProcess: false)
          .timeout(const Duration(seconds: 10));
    } on Object catch (error) {
      stderr.writeln('update: its shutdown failed: $error');
    }
    try {
      await wayBack.putBack();
    } on FileSystemException catch (error) {
      stderr.writeln('update: the copy of your data isn\'t back: $error');
    }
    await _cantStart(
      wayBack,
      'your data couldn\'t be brought to this version'
      // Else its install says so.
      '${wayBack.installing ? '' : ', and stays as it was'}',
    );
  }
  // Before anything deletes a row: a number that only that row, or one that
  // names it, tells was given, as after an update, is counted while it's there
  // (S978). A disk that takes no writes stops no start.
  try {
    await withSession(NumberedRows.hold);
  } on Object catch (error) {
    stderr.writeln('numbers: $error');
  }
  await _writePort(thisMachine.dataFolder, pod.server.port);
  // What's asked of a token before any endpoint hears its call.
  Future<bool> isPaired(String token) async =>
      await sessionsOf('tokens')(
        (session) => pairing.authenticate(session, token),
      ) !=
      null;
  // A localhost link opens on the phone through Ruddr (S375; SPEC §14):
  // the proxy its web view sends localhost requests to, on 127.0.0.1,
  // which Tailscale forwards as raw TCP once you set it. Only a paired
  // app's token gets through, as for a call in your voice.
  if (thisMachine.proxyPort case final port?) {
    final proxy = LocalProxy(
      apiPort: pod.server.port,
      isPaired: isPaired,
      log: (message) => stderr.writeln('proxy: $message'),
    );
    machine.proxyAt(await proxy.start(port));
    pod.experimental.shutdownTasks.addTask('Proxy', proxy.close);
  }
  // A phone on your Wi-Fi reaches the server through its own listener
  // (S448; SPEC §14): https on 127.0.0.1, which Ruddr's Windows app
  // forwards your Wi-Fi to, and outside WSL on your network itself (S573),
  // its certificate made once in the data folder and pinned by the key a
  // pairing's QR carries.
  if (thisMachine.wifiPort case final port?) {
    await _listenOnWifi(pod, thisMachine, pairing, port, isPaired);
  }
  // Anywhere reaches the server through its own endpoint (S479;
  // anywhere.md, How the two meet), on its key, while the machine is
  // signed in: each stream passed on to the Wi-Fi listener, where a phone
  // on your Wi-Fi arrives too; so only where that listener runs.
  if ((RuddrServices.wifi, endpointKey) case (final wifi?, final key?)) {
    final anywhere = AnywhereEndpoint(
      key: key,
      wifiPort: wifi.port,
      admits: pairing.admitsOnAnywhere,
      library:
          environment[AnywhereEndpoint.libraryVariable] ??
          AnywhereEndpoint.libraryBeside(Platform.resolvedExecutable),
      relays: AnywhereEndpoint.relaysIn(environment),
      log: (message) => stderr.writeln('anywhere: $message'),
    )..follow(account.watch());
    pod.experimental.shutdownTasks.addTask('Anywhere', anywhere.close);
    // Each claim's answer names where it stands (S610), which a phone
    // dials first from another network.
    pairing.anywhereAt = () => anywhere.standsAt;
    // What ruddr.sh keeps of this machine for Anywhere (S480; anywhere.md,
    // What ruddr.sh does): its keys at each sign-in, as it starts signed
    // in, and at each claim and reset, the endpoint dialing its relays
    // once ruddr.sh took them; its home relay as the endpoint takes
    // another; and a ticket with each code's QR while its plan holds.
    final record =
        AnywhereRecord(
            account: account,
            server: key.id,
            phones: pairing.phoneEndpointIds,
            keysTaken: anywhere.keysTaken,
            log: (message) => stderr.writeln('anywhere: $message'),
          )
          ..follow(
            accountWatch: account.watch(),
            pairings: pairing.pairingsMoved,
          )
          ..followRelays(anywhere.homeRelays);
    pairing.ticket = account.sendPairingTicket;
    pod.experimental.shutdownTasks.addTask('Anywhere\'s record', record.close);
  }
  // Serverpod's own log tells each call of 100 ms or more, with where its
  // time went (S155; timeCalls).
  await pod.updateRuntimeSettings(_slowFrom100ms(pod.runtimeSettings));
  pod.experimental.shutdownTasks.addTask(
    'Session starts',
    serverGateway.close,
  );
  // The transcripts the server writes itself, for an agent that writes
  // none of its own as lines, following what it keeps of its session, as
  // Grok's store (S317; grok/p2 B).
  final mirrors = TranscriptMirrors(
    gateway: gateway,
    folder: '${thisMachine.dataFolder}/transcripts',
    homes: thisMachine.homes,
    readAside: readsAside.run,
    log: diskWrites.once((message) => stderr.writeln('mirrors: $message')),
  )..start();
  pod.experimental.shutdownTasks.addTask('Mirrors', mirrors.close);
  // What a transcript of theirs couldn't take is written once it can (S749).
  mirrors.keepsNothing = () => diskWrites.stop != null;
  diskWrites.moves.listen((_) {
    if (diskWrites.stop == null) mirrors.writeAgain();
  });
  agents.readMirror = mirrors.readNow;
  agents.mirrorCaughtUp = mirrors.caughtUp;
  agents.mirrorComingIn = mirrors.comingIn;
  chatList.catchUp = mirrors.catchUp;
  // What Grok's chats missed while Cursor's SDK was away (S575).
  grokSdk.came.listen((_) => untilReadsOver(chatList.readMirrored()));
  pod.experimental.shutdownTasks.addTask('Status lines', linesGone.cancel);
  transcripts.start();
  approvals.start();
  // The decisions' and pages' folders, most of what the services below read
  // before hc is asked, read beside them (S723).
  unawaited(decisions.readAhead());
  // Before the gateway starts, so its first snapshot settles the Allow?s
  // that went while the server was down.
  await approvalLines.start();
  // Before the gateway starts (S545): the records' stores write the log
  // against the rows it holds, which its start reads anew, so a move of
  // hc's first snapshot's recovery before it would write against none.
  await compactions.start();
  // Before the chats load: one from before projects gets its own then.
  await projects.start();
  projects.leftFolders.listen(roles.letGo);
  pod.experimental.shutdownTasks.addTask('Projects', projects.close);
  // What each of the rest keeps is read beside the others', and in order only
  // where one reads another's (S840). All before the gateway connects: hc's
  // first snapshot tells the agents ready to type what they're owed, which
  // isn't told again (S545), and its labels count.
  await [
    asks.start(),
    wakes.start(),
    tries.start(),
    saves.start(),
    routines.start(),
    metGoals.start(),
    () async {
      // Before the units and the decisions, which give their lines: a unit's
      // item a stop left is whole first (S79), and your questions are read
      // before the decisions type them (S893).
      await state.start();
      // Before the decisions, which give its lines.
      await units.start();
      await decisions.start();
      // Once the decisions are read, whose settles start the rows' clocks.
      await rows.start();
    }(),
    () async {
      // Before the machine and the agents, which read them.
      await subscriptions.start();
      // A sign-in a stop left unfinished leaves no file behind (S351): once
      // the subscriptions are read.
      await signIns.sweep();
      // Which agents found here are signed out (S580), read in the background.
      unawaited(signIns.readOwn());
      // A new chat starts on its agent's subscription with room (S203, S319;
      // p1 A).
      agents.startsOn = machine.startsOn;
      // A chat moves only to an agent that's signed in (S738).
      agents.loginStatus = accounts.loginStatus;
      // Ruddr types nothing of its own into a chat on one out of room (S219).
      agents.rooms = machine;
      await machine.start();
    }(),
  ].wait;
  // Where the disk goes, by project (S144): each project's folders, what
  // its agents keep by them, Ruddr's own data and the rest, measured every
  // hour in the background, and when Disk opens on an old reading.
  final disk = RuddrServices.disk = DiskService(
    projects: () async => [
      for (final project in await projects.list())
        (id: project.id, folder: project.folder),
    ],
    dataFolder: thisMachine.dataFolder,
    machine: () => machine.machine,
    inVm: wslDistro != null,
    keeps: keeps.agents,
    git: reviewGit,
    log: (message) => stderr.writeln('disk: $message'),
  );
  disk.start();
  // The server's own memory, a line in its log every hour (S158): resident,
  // the Dart heap's used and capacity, and its external size; glibc's
  // figures (S196), and what its trims returned (S214).
  MemoryLog(
    log: (line) => stderr.writeln('memory: $line'),
    trims: trims,
  ).start();
  // Ruddr's own data, backed up every hour into Windows' local app data,
  // outside WSL's disk, or the data folder's backups with no Windows beside
  // it (S176). The installed server's alone: a development run's or a
  // test's data never takes the place of yours.
  if (pod.config.database case final SqliteDatabaseConfig database
      when installed) {
    void say(String message) => stderr.writeln('backups: $message');
    final backups = Backups(
      dataFolder: thisMachine.dataFolder,
      database: database
          .withResolvedLocalPath(pod.serverDirectory.path)
          .filePath,
      folder: () => backupFolder(
        dataFolder: thisMachine.dataFolder,
        onWsl: wslDistro != null,
        windowsLocalAppData: WslDistro.localAppData,
      ),
      log: say,
      turns: turns,
    );
    unawaited(backups.start());
    // Old patches and old reviews' folders give their room back (S863).
    units.packsAtRest();
    decisions.reviews.seesToClonesAtRest();
    // A backup under way as the server stops ends where it is; the next
    // start clears what it left.
    pod.experimental.shutdownTasks.addTask('Backups', backups.close);
  }
  // Before the chats load, whose sessions' words it takes (S98).
  await own.start();
  // After every service an agent's call reaches (S545): its calls go on
  // once the rows are loaded and hc first answered (AgentService
  // .untilRead), and the asks, the units, the wakes, the saves and the
  // rule rows have no read of their own to wait for, each filling its
  // rows as it starts.
  await agents.load();
  // Each row as it last read its transcripts, served at once (S301): before
  // hc's first word, at which the records go on with what the stop left, as
  // whether a pause or a resume under way compacts its agent first (S768).
  await chatList.restore();
  // Before the gateway connects (S232): hc's core, started when none
  // answers. One that isn't is said here, and the gateway tries as ever.
  // What it found, the machine's readings say until the gateway connects
  // (S301): unknown where it couldn't ask, as with HC_SOCKET's socket.
  // After a boot, both wait for the late start, and so does all that
  // follows hc's first snapshot (AgentService.ready): the pauses' resumes,
  // the agents' resume and the relaunches (S278).
  await lateStart.reachHc(
    startCore: () async {
      // With no hc, Ruddr adds it first (S580; startup.md, The first
      // minutes), where its core is the server's to start: the add starts
      // the core once hc is in.
      if (core.hc == null && adds[Tool.hc] == null && core.socket != null) {
        machine.coreAsked(false);
        unawaited(adds.addHc());
        return;
      }
      try {
        await core.start();
        machine.coreAsked(true);
      } on CoreStartException catch (error) {
        stderr.writeln('hc: no core started: $error');
        machine.coreAsked(core.socket == null ? null : false);
      }
    },
    connect: agents.connect,
    answered: () => agents.gateway.firstTry,
  );
  // A member's name is one chat's in its team (S256): each member that
  // comes in takes it, and a team from before that held one twice is left
  // so, in the background, once hc's first snapshot, however late, tells
  // who ended.
  unawaited(team.settleNames());
  // Once the chats are read, and before their tails open, whose lines they
  // take: what each keeps, beside the others' (S840).
  await [
    () async {
      // Its words and lines are in the chats, and the tails tell what their
      // records take (S749).
      await lastWords.start(chatList.tailEvents);
      await troubles.start();
    }(),
    // The tails' first lines find their threads. As they were kept: what they
    // recover from the transcripts comes once the list began (S840).
    threads.start(),
    // When each agent deletes its chats' history, before any chat asks: the
    // start is over, and an update done, no sooner than this is read.
    history.start(),
  ].wait;
  // Before the rows' tails open, every service that follows what they
  // tell (S343): a tail tells the turn its transcript holds open, and what
  // it reads, as it opens, and keeps none of it for a listener that comes
  // later. The calls and AutoResume follow as their starts are called,
  // the calls after the decisions, whose changes they follow too, and
  // AutoResume after the pauses, as ever.
  // What the calls' start throws meanwhile is thrown where it's awaited.
  final calling = calls.start()..ignore();
  unawaited(pauses.start());
  // A project's archive or delete that a stop left midway goes on (S837).
  unawaited(archives.start());
  unawaited(projectDeletes.start());
  // Its tails tell each turn that ended short.
  unawaited(autoResume.start());
  // A tail that opened tells it once, and a device's chat waits for that
  // word (S991): nothing is awaited from here to the rows. The chats that
  // show are read from here on (S840).
  chatModels.start();
  // The list begins once the agents are known, and nothing else stands before
  // it: whatever a start recovers of a chat comes after it (ChatList.begun),
  // and only what shows that chat waits for it (S840;
  // ThreadIndex.catchingUp).
  chatList.start();
  // How far what was said in each chat is kept, which a Find waits for; each
  // is brought up to now once the rows say which chat is the latest.
  unawaited(scans.tellKept());
  unawaited(words.read(agents.chats.keys));
  unawaited(
    chatList.ready.then((_) async {
      if (!chatList.isReady) return;
      final moves = StreamController<int>(sync: true);
      final told = [
        chatList.tailEvents.listen((told) => moves.add(told.chatId)),
        threads.chatLines.listen((told) => moves.add(told.chatId)),
      ];
      moves.onCancel = () =>
          Future.wait([for (final each in told) each.cancel()]);
      await words.start([
        for (final row in chatList.rows) row.chatId,
      ], moves: moves.stream);
    }),
  );
  // Each chat's record, read for its artifacts in the background (S113),
  // as its Pages reads and keeps it.
  chatList.readArtifacts();
  warming.start();
  // Each agent's settings followed as they're written: each device is told
  // where what it starts on changed (S743), and each running Claude chat
  // takes the window for the model it runs on at its rest, its row saying the
  // one its session runs with (S596).
  final settingsFollow = SettingsFollow(
    agents: agents,
    list: chatList,
    settings: settings,
    log: (message) => stderr.writeln('agents: $message'),
  );
  await settingsFollow.start();
  pod.experimental.shutdownTasks.addTask('Settings', settingsFollow.stop);
  // Your drafts, once the threads they're in are read (S748): each call for
  // them waits for this.
  await drafts.start();
  compactor.start();
  await calling;
  // After the chats and the decisions, which its questions open in.
  planQuestions.start();
  unawaited(relaunches.start());
  // Read in the background from here, so the first launches and resumes
  // likely label their terminals with it (S147); its moves follow. With
  // hc or without, as Codex's update runs at the server's start
  // (other-agents.md, *Its updates*): none of its runs is git.
  unawaited(versions.start().then((_) => versionMoves.start()));
  // What no first snapshot reads, set off once the list can serve its rows
  // (S545; docs/probes/s544-start-ready.md), the list's first readiness
  // alone, so its git holds none of the start's reads up, a recovery from
  // hc's retry's snapshot among them. No outcome of hc's sets it off:
  // while hc gives no snapshot, none of it goes. The list closed first
  // sets off none of it.
  unawaited(
    chatList.ready.then((_) {
      if (!chatList.isReady) return;
      // The projects' mains, the decisions' linked commits and the
      // reviews' heads.
      unawaited(decisions.follow());
      // The projects' folders, for one you moved (S837).
      unawaited(projects.followFolders());
      found
        ?..readWorktrees().ignore()
        ..readFolders().ignore();
    }),
  );
  // Each subscription no chat runs on and none of whose windows are known
  // is read with no message once hc gave its terminals, the start waiting
  // on none of it (S223).
  unawaited(machine.readUnread());
  // The units that landed or were dropped, and what their lands left, are read
  // once the chats' list is out (S1040), or at once where hc, which it waits
  // for, is away; and so are the units handed on and the wakes sent, which
  // write among them. Then the lands a stop left are taken up, and the nights,
  // whose lines wake as theirs.
  Future<void> listed() async {
    try {
      if (!await gateway.firstTry) return;
      await agents.ready;
      await chatList.ready;
    } on Object {
      // The server stops first.
    }
  }

  final list = listed();
  unawaited(units.follow(after: list).then((_) => nightlies.follow()));
  unawaited(wakes.follow(after: list));
  tries.follow();
  unawaited(saves.follow());
  unawaited(routines.follow());
  notSeen.follow();
  return pod;
}

/// Starts [pod]'s servers in the zone the server lives in (S971; [inOneZone]),
/// on the loopback alone. Where one of them can't be, whether or not the API's
/// is up, the server says why and ends, as Serverpod's own zone has it. A step of
/// Serverpod's beside them that failed is in its log, and ends none: once they're
/// all up it tells of that too, by the exit's code alone.
Future<void> _serve(Serverpod pod) async {
  try {
    await onLoopbackOnly(() => pod.start(runInGuardedZone: false));
  } on ExitException catch (error) {
    if (error.message.isEmpty && pod.server.running) return;
    if (error.message.isNotEmpty) stderr.writeln('server: ${error.message}');
    await stdout.flush();
    await stderr.flush();
    exit(error.exitCode);
  }
}

/// The run mode Serverpod takes from [args] and [environment]: `--mode`'s
/// or `-m`'s, as Serverpod's own CommandLineArgs reads them, else
/// `SERVERPOD_RUN_MODE`, else development. An argument it doesn't know, or
/// a value it doesn't allow, drops them all, `--mode` with them, so the
/// server is never installed where Serverpod runs it as a development run
/// (S308).
String _runModeOf(List<String> args, Map<String, String> environment) {
  final mode = CommandLineArgs(args).getRaw<String>('runMode');
  if (mode != null) return mode;
  final named = environment['SERVERPOD_RUN_MODE'] ?? '';
  return named.isEmpty ? 'development' : named;
}

/// Writes [port], the one the server serves on, in [folder]'s
/// [portFileName], whole or not at all, for the agents' CLI and the app's
/// local connection (S137; local_server.dart).
/// Serverpod, which tells what it must before it shuts down, as a stop's
/// signal shuts it down (S301; [beforeShutdown]).
final class _RuddrPod extends Serverpod {
  _RuddrPod(
    super.args,
    super.serializationManager,
    super.endpoints, {
    super.serverDirectory,
    super.authenticationHandler,
    super.databaseInterceptor,
    super.configOverride,
  }) : super(
         httpResponseHeaders: Headers.empty(),
         httpOptionsResponseHeaders: Headers.empty(),
       );

  /// Its API's server, as Serverpod makes it, behind Ruddr's door (S955;
  /// [OwnServer]). Serverpod's own headers let any site read what it answers,
  /// so none of its servers sends them.
  @override
  set server(Server made) => super.server = OwnServer(
    made,
    drains: () async {
      try {
        await drains?.call();
      } on Object catch (error) {
        stderr.writeln('server: before its stop: $error');
      }
    },
  );

  /// What a stop has written first, beside the calls under way, with nothing
  /// of the server closed yet (S983).
  Future<void> Function()? drains;

  /// What it does first as it shuts down, before its streams close: the
  /// machine's watches told the server is restarting (S301; startup.md, *A
  /// planned stop says so*).
  Future<void> Function()? beforeShutdown;

  /// How long a stop takes at most (S983), whatever the server was doing: an
  /// update waits for it, and so do you. Past it the process ends with nothing
  /// waited for, its log's last words neither: what the log needs is said by
  /// then ([OwnServer.callsEndWithin]). What it hadn't written stands as a kill
  /// leaves it. [EndsInTime] holds it to that where its loop can't.
  static const endsWithin = EndsInTime.endsWithin;

  @override
  Future<void> shutdown({bool exitProcess = true, int? signalNumber}) {
    Future<void> stop() async {
      try {
        await beforeShutdown?.call();
      } on Object catch (error) {
        stderr.writeln('server: before its stop: $error');
      }
      // It says goodbye to the devices on both its ports at once (S968): the
      // Wi-Fi's own part of the stop then waits for what's left of this.
      RuddrServices.wifi?.close().ignore();
      await super.shutdown(
        exitProcess: exitProcess,
        signalNumber: signalNumber,
      );
      // Serverpod says it all before it ends the process itself; who ends it
      // after a stop ends it at once.
      await stdout.flush();
      await stderr.flush();
    }

    return stop().timeout(
      endsWithin,
      onTimeout: () {
        if (exitProcess) exitNow(0);
      },
    );
  }
}

/// The generated endpoints, each call timed (S155; [timeCalls]), those that
/// write held until the update that put the server in is done (S871;
/// [holdWrites]), and until its start has read the chats (S901; [chatsRead]),
/// each refused in words where your PC's disk takes no writes (S749;
/// [refuseOnDisk]), each refusal said in words for you, its cause logged where
/// they leave it out (S839; [sayRefusals]), and each that the server's stop cut
/// with no word of its own in the log (S968; [endWithReads]).
final class _TimedEndpoints extends Endpoints {
  _TimedEndpoints(
    this.times,
    this.loop,
    this.disk, {
    required this.settled,
    required this.read,
  });

  final CallTimes times;
  final LoopWatch loop;
  final DiskWrites disk;

  /// What each call that writes waits for ([WayBack.settled]).
  final Future<void>? Function() settled;

  /// What each waits for as the server starts ([chatsRead]).
  final Future<void>? Function() read;

  @override
  void initializeEndpoints(Server server) {
    super.initializeEndpoints(server);
    PictureBytesEndpoint.addTo(this, server);
    sayRefusals(this, log: (line) => stderr.writeln('calls: $line'));
    refuseOnDisk(this, disk, chatOf: chatOfCall);
    holdWrites(this, settled);
    holdWrites(this, read, but: endpointsWithNoChats, part: CallPart.start);
    endWithReads(this);
    timeCalls(this, times, loop: loop);
  }
}

/// Starts the listener for a phone on your Wi-Fi on [port] (S448), beside
/// [pod]'s API, and gives [pairing] its port and key for a code's QR.
/// Outside WSL, on a Mac or a Linux PC, where no Windows app stands before
/// it to forward, it answers your network itself while [pairing] lets it in
/// (S573). It doesn't start, logged, without its certificate, or where it
/// can't listen: a code then comes without its port and key, which your app
/// says in Pair a phone, or, where the certificate needs openssl, [pairing]
/// says that ([Pairing.noWifi]).
Future<void> _listenOnWifi(
  Serverpod pod,
  ThisMachine thisMachine,
  Pairing pairing,
  int port,
  Future<bool> Function(String token) isPaired,
) async {
  void log(String message) => stderr.writeln('wifi: $message');
  final openssl = thisMachine[Tool.openssl];
  final certificate = await WifiCertificate.inFolder(
    thisMachine.dataFolder,
    openssl: openssl,
    log: log,
  );
  if (certificate == null) {
    if (openssl == null) pairing.noWifi = pairingNeedsOpenssl;
    return;
  }
  final WifiListener listener;
  try {
    listener = await WifiListener.start(
      pod: pod,
      port: port,
      secure: certificate.context,
      isPaired: isPaired,
      log: log,
    );
  } on Object catch (error) {
    log('a phone on your Wi-Fi can\'t reach this server: $error');
    return;
  }
  RuddrServices.wifi = listener;
  pairing.wifi = (port: listener.port, key: certificate.key);
  pod.experimental.shutdownTasks.addTask('Wi-Fi', listener.close);
  final answersNetwork = thisMachine.vm == null;
  log(
    'a phone on your Wi-Fi reaches this server through '
    '127.0.0.1:${listener.port}, its key ${certificate.key}'
    '${answersNetwork ? ', once it\'s paired or Pair a phone is open' : ''}',
  );
  if (answersNetwork) {
    pairing.network = listener.answerNetwork;
    await pairing.reachNetwork();
  }
}

/// [settings], a session slow from 100 ms (S155).
serverpod.RuntimeSettings _slowFrom100ms(serverpod.RuntimeSettings settings) =>
    settings.copyWith(
      logSettings: settings.logSettings.copyWith(slowSessionDuration: 0.1),
    );

Future<void> _writePort(String folder, int port) async {
  final part = File('$folder/.$portFileName.part');
  try {
    await part.writeAsString('$port\n', flush: true);
    await part.rename('$folder/$portFileName');
  } on FileSystemException catch (error) {
    stderr.writeln(
      'machine: the port, $port, isn\'t written in $folder: '
      '${error.osError?.message ?? error.message}; the agents\' CLI looks '
      'for the server at ${serverPorts.first}',
    );
  }
}
