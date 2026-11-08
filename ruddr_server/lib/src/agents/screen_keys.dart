/// The keys the screen view presses (SPEC §12.3; the shell page's
/// emergency state, note 1): one per press.
library;

/// The keys that aren't characters, by hc's name, with the name a chat line
/// gives them.
const namedKeys = {
  'enter': 'Enter',
  'esc': 'Esc',
  'tab': 'Tab',
  'backspace': 'Backspace',
  'up': 'Up',
  'down': 'Down',
  'left': 'Left',
  'right': 'Right',
  'ctrl+c': 'Ctrl+C',
  // Claude's TUI cycles its modes with it.
  'shift+tab': 'Shift+Tab',
};

/// The punctuation `terminal.keys` types as itself. It types no other: it
/// refuses `?`, `!`, `"`, `~` and `+`, and `shift+` adds nothing to these
/// (hc 0.1.18).
const _punctuation = "-.,/';=[]`\\";

/// One press of [key], a character or one of [namedKeys]: hc's name for it,
/// and how a chat line names it ("You pressed Esc"). Null when hc can't
/// press it.
///
/// hc reads a letter as its key, whatever its case, so a capital goes as
/// `shift+` and the letter; a space goes as `space`.
({String hc, String shown})? pressOf(String key) {
  if (namedKeys[key] case final shown?) return (hc: key, shown: shown);
  if (key.length != 1) return null;
  final code = key.codeUnitAt(0);
  if (key == ' ') return (hc: 'space', shown: 'Space');
  if (code >= 0x41 && code <= 0x5a) {
    return (hc: 'shift+${key.toLowerCase()}', shown: '"$key"');
  }
  final typed =
      (code >= 0x61 && code <= 0x7a) ||
      (code >= 0x30 && code <= 0x39) ||
      _punctuation.contains(key);
  return typed ? (hc: key, shown: '"$key"') : null;
}
