import 'package:hc_client/hc_client.dart';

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
/// - `missing`, what's missing (a tool's name, `shell` or `settings`),
///   what that turns off for a tool, empty for any other, and its words;
/// - `shell`, and your login shell as the server takes it, its full path,
///   empty when none is known: `RUDDR_SHELL`, the settings file's or the
///   system's, as [ThisMachine.shell] has it, for the install to start hc's
///   core through;
/// - `core`, then `answers` or `silent`, and the socket asked, empty when
///   none is known.
///
/// The service runs with systemd's environment, which names no hc session,
/// so the socket asked is the default session's in `XDG_RUNTIME_DIR` (SPEC
/// §7.1), whatever session [environment] names. A core that answers in
/// another protocol still answers: another one would find it there.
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
  final String? socket;
  try {
    socket = hcSocketPath({
      'XDG_RUNTIME_DIR': ?environment['XDG_RUNTIME_DIR'],
    });
  } on StateError {
    return [
      ..._linesOf(machine),
      _line(['core', 'silent', '']),
    ];
  }
  return [
    ..._linesOf(machine),
    _line([
      'core',
      if (await _answers(socket, coreWait)) 'answers' else 'silent',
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
    _line([
      'missing',
      gap.what,
      Tool.values.where((tool) => tool.name == gap.what).firstOrNull?.off ?? '',
      gap.words,
    ]),
  _line(['shell', machine.shell ?? '']),
];

/// Whether an hc core shakes hands at [socket] within [wait].
Future<bool> _answers(String socket, Duration wait) async {
  try {
    final connection = await HcConnection.open(socket, timeout: wait);
    connection.close();
    return true;
  } on HcProtocolException {
    return true;
  } on HcUnavailableException {
    return false;
  }
}

/// [fields] as one line, split by tabs; a tab or a line break inside a
/// field reads as a space.
String _line(List<String> fields) => [
  for (final field in fields) field.replaceAll(RegExp(r'[\t\r\n]'), ' '),
].join('\t');
