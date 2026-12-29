import 'review_repos.dart';

/// Names [repository]'s remote [name] by [address], as
/// `https://github.com/acme/app.git`, with a bare repository of its own in
/// its place, so that a push or a fetch there goes as on GitHub, with no
/// network. Returns the bare repository's path.
Future<String> remoteAt(
  String repository,
  String address, {
  String name = 'origin',
}) async {
  final bare = await bareRepository();
  await gitIn(repository, ['remote', 'add', name, address]);
  await gitIn(repository, ['config', 'url.$bare.insteadOf', address]);
  return bare;
}

/// Commits [messages] on [branch] of [repository], in their order, an hour
/// apart, each writing a file of its own. Returns their hashes.
Future<List<String>> commitEach(
  String repository,
  List<String> messages, {
  required String branch,
}) async => [
  for (final (at, message) in messages.indexed)
    await commitChanges(
      repository,
      message,
      branch: branch,
      at: '2026-12-26T${10 + at}:00:00Z',
      files: {'lib/${message.split(' ').last}.dart': numberedLines(3)},
    ),
];
