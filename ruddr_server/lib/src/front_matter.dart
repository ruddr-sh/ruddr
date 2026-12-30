import 'dart:convert';

/// The lines between the two `---` that a skill's or a role's file starts
/// with, and its body after them, trimmed; null for a file with none, or whose
/// second `---` is missing. Its lines may end as Windows ends them.
({List<String> lines, String body})? frontMatterOf(String text) {
  if (!opensFrontMatter(text)) return null;
  final lines = const LineSplitter().convert(text);
  final end = lines.indexWhere((line) => line.trimRight() == '---', 1);
  return end < 0
      ? null
      : (
          lines: lines.sublist(1, end),
          body: lines.sublist(end + 1).join('\n').trim(),
        );
}

/// Whether [text] starts with front matter, closed or not.
bool opensFrontMatter(String text) =>
    const LineSplitter().convert(text).firstOrNull?.trimRight() == '---';
