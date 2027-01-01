/// GitHub on this machine, for a test's server (S618), the server's tests'
/// and the app's alike: it and what it imports take Dart's own libraries
/// alone, so the app's tests import it by its path.
library;

import 'dart:convert';
import 'dart:io';

import '../github/support/graphql_answers.dart' show answerTo, operationOf;
import '../github/support/graphql_pulls.dart' show graphqlRepository;
import 'executables.dart' show writeExecutable;

/// GitHub's API on a loopback port of its own, which a server started with
/// [environment] reads in GitHub's place (GitHubClient.standInVariable),
/// over a folder of JSON the test writes: each GET is answered with the
/// file of its path, its query aside, [put] there, and 404 Not Found, as
/// GitHub's, with none. A question of a named operation to `POST /graphql`,
/// as the list of a project's open PRs is read by, is answered of the same
/// PRs, issues and checks (S842; [graphqlRepository]). The bare repositories
/// beside it ([bareOf]) are where a PR's answer names its clone, so the
/// variable names both.
///
/// Its [gh] gives its token alone, and the API takes no other: a server
/// that asks another gh, such as the host's, fails in words that say so.
///
/// Gone with [close], its folder too.
final class GitHubStandIn {
  GitHubStandIn._(this._server, this.folder)
    : address = Uri(
        scheme: 'http',
        host: _server.address.host,
        port: _server.port,
      ) {
    _server.listen(_answer);
  }

  /// Starts one in a new scratch folder, its gh in it.
  static Future<GitHubStandIn> start() async {
    final folder = await Directory.systemTemp.createTemp('github-stand-in.');
    final standIn = GitHubStandIn._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      folder.path,
    );
    writeExecutable(standIn.gh, _gh);
    return standIn;
  }

  final HttpServer _server;

  /// Its folder: the API's JSON in `api/`, the bare repositories in
  /// `git/`, its gh in `bin/`.
  final String folder;

  /// Where it answers, `http://127.0.0.1:<port>`.
  final Uri address;

  /// The variable that names it to a server, as GitHubClient's
  /// `standInVariable`.
  static const variable = 'RUDDR_GITHUB';

  /// What a server's environment needs to read it: [variable] naming
  /// [address]. Its gh comes first on the server's PATH by [bin].
  Map<String, String> get environment => {variable: '$address'};

  /// The token its gh gives, and the only one its API takes.
  static const token = 'gho_github_stand_in';

  /// The folder of its gh, to go first on a server's PATH.
  String get bin => '$folder/bin';

  /// Its gh: `gh auth token --hostname github.com` prints [token].
  String get gh => '$bin/gh';

  /// The paths it was asked for, each with its query, in order.
  final asked = <String>[];

  /// Puts [json] as the answer at [path], a path of the API, as
  /// `/repos/acme/harbor/pulls/4`.
  Future<void> put(String path, Object? json) async {
    final file = File(_fileOf(path));
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(json));
  }

  /// Puts the picture [bytes] at the address it returns, [name] in its path,
  /// which opens it to whoever has it, as GitHub's own do (S1037).
  Uri putPicture(String name, List<int> bytes) {
    _pictures['/pictures/$name'] = bytes;
    return address.resolve('/pictures/$name');
  }

  final _pictures = <String, List<int>>{};

  /// The bare repository of [repository], as `acme/harbor`, made at its
  /// first ask: the clone a PR's answer names, by this path.
  Future<String> bareOf(String repository) async {
    final path = '$folder/git/$repository.git';
    if (!Directory(path).existsSync()) {
      await Directory(path).create(recursive: true);
      final made = await Process.run('git', ['init', '-q', '--bare', path]);
      if (made.exitCode != 0) throw StateError('git init: ${made.stderr}');
    }
    return path;
  }

  /// Stops it and takes its folder away.
  Future<void> close() async {
    await _server.close(force: true);
    await Directory(folder).delete(recursive: true);
  }

  String _fileOf(String path) => '$folder/api$path.json';

  Future<void> _answer(HttpRequest request) async {
    final response = request.response..headers.contentType = ContentType.json;
    asked.add(
      request.uri.hasQuery
          ? '${request.uri.path}?${request.uri.query}'
          : request.uri.path,
    );
    if (_pictures[request.uri.path] case final picture?) {
      response.add(picture);
      return response.close();
    }
    final file = File(_fileOf(request.uri.path));
    if (request.headers.value('authorization') != 'Bearer $token') {
      response
        ..statusCode = HttpStatus.unauthorized
        ..write(
          jsonEncode({
            'message':
                'Bad credentials: not the GitHub stand-in\'s token, so the '
                'server asked another gh than the stand-in\'s',
          }),
        );
    } else if (await _graphqlOf(request) case final answer?) {
      response.write(jsonEncode(answer));
    } else if (request.method != 'GET' ||
        request.uri.pathSegments.contains('..') ||
        !file.existsSync()) {
      response
        ..statusCode = HttpStatus.notFound
        ..write(jsonEncode({'message': 'Not Found'}));
    } else {
      response.write(await file.readAsString());
    }
    await response.close();
  }

  /// GraphQL's answer to [request], when it asks a question of a named
  /// operation; null for any other.
  Future<Map<String, Object?>?> _graphqlOf(HttpRequest request) async {
    if (request.method != 'POST' || request.uri.path != '/graphql') return null;
    final asked = jsonDecode(await utf8.decodeStream(request)) as Map;
    final question = asked['query']! as String;
    if (operationOf(question) == null) return null;
    final (:data, :errors, points: _) = answerTo(
      question,
      variables: (asked['variables']! as Map).cast(),
      root: {
        'repository': (Map<String, Object?> args) =>
            _repositoryOf('${args['owner']}/${args['name']}'),
      },
    );
    return {'data': data, if (errors.isNotEmpty) 'errors': errors};
  }

  /// [repository], by its full name, as GraphQL holds it, from its JSON that was
  /// [put]; null for one with none.
  Map<String, Object?>? _repositoryOf(String repository) {
    final api = '/repos/$repository';
    if (!Directory('$folder/api$api').existsSync()) return null;
    Object? at(String path) => switch (File(_fileOf('$api/$path'))) {
      final file when file.existsSync() => jsonDecode(file.readAsStringSync()),
      _ => null,
    };
    List<Object?> under(String path, String list) => switch (at(path)) {
      final Map<String, Object?> held => held[list]! as List<Object?>,
      _ => const [],
    };
    return graphqlRepository(
      repository: repository,
      pulls: {
        for (final pull in at('pulls') as List<Object?>? ?? const [])
          if (pull case {'number': final int number})
            number: pull as Map<String, Object?>,
      },
      issue: (number) => at('issues/$number') as Map<String, Object?>?,
      list: (path) => at(path) as List<Object?>? ?? const [],
      runs: (head) => under('commits/$head/check-runs', 'check_runs'),
      statuses: (head) => under('commits/$head/status', 'statuses'),
      branch: (_) => null,
    );
  }

  static const _gh =
      '''#!/bin/sh
# The GitHub stand-in's gh (S618): its own token alone.
if [ "\$*" != "auth token --hostname github.com" ]; then
  echo "the GitHub stand-in's gh: unexpected arguments: \$*" >&2
  exit 2
fi
echo $token
''';
}
