/// Claude's screens at its usage limit (S182), built from Claude Code
/// 2.1.331's own strings, since no live run meets a usage limit on demand
/// (test/contract/kits/README.md): none of them is a recording. Once an
/// agent's screen read through hc shows the question, its recording
/// replaces them.
library;

/// Claude's options at its limit, in its own words.
const stopAndWait = 'Stop and wait for limit to reset';
const waitHere = 'Wait here, then continue automatically when the limit resets';
const upgradePlan = 'Upgrade your plan';
const switchToCredits = 'Switch to usage credits';

/// Claude's screen as its usage limit stopped its turn and asks what to
/// do: its banner and the limit's line, [said], then its question, "What
/// do you want to do?", over [options] in their order, numbered from 1,
/// the first focused, and the question's foot.
String claudeLimitScreen(
  List<String> options, {
  String said = '● You\'ve hit your limit · resets 7:30pm',
}) => [
  ..._banner,
  said,
  '',
  '─' * 80,
  ' What do you want to do?',
  '',
  for (final (index, option) in options.indexed)
    '${index == 0 ? ' ❯ ' : '   '}${index + 1}. $option',
  '',
  ' Enter to confirm · Esc to cancel',
].join('\n');

/// Claude's screen once it took "Wait here, then continue automatically":
/// its words of it, and its prompt, its foot saying it goes on at the
/// reset.
String claudeHeldScreen() => [
  ..._banner,
  '● You\'ve hit your limit · resets 7:30pm',
  '',
  '  ⎿  Claude Code will continue automatically when your usage limit '
      'resets. Keep this session open; it may still pause for permission '
      'prompts.',
  '',
  '─' * 80,
  '❯ ',
  '─' * 80,
  '  Usage limit reached · limit resets 7:30pm',
  '  Continuing automatically at 7:30pm · Esc to cancel',
].join('\n');

/// Claude's screen once it took "Stop and wait for limit to reset": its
/// prompt again, with nothing to go on with.
String claudePromptScreen() => [
  ..._banner,
  '● You\'ve hit your limit · resets 7:30pm',
  '',
  '─' * 80,
  '❯ ',
  '─' * 80,
].join('\n');

const _banner = [
  '',
  ' ▐▛███▛█   Claude Code v2.1.331',
  '▝▜██████▀  Opus 5.5 with high effort · Claude Max',
  ' ▝▝   ▝▝   ~/code/ruddr',
  '',
  '❯ Run the code view\'s tests again with the fold as real rows.',
  '',
];
