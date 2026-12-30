import 'dart:io';

import '../../bin/main.dart' as main_server;
import 'as_older.dart' as as_older;
import 'on_a_system.dart' as on_a_system;
import 'with_a_project.dart' as with_a_project;
import 'with_a_recovery_that_never_ends.dart' as with_a_recovery_held;
import 'with_a_shared_read.dart' as with_a_shared_read;
import 'with_all_servers.dart' as with_all_servers;
import 'with_long_reads_under_way.dart' as with_long_reads_under_way;

/// The whole servers the tests run as processes, each by its file, in one
/// program: `tool/test_build.sh` compiles it once for all of them, as each
/// alone takes five minutes of CPU to compile, and gives each out under its
/// file's own name (S821). A new one is a line here.
const servers = <String, Future<void> Function(List<String> args)>{
  'bin/main.dart': main_server.main,
  'test/fixtures/as_older.dart': as_older.main,
  'test/fixtures/on_a_system.dart': on_a_system.main,
  'test/fixtures/with_a_project.dart': with_a_project.main,
  'test/fixtures/with_a_recovery_that_never_ends.dart':
      with_a_recovery_held.main,
  'test/fixtures/with_a_shared_read.dart': with_a_shared_read.main,
  'test/fixtures/with_all_servers.dart': with_all_servers.main,
  'test/fixtures/with_long_reads_under_way.dart':
      with_long_reads_under_way.main,
};

/// Runs the server this program is named after, or, by a name none of them
/// has, the installed one's main.
Future<void> main(List<String> args) {
  final name = Platform.resolvedExecutable.split(Platform.pathSeparator).last;
  return (servers[servers.keys.firstWhere(
    (file) => file.endsWith('/$name.dart'),
    orElse: () => 'bin/main.dart',
  )]!)(args);
}
