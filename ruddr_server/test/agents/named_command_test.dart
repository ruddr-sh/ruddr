import 'package:ruddr_server/src/agents/named_command.dart';
import 'package:test/test.dart';

/// A command as a line of Ruddr's names it: as its agent wrote it, but for the
/// value of each secret it holds (S866). Every secret here is made up.
void main() {
  test(
    'Given `deploy --env staging --password "made up" --force`, '
    'when a line names it, '
    'then the password\'s value is out, and the rest stands.',
    () {
      final named = namedCommand(
        'deploy --env staging --password "made up" --force',
      );

      expect(named, 'deploy --env staging --password … --force');
    },
  );

  test(
    'Given a `curl` with a bearer token in its header, '
    'when a line names it, '
    'then the token is out, and its header and address stand.',
    () {
      final named = namedCommand(
        "curl -H 'Authorization: Bearer ${'a' * 40}' https://atlas.example/run",
      );

      expect(
        named,
        "curl -H 'Authorization: Bearer …' https://atlas.example/run",
      );
    },
  );

  test(
    'Given a `git push` to an address with a name and a password in it, '
    'when a line names it, '
    'then the password is out, and the name and the host stand.',
    () {
      final named = namedCommand(
        'git push https://tide:made-up-3@git.example/tide.git main',
      );

      expect(named, 'git push https://tide:…@git.example/tide.git main');
    },
  );

  test(
    'Given a command with a key that only its shape tells, '
    'when a line names it, '
    'then the key is out.',
    () {
      final key = 'sk-${'made-up' * 4}';

      final named = namedCommand('dart run harbor $key --dry');

      expect(named, 'dart run harbor … --dry');
    },
  );

  test(
    'Given a command whose token is a variable, as `\$API_TOKEN`, '
    'when a line names it, '
    'then it stands as it was written.',
    () {
      final named = namedCommand(
        r'publish --token $API_TOKEN --max-tokens 100',
      );

      expect(named, r'publish --token $API_TOKEN --max-tokens 100');
    },
  );
}
