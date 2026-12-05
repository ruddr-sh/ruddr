import '../agents/agent_program.dart';
import '../transcripts/adapter.dart' show leadingImagePlaceholders, lineForm;

/// How Up takes Claude's queued messages back into its box (S57;
/// QueuePulls): Up pulls every queued prompt back into the input, one
/// `popAll` line each, and Ctrl+U and Backspace, in pairs, clear it line
/// by line, and do nothing on an empty box (S57's probes).
final class ClaudeQueuePull implements QueuePull {
  const ClaudeQueuePull();

  @override
  String? boxOn(String screen) => claudeBox(screen);

  @override
  List<String> keysFor(int lines) => [
    'up',
    for (var i = 0; i < lines; i++) ...['ctrl+u', 'backspace'],
  ];
}

/// How Claude may lose the Enter of a message typed into it: while it
/// pastes a big image (L103), or after a paste that holds a Bidi_Control
/// character (S335). Either way it holds the message in its box.
final class ClaudeLostEnter implements LostEnter {
  const ClaudeLostEnter();

  /// [text] without its Bidi_Control characters: a paste holding any of
  /// them, U+061C, U+200E, U+200F, U+202A to U+202E or U+2066 to U+2069,
  /// loses the Enter after it, at rest or working, however long after it
  /// comes, and Claude's line keeps none of them
  /// (docs/probes/s335-probe.txt).
  @override
  String typable(String text) => text.replaceAll(_bidiControls, '');

  /// Whether `Pasting…` shows under its box, as it does while an image
  /// pastes (docs/probes/l103-probe.txt): below the box's closing rule,
  /// never in the box or the thread above it, which may quote it.
  @override
  bool pasting(String screen) {
    final lines = screen.split('\n');
    final rule = _rules(lines);
    if (rule.length < 2) return false;
    return lines.skip(rule.last + 1).any((line) => line.contains('Pasting…'));
  }

  /// Whether Claude's [screen] shows the message of [words] and [images]
  /// in its box, its Enter lost: no `Pasting…` under the box, which holds
  /// the message's `[Image #N]` for its images, then its words, or a paste
  /// of them, as it does once a paste ends (docs/probes/l103-probe.txt).
  /// A message with no images is its words alone, from the box's start.
  @override
  bool heldIn(String screen, String words, {int images = 0}) {
    if (pasting(screen)) return false;
    final box = claudeBox(screen);
    if (box == null) return false;
    var start = 0;
    if (images > 0) {
      final marks = leadingImagePlaceholders.matchAsPrefix(box);
      if (marks == null) return false;
      start = marks.end;
    }
    final rest = _flat(box.substring(start));
    final said = _flat(words);
    if (said.isEmpty) return images > 0 && rest.isEmpty;
    return rest.startsWith(said.length > 40 ? said.substring(0, 40) : said) ||
        rest.startsWith('[Pasted text #');
  }

  /// [text] with each run of white space as one space, and none at its
  /// ends: as Claude's box wraps it; and without what its box shows none
  /// of, as its line keeps none of it ([lineForm]).
  static String _flat(String text) =>
      lineForm(text).replaceAll(_spaces, ' ').trim();

  @override
  String get stillInBox =>
      'Claude\'s box still holds your message that wasn\'t sent: send it '
      'again, or clear it in its terminal';

  static final _spaces = RegExp(r'\s+');

  static final _bidiControls = RegExp(r'\p{Bidi_Control}', unicode: true);
}

/// Claude's hint in its empty box while messages are queued (2.1.322).
const _queueHint = 'Press up to edit queued messages';

/// The text in Claude's input box on [screen], as hc reads it (S57's
/// probe): the lines between the box's two rules, its `❯` and each line's
/// indent left out. Empty for an empty box, Claude's hint for its queue
/// included; null when the screen shows no box.
String? claudeBox(String screen) {
  final lines = screen.split('\n');
  final rules = _rules(lines);
  if (rules.length < 2) return null;
  final inside = lines.sublist(rules[rules.length - 2] + 1, rules.last);
  final first = inside.firstOrNull?.trimLeft();
  if (first == null || !first.startsWith('❯')) return null;
  final text = [
    first.substring(1),
    ...inside.skip(1),
  ].map((line) => line.trim()).join('\n').trim();
  return text == _queueHint ? '' : text;
}

/// The indexes of [lines] that are rules, as the two around Claude's box
/// are: a line of `─` ten or more long.
List<int> _rules(List<String> lines) {
  bool isRule(String line) {
    final text = line.trim();
    return text.length >= 10 && text.startsWith('─') && text.endsWith('─');
  }

  return [
    for (final (index, line) in lines.indexed)
      if (isRule(line)) index,
  ];
}
