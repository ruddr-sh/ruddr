import 'dart:async';

import 'fake_terminals.dart';

/// What an agent took as Enter went in: a command by its name, and its words;
/// or a message, whose [command] is null.
typedef Taken = ({String? command, String words});

/// An agent's input box that folds a long paste into a mark of its own, as
/// Claude's, Codex's and Antigravity's do (S786's probe): the command an Enter
/// runs is the one the box shows, so a paste folded whole holds none, and its
/// words are its pastes' own (mechanics only).
final class FoldingBox {
  /// The box of every agent on [terminals], which folds a paste that [folds],
  /// into [mark] of its own, on its agent's [screen], and keeps what an Enter
  /// gives it where [keeps] says that Enter is lost. What it lets go,
  /// [takes] takes.
  FoldingBox(
    FakeTerminals terminals, {
    required bool Function(String paste) folds,
    required String Function(String paste) mark,
    required String Function(String box) screen,
    bool Function(Taken taken)? keeps,
    FutureOr<void> Function(String terminal, Taken taken)? takes,
  }) {
    String shown() => [
      for (final paste in pastes) folds(paste) ? mark(paste) : paste,
    ].join();
    terminals
      ..onPaste = (terminal, words) {
        pastes.add(words);
        terminals.screens[terminal] = screen(shown());
      }
      ..answeringSend = (terminal, text) async {
        // hc's own send pastes all it's given as one.
        if (pastes.isEmpty) pastes.add(text);
        final whole = pastes.join();
        final named = RegExp(r'^/([\w:]+)\s+').firstMatch(shown());
        final taken = (
          command: named?[1],
          words: whole.substring(named?.end ?? 0).trim(),
        );
        if (keeps?.call(taken) ?? false) {
          terminals.screens[terminal] = screen(shown());
          return;
        }
        pastes.clear();
        terminals.screens[terminal] = screen('');
        took.add(taken);
        await takes?.call(terminal, taken);
      };
  }

  /// The pastes in its box now, in order.
  final pastes = <String>[];

  /// What its agent took, in order.
  final took = <Taken>[];
}
