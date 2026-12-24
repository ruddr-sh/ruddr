/// Claude Code's select, as its screen shows it (S226): the options of a
/// question it asks in its own terminal, one to a line, the focused one
/// behind its pointer, each with its number where it shows one, as its
/// tool prompts and its limit's question do, or none, as its trust
/// dialog's (2.1.332, whose digits choose nothing).
library;

import 'claude_box.dart';

/// One option of Claude's select: its [number] where it shows one, its
/// [words], and whether its pointer rests on it.
typedef ClaudeOption = ({int? number, String words, bool focused});

/// Claude's select open at a screen's foot ([openOn]): its options in
/// order, and the lines under them, its hints, as "Esc to cancel".
final class ClaudeSelect {
  const ClaudeSelect._(this.options, this.below);

  /// The pointer Claude draws on its focused option.
  static const pointer = '❯';

  /// An option's line: Claude's pointer or none, its number and a dot or
  /// none, then its words.
  static final _option = RegExp(r'^\s*(❯\s*)?(?:([1-9])\.\s+)?(\S.*?)\s*$');

  /// Its options, in the order they show.
  final List<ClaudeOption> options;

  /// The lines under its last option, as the screen shows them.
  final List<String> below;

  /// Where its pointer rests among [options]; null when on none.
  int? get focused {
    final at = options.indexWhere((option) => option.focused);
    return at < 0 ? null : at;
  }

  /// [line] as one of a select's options, its words and its number where
  /// it shows one; null for a line with no words.
  static ClaudeOption? optionOf(String line) {
    final match = _option.firstMatch(line);
    if (match == null) return null;
    return (
      number: switch (match[2]) {
        final number? => int.parse(number),
        null => null,
      },
      words: match[3]!,
      focused: match[1] != null,
    );
  }

  /// The select open at [screen]'s foot, Claude's as hc reads it: around
  /// the last line its pointer begins, each line whose words begin where
  /// that one's do, a line indented deeper being its option's own, until
  /// one that isn't; null when the screen shows no pointer with words
  /// after it, or that one is Claude's input box's own, whose words are
  /// yours, whatever they say (S661).
  static ClaudeSelect? openOn(String screen) {
    final lines = screen.trimRight().split('\n');
    final at = lines.lastIndexWhere(
      (line) => line.trimLeft().startsWith(pointer),
    );
    if (at < 0) return null;
    if (claudeBoxIn(lines) case (
      :final first,
      :final end,
    ) when first <= at && at < end) {
      return null;
    }
    final column = lines[at].indexOf(pointer);
    final after = lines[at].substring(column + pointer.length);
    final words = after.length - after.trimLeft().length;
    if (after.trim().isEmpty) return null;
    final start = column + pointer.length + words;
    // An option's line: blank to its pointer's column, its pointer or a
    // blank there, blank to its words, then its words.
    bool option(String line) =>
        line.length > start &&
        line.substring(0, column).trim().isEmpty &&
        (line.startsWith(pointer, column) || line[column] == ' ') &&
        line.substring(column + 1, start).trim().isEmpty &&
        line[start] != ' ';
    bool deeper(String line) =>
        line.trim().isNotEmpty &&
        line.length > start &&
        line.substring(0, start + 1).trim().isEmpty;
    var first = at;
    for (var i = at - 1; i >= 0; i--) {
      if (option(lines[i])) {
        first = i;
      } else if (!deeper(lines[i])) {
        break;
      }
    }
    var last = at;
    for (var i = at + 1; i < lines.length; i++) {
      if (option(lines[i])) {
        last = i;
      } else if (!deeper(lines[i])) {
        break;
      }
    }
    return ClaudeSelect._(
      [
        for (final line in lines.sublist(first, last + 1))
          if (option(line)) ?optionOf(line),
      ],
      lines.sublist(last + 1),
    );
  }
}
