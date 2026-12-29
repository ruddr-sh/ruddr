import '../agents/ruled_box.dart' show boxText;

/// Codex's hint in its empty box.
const _hint = 'Ask Codex to do anything';

/// What ends the last line of a menu or a panel of Codex's, which stands in
/// place of its box: `enter select · esc back`, `esc close`.
final _closes = RegExp(r'\besc (?:back|cancel|close)\b');

/// The stars Codex's persistent mode moves over its box and the rows around
/// it, each a dot of braille.
final _stars = RegExp('[\u2800-\u28FF]');

/// The text in Codex's input box on [screen], as hc reads it (S752's probe):
/// from the last line `›` opens, each line of it indented under that one, to
/// the blank line above its status line, `›` and each line's indent left out.
/// Empty for an empty box, its hint alone; null when the screen shows none,
/// under a menu or a panel ([_closes]), or with other text at the margin after
/// that `›`, your message in its thread.
String? codexBox(String screen) {
  final lines = screen.replaceAll(_stars, ' ').trimRight().split('\n');
  if (_closes.hasMatch(lines.last)) return null;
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
