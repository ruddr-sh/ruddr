import 'dart:io';

import 'package:hc_client/hc_client.dart';

import 'core_start.dart';
import 'this_machine.dart';

/// The argument that runs the server's binary as the installer's check.
const checkArgument = '--check';

/// The installer's check (S139; platform.md, The installer's check), as the
/// server's binary runs it with [checkArgument] at install: this machine as
/// the installed server finds it at its start ([ThisMachine.find], which
/// that start runs as well), and whether hc's core answers on the socket
/// the service reaches. It serves nothing, so it asks for no port.
///
/// Its lines are for `install.sh` to read, their fields split by tabs:
///
/// - `found`, a tool's name and its full path, for each tool found;
/// - `missing`, what's missing (a tool's name, `cli` for the agents' CLI,
///   `shell` or `settings`), what that turns off for a tool, empty for any
///   other, its words, and what it is ([Tool.about]), empty for any other;
///   Orca's only where its folder is in your home, as almost nobody has it
///   (S953);
/// - `shell`, and your login shell as the server takes it, its full path,
///   empty when none is known: `RUDDR_SHELL`, the settings file's or the
///   system's, as [ThisMachine.shell] has it, for the install to start hc's
///   core through;
/// - `core`, then `answers` or `silent`, and the socket asked.
///
/// The service runs with systemd's environment on Linux, and on macOS
/// with its LaunchAgent's, which names `HOME` and `XDG_STATE_HOME` as the
/// install's shell has them (tool/launch_agent.sh; S277). Neither names an
/// hc session or socket, so those [environment] names, an agent's, are
/// left out. The socket asked is the one hc names in what your login shell
/// gives hc's start (`hooks/start-core.sh --where` in [serverFolder];
/// [CoreStart.environmentFor]), as the server asks it at its start: your
/// profile's `HC_SOCKET` or session if it names them, else the default
/// session's, in `XDG_RUNTIME_DIR`, else in the state folder (SPEC §7.1);
/// asked as the server's start of the core asks it ([coreAnswers]).
///
/// [serverFolder] is the one its bundle, hooks and config are in, where it
/// runs, as the service runs in its own: install.sh enters it to run the
/// check.
Future<List<String>> machineCheck({
  required Map<String, String> environment,
  required String serverFolder,
  MachineOs? os,
  String root = '',
  Future<String?> Function()? systemShell,
  Duration coreWait = const Duration(seconds: 5),
}) async {
  final machine = await ThisMachine.find(
    environment: environment,
    installed: true,
    serverFolder: serverFolder,
    os: os,
    ports: const [],
    root: root,
    systemShell: systemShell,
  );
  final hc = await CoreStart.environmentFor(
    script: '$serverFolder/hooks/start-core.sh',
    shell: machine.shell,
    environment: {
      for (final MapEntry(:key, :value) in environment.entries)
        if (key != 'HC_SESSION' && key != 'HC_SOCKET') key: value,
    },
  );
  final socket = hcSocketPath(hc);
  return [
    ..._linesOf(machine),
    _line([
      'core',
      if (await coreAnswers(socket, wait: coreWait)) 'answers' else 'silent',
      socket,
    ]),
  ];
}

/// [machine]'s tools found, its gaps and its shell, as [machineCheck]
/// prints them.
List<String> _linesOf(ThisMachine machine) => [
  for (final MapEntry(key: tool, value: path) in machine.tools.entries)
    _line(['found', tool.name, path]),
  for (final gap in machine.missing)
    if (gap.what != Tool.orca.name || _hasOrca(machine))
      _line([
        'missing',
        gap.what,
        _toolOf(gap.what)?.off ?? '',
        gap.words,
        _toolOf(gap.what)?.about ?? '',
      ]),
  _line(['shell', machine.shell ?? '']),
];

Tool? _toolOf(String what) =>
    Tool.values.where((tool) => tool.name == what).firstOrNull;

bool _hasOrca(ThisMachine machine) =>
    machine.home != null && Directory('${machine.home}/.orca').existsSync();

/// [fields] as one line, split by tabs; a tab or a line break inside a
/// field reads as a space.
String _line(List<String> fields) => [
  for (final field in fields) field.replaceAll(RegExp(r'[\t\r\n]'), ' '),
].join('\t');
