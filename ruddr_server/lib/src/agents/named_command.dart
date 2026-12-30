import '../transcripts/adapter.dart' show oneLine;

/// [command], one an agent ran, as a line of Ruddr's names it (S866): as the
/// agent wrote it, its first line, cut to [namedLength], with `…` in place of
/// each secret's value it holds. A variable that holds one, as `$GH_TOKEN`,
/// says nothing of it and stays.
String namedCommand(String command) =>
    oneLine(_withoutSecrets(command), max: namedLength);

/// The most characters of a command that a line names.
const namedLength = 80;

String _withoutSecrets(String command) {
  var shown = command;
  for (final secret in _told) {
    shown = shown.replaceAllMapped(secret, (match) => '${match[1]}…');
  }
  return shown.replaceAll(_shaped, '…');
}

/// What a name holds that tells its value is a secret.
const _secretName =
    '(?:token|secret|passwords?|passwd|passphrase|credentials?|'
    'api[-_]?key|access[-_]?key|private[-_]?key|auth[-_]?key)';

/// A value: quoted or bare, but for a variable's.
const _value = r'''(?!["']?\$)(?:"[^"]*"|'[^']*'|[^\s"';&|]+)''';

/// The secrets something beside them tells, each after what stays of it (1).
final _told = [
  // `GH_TOKEN=…`, and `--password=…` or `--api-key …`.
  RegExp('(\\b\\w*$_secretName\\w*=)$_value', caseSensitive: false),
  RegExp(
    '(--?[\\w-]*$_secretName(?:=|\\s+))(?!-)$_value',
    caseSensitive: false,
  ),
  // `Authorization: Bearer …`, `X-Api-Key: …`.
  RegExp(
    '(\\b(?:proxy-)?authorization:\\s*(?:(?:bearer|basic|token)\\s+)?)'
    r'''(?!["']?\$)[^\s"']+''',
    caseSensitive: false,
  ),
  RegExp(
    '(\\b[\\w-]*$_secretName:\\s*)'
    r'''(?!["']?\$)[^\s"']+''',
    caseSensitive: false,
  ),
  // `https://name:…@host`, `curl -u name:…`.
  RegExp(r'(://[^\s/:@]+:)(?!\$)[^\s/@]+(?=@)'),
  RegExp(r'''((?:^|\s)(?:-u|--user)[=\s]\s*["']?[^\s:"']+:)(?!\$)[^\s"']+'''),
];

/// The secrets their own shape tells: the keys and tokens of the services
/// that mark theirs, and a JSON web token.
final _shaped = RegExp(
  r'\b(?:'
  r'sk-[\w-]{16,}|[srw]k_(?:live|test)_\w{16,}|whsec_\w{16,}|'
  r'gh[pousr]_\w{20,}|github_pat_\w{20,}|glpat-[\w-]{16,}|'
  r'xox[a-z]-[\w-]{10,}|(?:AKIA|ASIA)[A-Z0-9]{16}|AIza[\w-]{30,}|'
  r'npm_\w{30,}|hf_\w{30,}|'
  r'eyJ[\w-]{8,}\.eyJ[\w-]{8,}\.[\w-]+'
  r')',
);
