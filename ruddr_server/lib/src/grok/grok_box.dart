import '../agents/ruled_box.dart' show boxText;

/// The text in Grok's input box on [screen], as hc reads it (S661's look at
/// 2.0.25): the lines in the last frame it draws, `╭` to `╰`, its `❯`, its
/// sides and each line's indent left out. Empty for an empty box; null when
/// that frame is no box, or the screen shows none, as under a dialog.
String? grokBox(String screen) {
  final lines = [for (final line in screen.split('\n')) line.trim()];
  final end = lines.lastIndexWhere((line) => line.startsWith('╰'));
  if (end < 0) return null;
  final start = lines.lastIndexWhere((line) => line.startsWith('╭'), end);
  final inside = [
    for (final line in lines.sublist(start + 1, end))
      line.replaceFirst(RegExp(r'^│'), '').replaceFirst(RegExp(r'│$'), ''),
  ];
  if (start < 0 || !(inside.firstOrNull?.trimLeft().startsWith('❯') ?? false)) {
    return null;
  }
  return boxText(inside);
}
