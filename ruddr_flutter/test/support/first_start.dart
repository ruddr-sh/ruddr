import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart'
    show NewChat, newChatProvider;

import 'app.dart' show FakeFrame, pumpApp;
import 'calls.dart' show containerOf;
import 'captures.dart' show setDesktopDrawingSize;
import 'first_minutes.dart' show firstButton, firstSays;
import 'scratch_core.dart';
import 'started_server.dart';

// A computer on its first start, with Ruddr's server started on it (A459;
// startup.md, *The first minutes*), where no maker's installer runs and no
// agent's login is signed in or out (A459's brief, *Never on this
// machine*): each installer and each agent is a stand-in of the test's.

/// An agent as its stand-in stands for it: its own [command], as the
/// server's gap names it, where its maker's installer puts it under your
/// home, [installsAt], and the [page] its login gives your browser to sign
/// in on, made up.
enum StandIn {
  claude(
    'claude',
    '.local/bin/claude',
    'https://claude.com/cai/oauth/authorize?made=up',
  ),
  codex(
    'codex',
    '.local/bin/codex',
    'https://auth.openai.com/oauth/authorize?made=up',
  ),
  antigravity(
    'agy',
    '.local/bin/agy',
    'https://accounts.google.com/o/oauth2/auth?made=up',
  ),
  grok('grok', '.grok/bin/grok', 'https://accounts.x.ai/sign-in?made=up');

  const StandIn(this.command, this.installsAt, this.page);

  final String command;
  final String installsAt;
  final String page;
}

/// A computer on its first start: the session of a scratch core of hc's,
/// no core started, as on a computer where hc never ran, whose home is
/// yours and holds only what the test puts there; your login shell, a
/// stand-in of bash whose PATH is a folder of its own, linking the few
/// programs the stand-ins run, then what your home's `.profile` adds,
/// `~/.local/bin` first, as an installer's line there does; and the list
/// of the makers' installers beside the server, `config/installers`, each
/// a stand-in that puts its tool where its maker's puts it: this machine's
/// hc in `~/.local/bin`, an agent's stand-in at [StandIn.installsAt],
/// Grok's folder put on PATH by a line it adds to `.profile`.
///
/// Each agent's stand-in answers its version, and its own login's read as
/// its program does ([signedIn]), and signs in as its login does: Claude's
/// and Codex's give their page to `BROWSER`, Antigravity's to `xdg-open`,
/// and Grok's shows its menu of two ways, takes the arrows and Enter, then
/// prints its page after its words; each then waits for your browser to
/// come back ([signsInOnPage]). Anything else it's asked ends at once.
///
/// It goes, server, core and folders, with [stop].
final class FirstStart {
  FirstStart._(this.core, this.root);

  /// A computer with no hc and no agent on it, whose installers each put
  /// theirs in place.
  static Future<FirstStart> make() async {
    final core = await ScratchCore.silent();
    final root = (await Directory('/dev/shm').createTemp('first-start.')).path;
    final world = FirstStart._(core, root);
    try {
      await Directory(world._standIns).create(recursive: true);
      await world._write(world.shell, _shell);
      for (final program in _linked) {
        final found = await Process.run('sh', ['-c', 'command -v $program']);
        final path = '${found.stdout}'.trim();
        if (found.exitCode != 0 || path.isEmpty) {
          throw StateError('no $program here to link');
        }
        await Link('${world._standIns}/$program').create(path);
      }
      await File(
        '${core.home}/.profile',
      ).writeAsString('PATH="\$HOME/.local/bin:\$PATH"\n');
      for (final agent in StandIn.values) {
        await world._write(world._program(agent), _programOf(agent));
        await world._installs(agent.command, world._puts(agent));
      }
      await world._installs('hc', world._putsHc);
    } catch (_) {
      await world.stop();
      rethrow;
    }
    return world;
  }

  /// The scratch core of hc's this computer's agents run on.
  final ScratchCore core;

  /// Its own folder, beside your home: the login shell, the installers and
  /// the agents' stand-ins before they're installed.
  final String root;

  StartedServer? _server;

  /// Your home.
  String get home => core.home;

  /// Your login shell, the test's.
  String get shell => '$_standIns/bash';

  String get _standIns => '$root/stand-ins';

  /// The server started on it ([startServer]).
  StartedServer get server => _server!;

  /// Puts this machine's hc in `~/.local/bin`, as hc's installer would.
  Future<void> hasHc() => _run(_putsHc);

  /// Puts [agent]'s stand-in where its installer puts it, as if installed
  /// before, its own login in when [signedIn].
  Future<void> has(StandIn agent, {required bool signedIn}) async {
    await _run(_puts(agent));
    if (signedIn) await File('${_state(agent)}/in').create(recursive: true);
  }

  /// Has [what]'s installer, hc's or an agent's command's, fail as curl
  /// does with no network, saying [words] as its last, until [installerWorks].
  Future<void> installerFails(String what, String words) =>
      _installs(what, 'printf "%s\\n" "$words" >&2\nexit 6\n');

  /// Has [what]'s installer wait, before it puts its tool in place, until
  /// [letInstall]; [installs] says it started.
  Future<void> installerWaits(String what) => _installs(
    what,
    ': > "$root/installers/$what.started"\n'
    'until [ -e "$root/installers/$what.go" ]; do sleep 0.1; done\n'
    '${what == 'hc' ? _putsHc : _puts(_agentOf(what))}',
  );

  /// Whether [what]'s waiting installer started ([installerWaits]).
  bool installs(String what) =>
      File('$root/installers/$what.started').existsSync();

  /// Lets [what]'s waiting installer go on ([installerWaits]).
  Future<void> letInstall(String what) =>
      File('$root/installers/$what.go').create();

  /// Has [what]'s installer put its tool in place, as at the start.
  Future<void> installerWorks(String what) =>
      _installs(what, what == 'hc' ? _putsHc : _puts(_agentOf(what)));

  /// Starts Ruddr's server on it, the list beside it naming each
  /// installer but those [unlisted], by their tool's name: its login shell
  /// [shell].
  Future<StartedServer> startServer({Set<String> unlisted = const {}}) async {
    final list = [
      for (final what in [
        'hc',
        for (final agent in StandIn.values) agent.command,
      ])
        if (!unlisted.contains(what))
          '$what\tlinux macos\t"$root/installers/$what.sh"',
      '',
    ].join('\n');
    return _server = await StartedServer.start(
      core: core,
      environment: {'RUDDR_SHELL': shell},
      files: {'config/installers': list},
      inSession: true,
    );
  }

  /// You sign in on [agent]'s page in your browser, and it comes back to
  /// its login, which ends signed in.
  Future<void> signsInOnPage(StandIn agent) =>
      File('${_state(agent)}/back').create(recursive: true);

  /// Whether [agent]'s own login is in, as its stand-in reads it.
  bool signedIn(StandIn agent) => File('${_state(agent)}/in').existsSync();

  /// The line of its menu Grok's login was signed in from, as its stand-in
  /// kept it; none before Enter.
  String? get grokPicked {
    final file = File('${_state(StandIn.grok)}/picked');
    return file.existsSync() ? file.readAsStringSync().trim() : null;
  }

  /// Has a session of Claude's run outside Ruddr, in [folder] under your
  /// home, as Claude keeps it: its transcript, your [firstMessage] its
  /// first line, and its record of a running session, naming a process of
  /// the test's that stands for it (agents.md, *A first start shows your
  /// running agents*).
  Future<void> claudeRuns({
    required String folder,
    required String firstMessage,
  }) async {
    const id = '5f0c6a52-8d3e-4b7a-9c1f-2e4d6b8a0c13';
    final cwd = '$home/$folder';
    await Directory(cwd).create(recursive: true);
    final transcript = File(
      '$home/.claude/projects/${cwd.replaceAll(RegExp('[^A-Za-z0-9]'), '-')}/$id.jsonl',
    );
    await transcript.parent.create(recursive: true);
    await transcript.writeAsString(
      '${jsonEncode({
        'type': 'user',
        'uuid': '$id-u1',
        'timestamp': '2026-12-23T08:00:01.000Z',
        'cwd': cwd,
        'sessionId': id,
        'message': {'role': 'user', 'content': firstMessage},
      })}\n',
    );
    final running = _running = await Process.start('sleep', ['600']);
    final stat = await File('/proc/${running.pid}/stat').readAsString();
    // Its start is the stat's 22nd field, the 20th after its name's ')'.
    final start = stat.substring(stat.lastIndexOf(')') + 2).split(' ')[19];
    final record = File('$home/.claude/sessions/${running.pid}.json');
    await record.parent.create(recursive: true);
    await record.writeAsString(
      jsonEncode({
        'pid': running.pid,
        'sessionId': id,
        'cwd': cwd,
        'procStart': start,
        'kind': 'interactive',
        'status': 'idle',
      }),
    );
  }

  /// The process that stands for Claude's session ([claudeRuns]).
  Process? _running;

  /// Ends its server, then its core, then removes its folders.
  Future<void> stop() async {
    if (_running case final running?) {
      Process.killPid(running.pid);
      await running.exitCode;
    }
    await _server?.stop();
    await core.stop();
    final folder = Directory(root);
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  String _state(StandIn agent) => '$home/.stand-ins/${agent.command}';

  String _program(StandIn agent) => '$root/programs/${agent.command}';

  static StandIn _agentOf(String command) =>
      StandIn.values.firstWhere((agent) => agent.command == command);

  /// What puts this machine's hc in `~/.local/bin`.
  String get _putsHc =>
      'mkdir -p "\$HOME/.local/bin"\n'
      'ln -sf "${core.hcBinary}" "\$HOME/.local/bin/hc"\n';

  /// What puts [agent]'s stand-in where its maker's installer puts it, and
  /// Grok's folder on PATH by a line in `.profile`.
  String _puts(StandIn agent) =>
      'to="\$HOME/${agent.installsAt}"\n'
      'mkdir -p "\$(dirname "\$to")" "\$HOME/.stand-ins/${agent.command}"\n'
      'cp "${_program(agent)}" "\$to"\n'
      '${agent == StandIn.grok ? 'printf \'PATH="\$HOME/.grok/bin:\$PATH"\\n\' >> "\$HOME/.profile"\n' : ''}';

  Future<void> _installs(String what, String body) =>
      _write('$root/installers/$what.sh', '#!/bin/sh\nset -e\n$body');

  /// Runs [body] as an installer would, in your home.
  Future<void> _run(String body) async {
    final ran = await Process.run(
      'sh',
      ['-ec', body],
      environment: {'HOME': home, 'PATH': '/usr/bin:/bin'},
      includeParentEnvironment: false,
    );
    if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  }

  Future<void> _write(String path, String text) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
    await Process.run('chmod', ['+x', path]);
  }

  /// The programs the login shell's folder links, so the stand-ins run.
  static const _linked = [
    'sh',
    'cat',
    'mkdir',
    'ln',
    'chmod',
    'cp',
    'mv',
    'rm',
    'sleep',
    'touch',
    'dirname',
    'env',
  ];

  /// The login shell: its PATH its own folder alone, then what your
  /// profile adds, before what it was asked to run.
  static const _shell = r'''#!/bin/sh
# A login shell of the test's (A459): what it's asked to run runs with
# this folder alone on its PATH, then whatever your profile adds.
here=$(cd "$(dirname "$0")" && pwd)
PATH=$here
export PATH
if [ -r "$HOME/.profile" ]; then . "$HOME/.profile"; fi
while [ $# -gt 0 ]; do
  case $1 in
    -*c) shift; break ;;
    -*) shift ;;
    *) break ;;
  esac
done
script=$1
shift
exec /bin/bash --noprofile --norc -c "$script" "$@"
''';

  /// [agent]'s stand-in program.
  static String _programOf(StandIn agent) {
    final state = '"\$HOME/.stand-ins/${agent.command}"';
    final waits =
        'until [ -e $state/back ]; do sleep 0.1; done\n'
        '    : > $state/in ;;';
    return switch (agent) {
      StandIn.claude =>
        '#!/bin/sh\n'
            '# A stand-in of Claude Code (A459).\n'
            'case "\$*" in\n'
            '  --version) echo "2.1.355 (Claude Code)" ;;\n'
            '  "auth status --json")\n'
            '    if [ -e $state/in ]; then echo \'{"loggedIn": true}\'; '
            'else echo \'{"loggedIn": false}\'; exit 1; fi ;;\n'
            '  "auth login")\n'
            '    "\$BROWSER" "${agent.page}"\n'
            '    $waits\n'
            'esac\n',
      StandIn.codex =>
        '#!/bin/sh\n'
            '# A stand-in of Codex (A459).\n'
            'case "\$*" in\n'
            '  --version) echo "codex-cli 0.179.0" ;;\n'
            '  "login status")\n'
            '    if [ -e $state/in ]; then echo "Logged in using ChatGPT"; '
            'else echo "Not logged in" >&2; exit 1; fi ;;\n'
            '  login)\n'
            '    "\$BROWSER" "${agent.page}"\n'
            '    $waits\n'
            'esac\n',
      StandIn.antigravity =>
        '#!/bin/sh\n'
            '# A stand-in of Antigravity CLI (A459).\n'
            'case "\$*" in\n'
            '  --version) echo "1.5.20" ;;\n'
            '  "login --status")\n'
            '    if [ -e $state/in ]; then exit 0; '
            'else echo "Error: not signed in; run \'agy login\' to sign in" >&2; '
            'exit 1; fi ;;\n'
            '  login)\n'
            '    xdg-open "${agent.page}"\n'
            '    $waits\n'
            'esac\n',
      StandIn.grok =>
        '#!/bin/bash\n'
            '# A stand-in of Grok Build (A459).\n'
            'menu() {\n'
            '  printf "Choose a sign-in method\\n"\n'
            '  if [ "\$at" = 0 ]; then\n'
            '    printf "▶ Sign in with Grok Build\\n  Sign in with Grok\\n"\n'
            '  else\n'
            '    printf "  Sign in with Grok Build\\n▶ Sign in with Grok\\n"\n'
            '  fi\n'
            '  printf "Select ↑/↓ | Continue Enter | Cancel Esc\\n"\n'
            '}\n'
            'case "\$*" in\n'
            '  --version) echo "grok 2.0.25" ;;\n'
            '  "whoami --format json")\n'
            '    if [ -e $state/in ]; then echo \'{"isAuthenticated": true}\'; '
            'else echo \'{"isAuthenticated": false}\'; fi ;;\n'
            '  login)\n'
            '    at=0; menu\n'
            '    while IFS= read -rsn1 key; do\n'
            '      case \$key in\n'
            '        \$\'\\e\') read -rsn2 rest\n'
            '          case \$rest in *B) at=1 ;; *A) at=0 ;; esac; menu ;;\n'
            '        "") break ;;\n'
            '      esac\n'
            '    done\n'
            '    if [ "\$at" = 0 ]; then line="Sign in with Grok Build"; '
            'else line="Sign in with Grok"; fi\n'
            '    printf "%s\\n" "\$line" > $state/picked\n'
            '    printf "Open this URL in a browser to sign in:\\n%s\\n" '
            '"${agent.page}"\n'
            '    $waits\n'
            'esac\n',
    };
  }
}

/// The app open on a started server ([openAppOn]).
final class OpenApp {
  OpenApp._(this._api, this._server);

  final ClientApi _api;
  final StartedServer _server;

  /// Lets the server and the app work, as time passes for both, until
  /// [holds] says so of the window, [what] being what it waits for:
  /// failing once [patience] passes first, with what the first minutes'
  /// view says and what the server printed.
  Future<void> waitFor(
    WidgetTester tester,
    String what,
    bool Function() holds, {
    Duration patience = const Duration(seconds: 60),
  }) async {
    final until = DateTime.now().add(patience);
    while (true) {
      await tester.runAsync(() => Future<void>.delayed(_tick));
      await tester.pump(_tick);
      if (holds()) return;
      if (DateTime.now().isAfter(until)) {
        fail(
          '$what never came in ${patience.inSeconds} s; the view says '
          '${firstSays(tester)}; the server printed:\n${_server.output}',
        );
      }
    }
  }

  /// Closes the window, then its connection to the server, as the test's
  /// last step: what the server's client keeps waiting in it, its
  /// keep-alive and its idle connections, goes with them.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    _api.close();
    await tester.pump(const Duration(minutes: 1));
  }
}

/// Opens the app on [server] in a desktop window at a drawing's size,
/// where no build of Ruddr ran before, paired with it as the desktop's app
/// is, with any [overrides]: its backend, the app's real one. The test's
/// last step closes it ([OpenApp.close]).
Future<OpenApp> openAppOn(
  WidgetTester tester,
  StartedServer server, {
  List<Override> overrides = const [],
}) async {
  // flutter_test answers every HTTP request with 400 so that widget tests
  // reach no network; this one reaches a real server, on the loopback.
  final previousHttpOverrides = HttpOverrides.current;
  HttpOverrides.global = null;
  addTearDown(() => HttpOverrides.global = previousHttpOverrides);
  final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
  await tester.runAsync(() => pairAsDesktop(api));
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: ServerBackend(api, wait: (_) => _tick),
    frame: FakeFrame(),
    overrides: [
      changesAtStartProvider.overrideWithValue(
        const KnownChanges(awaitsServer: true),
      ),
      ...overrides,
    ],
  );
  return OpenApp._(api, server);
}

/// Whether a new chat stands open, what its opening asks the server
/// answered: the roles it can take, or that they couldn't be read.
bool newChatOpen(WidgetTester tester) =>
    switch (containerOf(tester).read(newChatProvider)) {
      NewChat(roles: _?) || NewChat(rolesUnread: true) => true,
      _ => false,
    };

/// Whether [words] stand in the first minutes' view, as a button's or a
/// tile's.
bool inView(String words) => firstButton(words).evaluate().isNotEmpty;

/// How long each step of [OpenApp.waitFor] lets pass.
const _tick = Duration(milliseconds: 50);
