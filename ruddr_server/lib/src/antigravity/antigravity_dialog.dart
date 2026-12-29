import '../agents/ruled_box.dart';

/// How Ruddr answers Antigravity's own Allow? dialog (S259;
/// other-agents/p12 A), by the options its screen shows, each by its
/// number, which chooses it alone (S259's probe): a command's, "1. Yes, run
/// command", then its other yeses, then "4. No, cancel"; a file's, "1. Yes,
/// allow access" and "2. No, deny access".
///
/// Allow chooses the first option that begins "Yes", deny the first that
/// begins "No", each by its number, read from the last list of numbered
/// options on the screen; a screen that shows no such option takes no key.
/// A deny's words go in after it, at its "What should Antigravity CLI do
/// instead?", which takes an empty line to skip.
final class AntigravityDialog {
  const AntigravityDialog();

  /// A numbered option, after the mark that rests on it, if any.
  static final _option = RegExp(r'^\s*(?:[^\w\s]\s*)?(\d)\.\s+(\S.*?)\s*$');

  /// The key, by hc's name, that answers the dialog open at [screen]'s
  /// foot as [allow] says; null when it shows no option for that answer.
  String? keyOn(String screen, {required bool allow}) {
    final wanted = allow ? RegExp(r'^Yes\b') : RegExp(r'^No\b');
    for (final (number, words) in _optionsOn(screen)) {
      if (wanted.hasMatch(words)) return number;
    }
    return null;
  }

  /// The last list of numbered options on [screen], in order: the lines
  /// that number them, from 1, with nothing but blank lines between. Its
  /// dialog takes its input box's place, so a list in the box or above it is
  /// words, yours or its own, and no dialog's (S661).
  static List<(String, String)> _optionsOn(String screen) {
    final lines = screen.split('\n');
    final from = switch (ruledBoxIn(lines, pointer: '>')) {
      final box? => box.end,
      null => 0,
    };
    for (var end = lines.length - 1; end >= from; end--) {
      if (_option.firstMatch(lines[end]) == null) continue;
      final options = <(String, String)>[];
      for (var i = end; i >= 0; i--) {
        final line = lines[i];
        if (line.trim().isEmpty) continue;
        final match = _option.firstMatch(line);
        if (match == null) break;
        options.insert(0, (match[1]!, match[2]!));
        if (match[1] == '1') return options;
      }
      return const [];
    }
    return const [];
  }
}

/// The keys that a dialog, a menu or a panel of Antigravity's names on the
/// screen's last line (S752's probe of 1.6.4): `Keyboard: ↑/↓ Navigate  esc
/// Close`, `↑/↓ Navigate · tab Amend`.
final _keys = RegExp('^(?:Keyboard: )?(?:↑/↓|←/→)');

/// Whether a dialog, a menu or a panel of Antigravity's stands on [screen],
/// which takes what's typed: many are drawn under its box, empty there. The
/// commands it lists under a box that begins with `/` are none, their last key
/// `tab Complete`: the box takes words still.
bool antigravityPanelOn(String screen) {
  final last = screen.trimRight().split('\n').last.trimLeft();
  return _keys.hasMatch(last) && !last.endsWith('tab Complete');
}

/// What Antigravity's box reads once it knows no command of the name in it,
/// which it keeps there (S752's probe).
const _unknown = 'Unknown command: ';

/// The text in Antigravity's input box on [screen], as hc reads it (S661's
/// look at 1.6.3; [ruledBox]): a command it doesn't know, out of the words it
/// answers it with. Null when the screen shows no box, or something of its own
/// stands under it ([antigravityPanelOn]).
String? antigravityBox(String screen) {
  if (antigravityPanelOn(screen)) return null;
  final text = ruledBox(screen, pointer: '>');
  return text != null && text.startsWith(_unknown)
      ? text.substring(_unknown.length)
      : text;
}
