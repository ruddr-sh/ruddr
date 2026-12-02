import 'dart:io';

import 'package:ruddr_server/src/machine/this_machine.dart';

import '../../chats/support/chat_world.dart' show scratchGit;
import '../../machine/support/scratch_machine.dart';

/// What a land's git runs with of the machine's (S303;
/// ThisMachine.toolEnvironment), as the server finds it in a scratch
/// folder: bash as the login shell, the server's own PATH [serverPath],
/// and its scratch home's `.profile` putting [profileFolder], under that
/// home, at its PATH's front. Returns it, and the home's path.
Future<({Map<String, String> tools, String home})> toolsFound({
  required String profileFolder,
  required String serverPath,
}) async {
  final folder = await machineScratch();
  final home = '$folder/home';
  await Directory(home).create(recursive: true);
  await File(
    '$home/.profile',
  ).writeAsString('PATH="\$HOME/$profileFolder:\$PATH"\n');
  final machine = await ThisMachine.find(
    environment: {
      ThisMachine.portVariable: '0',
      'HOME': home,
      'PATH': serverPath,
      'RUDDR_SHELL': '/bin/bash',
    },
    installed: false,
    serverFolder: folder,
    os: MachineOs.linux,
    ports: const [],
    root: folder,
    systemShell: () async => null,
  );
  return (tools: machine.toolEnvironment, home: home);
}

/// A merge driver's program at [path], its folders made: git's own merge
/// of a file, `git merge-file`, run as `<program> %O %A %B`, the result in
/// `%A`, exiting non-zero on a conflict.
Future<void> mergeFileProgram(String path) async {
  await File(path).create(recursive: true);
  await File(
    path,
  ).writeAsString('#!/bin/sh\nexec git merge-file -q "\$2" "\$1" "\$3"\n');
  final made = await Process.run('chmod', ['755', path]);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
}

/// Merges the files of [repository] that [files] matches, as `*` or
/// `lines.txt`, by the merge driver [driver], which runs [command]: its
/// config's `merge.<driver>.driver`, and its `info/attributes`'
/// `<files> merge=<driver>`, as yours in `~/.config/git`.
Future<void> mergeDriverIn(
  String repository, {
  required String driver,
  required String command,
  required String files,
}) async {
  await gitIn(repository, ['config', 'merge.$driver.driver', command]);
  final common = await gitIn(repository, [
    'rev-parse',
    '--path-format=absolute',
    '--git-common-dir',
  ]);
  await File('$common/info/attributes').create(recursive: true);
  await File(
    '$common/info/attributes',
  ).writeAsString('$files merge=$driver\n');
}

/// Runs git in [repository] with [args], reading no configuration of yours
/// or the machine's; its output, trimmed.
Future<String> gitIn(String repository, List<String> args) async {
  final ran = await Process.run('git', [
    '-C',
    repository,
    ...args,
  ], environment: scratchGit);
  if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  return '${ran.stdout}'.trim();
}
