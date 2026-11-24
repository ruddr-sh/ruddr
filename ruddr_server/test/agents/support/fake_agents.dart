import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;

/// A stand-in for an agent that reports nothing, as one stuck on a
/// dialog, named [name] on [core]'s login shells' PATH: the scratch HOME's
/// `.profile` puts `$HOME/bin` first, as the owner's puts `~/.local/bin`
/// (D12). It stands for a hang, which no live run produces on demand
/// (test/contract/kits/README.md, What stays a stand-in); an agent that
/// talks is played from its kit's recorded terminal (Player.onPath).
Future<void> installSilentAgent(ScratchCore core, String name) async {
  final bin = await Directory('${core.home}/bin').create();
  await File('${core.home}/.profile').writeAsString(
    'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n',
  );
  final agent = File('${bin.path}/$name');
  await agent.writeAsString('#!/bin/sh\nexec sleep 300\n');
  await Process.run('chmod', ['+x', agent.path]);
}
