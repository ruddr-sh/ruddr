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
  /// [takes] takes. One that [attaches] images, as Claude's does (S790's
  /// probe), takes each path alone on its line out of a paste, and puts its
  /// mark, `[Image #1]`, at that paste's start.
  FoldingBox(
    FakeTerminals terminals, {
    required bool Function(String paste) folds,
    required String Function(String paste) mark,
    required String Function(String box) screen,
    bool attaches = false,
    bool Function(Taken taken)? keeps,
    FutureOr<void> Function(String terminal, Taken taken)? takes,
  }) {
    var images = 0;
    ({String marks, String words}) drawn(String paste) {
      if (!attaches) return (marks: '', words: paste);
      final paths = _path.allMatches(paste).length;
      return (
        marks: [for (var n = 0; n < paths; n++) '[Image #${++images}] '].join(),
        words: paths == 0 ? paste : paste.replaceAll(_path, '').trimRight(),
      );
    }

    String of({required bool folded}) {
      images = 0;
      return [
        for (final (:marks, :words) in [for (final each in pastes) drawn(each)])
          '$marks${folded && folds(words) ? mark(words) : words}',
      ].join();
    }

    String shown() => of(folded: true);
    terminals
      ..onPaste = (terminal, words) {
        pastes.add(words);
        terminals.screens[terminal] = screen(shown());
      }
      ..answeringSend = (terminal, text) async {
        // hc's own send pastes all it's given as one.
        if (pastes.isEmpty) pastes.add(text);
        final whole = of(folded: false);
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

  /// An image's path alone on its line, with the line break before it.
  static final _path = RegExp(r'(?:^|\n)/\S+\.png(?=\n|$)');

  /// The pastes in its box now, in order.
  final pastes = <String>[];

  /// What its agent took, in order.
  final took = <Taken>[];
}
