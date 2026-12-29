import '../agents/ruled_box.dart' show boxText;

/// Codex's hint in its empty box.
const _hint = 'Ask Codex to do anything';

/// What parts the keys a line of Codex's names: ` · `, ` | ` or a wide space.
final _between = RegExp(r'\s+[·|]\s+|\s{2,}');

/// A key of a menu or a panel of Codex's and what it does there, among those
/// a line of its names: `esc back`, `enter resume`, `←/esc command center`,
/// `q close`, `Press enter to confirm or esc to go back`, or `esc` alone where
/// a narrow line breaks. Its box's own hints say it otherwise: `esc again to
/// edit previous message`, `esc latest`, `tab to queue message`, `esc to
/// interrupt`.
final _panelKey = RegExp(
  r'^(?:│\s*)?(?:'
  r'(?:\S+/)?(?:esc|enter|↵|q)(?:/\S+)? (?!(?:to|for|again|twice|esc|latest)\b)\S'
  r'|(?:press )?(?:enter .* or )?(?:esc|q) to (?!interrupt|dismiss|edit)'
  r'|press enter to |enter to submit|esc$'
  r')',
  caseSensitive: false,
);

/// Whether [line] names the keys of a menu or a panel of Codex's.
bool _namesPanelKeys(String line) =>
    line.trim().split(_between).any(_panelKey.hasMatch);

/// What the line under Codex's box says while no menu and no panel is open.
const _keysHint = '? for shortcuts';

/// The choice a menu of Codex's stands at.
final _choice = RegExp(r'^\s+› ');

/// Whether [screen] shows a menu or a panel of Codex's (S775): one that takes
/// its box's place or stands beside it, as `/status`, `/goal`, `/resume` and
/// `/diff`, its keys on the screen's last lines; or a menu over its thread, the
/// box still drawn under it, as `/archive`, its keys a few lines under the
/// choice it stands at.
bool codexPanelOn(String screen) {
  final lines = screen.trimRight().split('\n');
  if (_foot(lines).any(_namesPanelKeys)) return true;
  if (lines.last.contains(_keysHint)) return false;
  return lines.indexed.any(
    (it) =>
        _namesPanelKeys(it.$2) &&
        lines
            .sublist(it.$1 < 8 ? 0 : it.$1 - 8, it.$1)
            .any((line) => _choice.hasMatch(line)),
  );
}

/// The choice Ruddr makes at a question Codex asks of its goal, by its [title]
/// (S534; goals.md, *A resume brings each back as it ran*): a goal paused stays
/// so, as nobody asked for it to go on, unless Ruddr [resumes] it, as one its
/// account's limit stopped, once that's over; and the goal Ruddr just set
/// ([replaces]) takes the place of the one that stood. Null for any other line,
/// and for a goal you set in its terminal.
String? _goalAnswer(
  String title, {
  required bool resumes,
  required bool replaces,
}) => switch (title) {
  'Resume paused goal?' => resumes ? 'Resume goal' : 'Leave paused',
  'Replace goal?' when replaces => 'Replace current goal',
  _ => null,
};

/// A choice of a menu of Codex's: its number, which picks it, and its words.
final _numbered = RegExp(r'^(?:› )?(\d)\. (.*)$');

/// The keys that answer the question of its goal's Codex asks on [screen]
/// ([_goalAnswer]); null when it asks none Ruddr answers (0.180's screens). The
/// goal's own words stand between its title and its choices.
List<String>? codexGoalAnswer(
  String screen, {
  bool resumes = false,
  bool replaces = false,
}) {
  if (!codexPanelOn(screen)) return null;
  String? answerTo(String line) =>
      _goalAnswer(line, resumes: resumes, replaces: replaces);
  final lines = [for (final line in screen.split('\n')) line.trim()];
  final asked = lines.lastIndexWhere((line) => answerTo(line) != null);
  if (asked < 0) return null;
  final answer = answerTo(lines[asked])!;
  for (final line in lines.skip(asked + 1)) {
    if (_numbered.firstMatch(line) case final choice?
        when choice[2]!.startsWith(answer)) {
      return [choice[1]!];
    }
  }
  return null;
}

/// The last of [lines], three at most, with no blank one among them: where a
/// menu or a panel of Codex's names its keys, on two of them in a narrow
/// terminal, or under a wide list as `/resume`'s.
Iterable<String> _foot(List<String> lines) =>
    lines.reversed.takeWhile((line) => line.trim().isNotEmpty).take(3);

/// The stars Codex's persistent mode moves over its box and the rows around
/// it, each a dot of braille.
final _stars = RegExp('[\u2800-\u28FF]');

/// The text in Codex's input box on [screen], as hc reads it (S752's probe):
/// from the last line `›` opens, each line of it indented under that one, to
/// the blank line above its status line, `›` and each line's indent left out.
/// Empty for an empty box, its hint alone; null when the screen shows none,
/// under a menu or a panel, or with other text at the margin after
/// that `›`, your message in its thread.
String? codexBox(String screen) {
  final lines = screen.replaceAll(_stars, ' ').trimRight().split('\n');
  if (_foot(lines).any(_namesPanelKeys)) return null;
  final first = lines.lastIndexWhere(
    (line) => line.trim().isNotEmpty && !line.startsWith('  '),
  );
  if (first < 0 || !lines[first].startsWith('›')) return null;
  final last = lines.lastIndexWhere((line) => line.trim().isEmpty);
  final text = boxText(
    lines.sublist(first, last > first ? last : lines.length),
  );
  return text == _hint ? '' : text;
}
