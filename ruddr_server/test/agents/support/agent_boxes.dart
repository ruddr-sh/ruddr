/// Grok's screen as hc reads it (S661's look at 2.0.25), its input box
/// holding [box]: `❯` and the box's first line in its frame, each further
/// line indented, its keys under it.
String grokScreen(String box) {
  final [first, ...rest] = box.split('\n');
  String framed(String text) => '  │ ${text.padRight(40)} │';
  return [
    '   ◆ Running the long task… 2.3s',
    '',
    '  ╭${'─' * 42}╮',
    framed('❯ $first'),
    for (final line in rest) framed('  $line'),
    '  ╰${'─' * 42}╯',
    '  Enter:send  │  Shift+Enter/Alt+Enter:newline  │  Shift+Tab:mode',
  ].join('\n');
}

/// Antigravity's screen as hc reads it (S661's look at 1.6.3), its input
/// box holding [box]: `>` and the box's first line between its two rules,
/// each further line indented.
String antigravityScreen(String box) {
  final [first, ...rest] = box.split('\n');
  return [
    '● Running the long task.',
    '',
    '─' * 40,
    '> $first',
    for (final line in rest) '  $line',
    '─' * 40,
  ].join('\n');
}
