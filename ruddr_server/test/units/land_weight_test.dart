import 'dart:io';

import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// A land's commands run at a low CPU weight (S155), so the server and
/// your devices go first while its checks run: in a scope of the user's
/// systemd weighing 20, else ten nicer than the server.
void main() {
  /// The script that prints the CPU weight of the cgroup it runs in, then
  /// its niceness.
  const weighed =
      r'cat "/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)/cpu.weight"; '
      r"cut -d' ' -f19 /proc/self/stat";

  test(
    'Given a land whose commands run in a scope of the user\'s systemd, '
    'when it runs a command, '
    'then the command\'s cgroup weighs 20.',
    () async {
      final folder = (await scratchFolder()).path;

      final ran = await Landing(
        lowered: Landing.inScope,
      ).run(folder, weighed, []);

      expect((ran.exit, ran.tail.split('\n').first), (0, '20'));
    },
  );

  test(
    'Given a land whose commands run under nice, '
    'when it runs a command, '
    'then the command runs ten nicer than the server, at most 19.',
    () async {
      final folder = (await scratchFolder()).path;
      // Its niceness, the 19th field, the 17th after its name's parenthesis.
      final stat = File('/proc/self/stat').readAsStringSync();
      final server = int.parse(
        stat.substring(stat.lastIndexOf(')') + 2).split(' ')[16],
      );

      final ran = await Landing(
        lowered: Landing.niced,
      ).run(folder, weighed, []);

      expect(
        (ran.exit, ran.tail.split('\n').last),
        (
          0,
          '${(server + 10).clamp(0, 19)}',
        ),
      );
    },
  );
}
