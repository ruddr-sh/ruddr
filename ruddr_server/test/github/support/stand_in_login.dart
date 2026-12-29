// Your login, read from the GitHub its environment names, in a process of
// its own, as a server reads it once started (S618): GitHubClient.started
// over the process's environment, asking the gh named by its one argument.
// Prints the login, or the error that stopped it.
import 'dart:io';

import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/starts/starts.dart';

Future<void> main(List<String> arguments) async {
  final github = GitHubClient.started(
    Platform.environment,
    gh: arguments.single,
    log: stderr.writeln,
  );
  if (github == null) {
    stdout.write('no GitHub');
    return;
  }
  try {
    stdout.write(await github.login());
  } on Object catch (error) {
    stdout.write('failed: $error');
  } finally {
    github.close();
    // It asks gh through the server's spawner, which stays up for the next
    // run, and would keep this process open once it's done (S867).
    await Starts.here.close();
  }
}
