/// The keys the screen view presses (SPEC §12.3; the shell page's
/// emergency state, note 1): one per press.
library;

/// The keys that aren't characters, by hc's name.
const namedKeys = {
  'enter',
  'esc',
  'tab',
  'backspace',
  'up',
  'down',
  'left',
  'right',
  'ctrl+c',
  // Claude's TUI cycles its modes with it.
  'shift+tab',
};

/// The punctuation `terminal.keys` types as itself. It types no other: it
/// refuses `?`, `!`, `"`, `~` and `+`, and `shift+` adds nothing to these
/// (hc 0.1.18).
const _punctuation = "-.,/';=[]`\\";

/// hc's name for one press of [key], a character or one of [namedKeys];
/// null when hc can't press it. No line tells a press (the owner,
/// 2026-11-11).
///
/// hc reads a letter as its key, whatever its case, so a capital goes as
/// `shift+` and the letter; a space goes as `space`.
String? pressOf(String key) {
  if (namedKeys.contains(key)) return key;
  if (key.length != 1) return null;
  final code = key.codeUnitAt(0);
  if (key == ' ') return 'space';
  if (code >= 0x41 && code <= 0x5a) return 'shift+${key.toLowerCase()}';
  final typed =
      (code >= 0x61 && code <= 0x7a) ||
      (code >= 0x30 && code <= 0x39) ||
      _punctuation.contains(key);
  return typed ? key : null;
}
