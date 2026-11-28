import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The real `hooks/statusline.sh`, run as `hooks/claude-settings.json`'s
/// `statusLine` command runs it, from a hooks folder with spaces and quotes,
/// with a fake `hc` that records its calls, keeps each terminal's labels
/// for `hc get` to show, refusing them while [hcRefuses] says so, and a
/// fake `date` that reads the run's second. Its
/// home, project and runtime folders are scratch ones of its own, removed
/// after the test or group that made it.
final class StatusLine {
  StatusLine._(this.root, this.hooks, this.command);

  /// Makes the status line. [yours] is your own status line's command in
  /// your settings, and [projectsLocal] the project's local settings' one;
  /// null sets none.
  static Future<StatusLine> create({
    String? yours,
    String? projectsLocal,
  }) async {
    final root = await Directory.systemTemp.createTemp('status-line.');
    addTearDown(() => root.delete(recursive: true));
    final hooks = await Directory(
      "${root.path}/hooks with spaces and 'quotes'",
    ).create();
    await File('hooks/statusline.sh').copy('${hooks.path}/statusline.sh');
    final settings =
        jsonDecode(await File('hooks/claude-settings.json').readAsString())
            as Map;
    final command = (settings['statusLine'] as Map)['command'] as String;
    for (final folder in ['home/.claude', 'run', 'bin', 'project/.claude']) {
      await Directory('${root.path}/$folder').create(recursive: true);
    }
    if (yours != null) {
      await File('${root.path}/home/.claude/settings.json').writeAsString(
        jsonEncode({
          'statusLine': {'type': 'command', 'command': yours},
        }),
      );
    }
    if (projectsLocal != null) {
      await File(
        '${root.path}/project/.claude/settings.local.json',
      ).writeAsString(
        jsonEncode({
          'statusLine': {'type': 'command', 'command': projectsLocal},
        }),
      );
    }
    final hc = File('${root.path}/bin/hc');
    await hc.writeAsString(r'''#!/usr/bin/python3
import json
import os
import sys

root = os.environ['PROBE_ROOT']
with open(os.path.join(root, 'calls'), 'a') as log:
    log.write(json.dumps(sys.argv[1:]) + '\n')
if os.path.exists(os.path.join(root, 'refuses')):
    sys.exit(1)
command, terminal = sys.argv[1], sys.argv[2]
kept = os.path.join(root, 'labels.' + terminal + '.json')
labels = json.load(open(kept)) if os.path.exists(kept) else {}
if command == 'label':
    for pair in sys.argv[3:]:
        key, _, value = pair.partition('=')
        if value:
            labels[key] = value
        else:
            labels.pop(key, None)
    json.dump(labels, open(kept, 'w'))
elif command == 'get':
    print(json.dumps({'id': terminal, 'labels': labels}))
''');
    final date = File('${root.path}/bin/date');
    await date.writeAsString('#!/bin/sh\necho "\$PROBE_NOW"\n');
    await Process.run('/bin/chmod', [
      '+x',
      '${hooks.path}/statusline.sh',
      hc.path,
      date.path,
    ]);
    return StatusLine._(root.path, hooks.path, command);
  }

  final String root;
  final String hooks;

  /// The settings' `statusLine` command.
  final String command;

  /// The project folder Claude's input names.
  String get project => '$root/project';

  /// Has the fake `hc` refuse each label from now on, as one unavailable
  /// does, with [refuses]; else take them.
  Future<void> hcRefuses(bool refuses) async {
    final refusing = File('$root/refuses');
    if (refuses) {
      await refusing.writeAsString('');
    } else if (await refusing.exists()) {
      await refusing.delete();
    }
  }

  /// Leaves [terminal]'s stamp as the status line from before S222 left it
  /// once it labelled its windows at second [at]: that time alone. Its
  /// terminal keeps the labels it has.
  Future<void> stampedBeforeS222(String terminal, {required int at}) =>
      File('$root/run/ruddr-limits.s.$terminal').writeAsString('$at\n');

  /// Runs the status line on [input], as JSON followed by [ending], at
  /// second [now], in [terminal], `t7` unless given, of
  /// an agent the server launched, as `RUDDR_AGENT` and `RUDDR_HOOKS` mark
  /// it; with [launchedBefore] the rename, as `COMMAND_AGENT` and
  /// `COMMAND_HOOKS` do; with [launched] false, without `RUDDR_AGENT`, as
  /// in a session it didn't launch.
  Future<StatusLineRun> run(
    Map<String, Object?> input, {
    required int now,
    String terminal = 't7',
    String ending = '',
    bool launched = true,
    bool launchedBefore = false,
  }) async {
    final calls = File('$root/calls');
    if (await calls.exists()) await calls.delete();
    final yours = File('$root/yours');
    if (await yours.exists()) await yours.delete();
    final process = await Process.start(
      '/bin/sh',
      ['-c', command],
      includeParentEnvironment: false,
      environment: {
        'PATH': '$root/bin:/usr/bin:/bin',
        'HOME': '$root/home',
        'PROBE_ROOT': root,
        'PROBE_NOW': '$now',
        'HC_TERMINAL_ID': terminal,
        'HC_SESSION': 's',
        'XDG_RUNTIME_DIR': '$root/run',
        if (!launchedBefore) ...{
          'RUDDR_AGENT': ?(launched ? '1' : null),
          'RUDDR_HOOKS': hooks,
        },
        if (launchedBefore) ...{
          'COMMAND_AGENT': '1',
          'COMMAND_HOOKS': hooks,
        },
      },
    );
    final output = process.stdout.transform(utf8.decoder).join();
    process.stdin.write('${jsonEncode(input)}$ending');
    await process.stdin.close();
    final exitCode = await process.exitCode;
    return StatusLineRun(
      exitCode: exitCode,
      output: await output,
      calls: await calls.exists()
          ? [
              for (final line in await calls.readAsLines())
                (jsonDecode(line) as List).cast<String>(),
            ]
          : const [],
      yours: await yours.exists() ? await yours.readAsString() : null,
    );
  }
}

/// What one run of the status line did.
final class StatusLineRun {
  const StatusLineRun({
    required this.exitCode,
    required this.output,
    required this.calls,
    required this.yours,
  });

  final int exitCode;

  /// What it printed: the status line Claude shows.
  final String output;

  /// The fake `hc`'s calls, each its arguments.
  final List<List<String>> calls;

  /// The input your own status line got, if it ran and kept it.
  final String? yours;

  /// The `ruddr.model` and `ruddr.effort` labels it set, in order, each as
  /// its terminal, its key and its value; an empty value removes the label.
  List<List<String>> get choices => [
    for (final call in calls)
      if (call.first == 'label')
        for (final argument in call.skip(2))
          if (argument.startsWith('ruddr.model=') ||
              argument.startsWith('ruddr.effort='))
            [
              call[1],
              argument.substring(0, argument.indexOf('=')),
              argument.substring(argument.indexOf('=') + 1),
            ],
  ];

  /// The `ruddr.limits` labels it set, each as its terminal and its value
  /// decoded.
  List<List<Object?>> get limits => [
    for (final call in calls)
      if (call.first == 'label')
        for (final argument in call.skip(2))
          if (argument.startsWith('ruddr.limits='))
            [call[1], jsonDecode(argument.substring('ruddr.limits='.length))],
  ];
}
