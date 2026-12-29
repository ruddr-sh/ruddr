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

/// Antigravity's screen with the panel its `/context` opens, as hc reads it
/// (S752's probe of 1.6.4): under its input box, which stays there, empty.
final antigravityPanel = [
  antigravityScreen(''),
  '└ Context Usage',
  '◉ ◉ □ □ □ □ □ □     Gemini Hydrogen (Low) · 19.9k/512.0k tokens (3.9%)',
  '',
  'Related: /artifact · /skill · /rewind',
  '  ↑/↓ Scroll · pgup/pgdown Page · ctrl+end Bottom · ctrl+home Top · esc Close',
].join('\n');

/// Codex's screen as hc reads it (S752's probe of 0.180.0), its input box
/// holding [box]: `›` and the box's first line, or Codex's own hint for an
/// empty one, each further line indented, over its status line and its keys.
String codexScreen(String box) {
  final [first, ...rest] = (box.isEmpty ? 'Ask Codex to do anything' : box)
      .split('\n');
  return [
    '  >_ OpenAI Codex (v0.180.0)',
    '',
    '• Ready.',
    '',
    '› $first',
    for (final line in rest) line.isEmpty ? '' : '  $line',
    '',
    '  GPT-6 Luna low · Context 0% used',
    '  ← for agents · ? for shortcuts',
  ].join('\n');
}

/// Codex's screen with the panel its `/status` opens in its box's place, as
/// hc reads it (S752's probe of 0.180.0).
const codexPanel = '''
  >_ OpenAI Codex (v0.180.0)

• Ready.

  >_ Session status

   Overview   Configuration   Session

  Model:               GPT-6 Luna (reasoning low, summaries auto)

  ←/→ tabs · ↑/↓/j/k select · c copy all · u usage settings · esc close''';
