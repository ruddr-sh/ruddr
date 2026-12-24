import 'claude_select.dart';

/// How Ruddr answers Claude Code's own dialog, Allow?'s dialog card (S31;
/// S226), by the options its screen shows (ClaudeSelect), never by where
/// its cursor rests: 2.1.332's trust dialog rests on "No, exit", first,
/// over "Yes, I trust this folder", and a tool's prompt, once its hook
/// gave up, on "Yes", over "Yes, and …" and "No", Esc its own cancel.
///
/// Allow chooses the option that agrees: "Yes" alone, else the first that
/// begins "Yes". Deny chooses the one that refuses, the first that begins
/// "No", where the cursor reaches it neither resting on nor crossing an
/// option that agrees, so a key lost on its way never makes it an Allow;
/// else it presses Esc where the dialog names Esc its cancel, "Esc to
/// cancel" under its options, as 2.1.332 writes it, or "esc to cancel", as
/// 2.1.358 does (S716), or "(esc)" on one. The keys move the cursor from
/// where it rests to that option, then press Enter. A dialog that shows
/// neither takes no key.
final class ClaudeDialog {
  const ClaudeDialog();

  /// An option that agrees.
  static final _agrees = RegExp(r'^Yes\b');

  /// An option that refuses.
  static final _refuses = RegExp(r'^No\b');

  /// A dialog's own words for Esc as its cancel, in capitals or not.
  static final _escCancels = RegExp(
    r'\besc to cancel\b|\(esc\)',
    caseSensitive: false,
  );

  /// The keys, by hc's names, that answer the dialog open at [screen]'s
  /// foot, Claude's as hc reads it, as [allow] says; null when it shows no
  /// option for that answer, or no cursor, so nothing is keyed blind.
  List<String>? keysOn(String screen, {required bool allow}) {
    final select = ClaudeSelect.openOn(screen);
    final at = select?.focused;
    if (select == null || at == null) return null;
    final options = select.options;
    if (allow) {
      final yes = options.indexWhere((option) => option.words == 'Yes');
      final to = yes >= 0
          ? yes
          : options.indexWhere((option) => _agrees.hasMatch(option.words));
      return to < 0 ? null : [..._moves(at, to), 'enter'];
    }
    final no = options.indexWhere((option) => _refuses.hasMatch(option.words));
    // Each option Enter could land on should a key be lost: where the
    // cursor rests, and each it crosses on its way to "No".
    bool crossesYes() {
      final (low, high) = no < at ? (no, at) : (at, no);
      for (var i = low; i <= high; i++) {
        if (i != no && _agrees.hasMatch(options[i].words)) return true;
      }
      return false;
    }

    if (no >= 0 && !crossesYes()) return [..._moves(at, no), 'enter'];
    final cancels =
        select.below.any(_escCancels.hasMatch) ||
        options.any((option) => _escCancels.hasMatch(option.words));
    return cancels ? const ['esc'] : null;
  }

  /// The keys that move the cursor from option [from] to option [to].
  static List<String> _moves(int from, int to) => [
    for (var i = from; i < to; i++) 'down',
    for (var i = to; i < from; i++) 'up',
  ];
}
