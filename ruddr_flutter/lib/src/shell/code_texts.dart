import 'dart:async';

import 'package:flutter/foundation.dart';

import '../model/code_brackets.dart';
import '../model/code_grammar.dart';
import '../model/review.dart' show CodeTokens;

// A file's whole text at an end as the code reads it past the lines it shows
// (A152): what the scopes kept over the code draw their lines from, and what
// its brackets' depths are read over, the review's code and Files' alike.

/// A file's whole text: its [lines], their [tokens] as its grammar reads
/// them, by their numbers from 1, and its [brackets].
typedef CodeText = ({
  List<String> lines,
  CodeTokens tokens,
  CodeBrackets brackets,
});

/// The texts a code view read, by what names each, as a blob or a file's
/// hash, the latest [most] of them: each read once, its grammar's tokens on
/// another thread, before those nobody waits for ([CodeGrammar.readSoon]),
/// and told as each comes.
class CodeTexts extends ChangeNotifier {
  /// How many it keeps.
  static const most = 24;

  final _read = <Object, CodeText>{};
  final _reading = <Object>{};
  var _disposed = false;

  /// The text named [key], its [lines] in [grammar], once read; none
  /// before, its read begun. A text of no grammar has nothing to read: it
  /// stands at once, plain, its brackets uncoloured, and tells no one, as
  /// it's asked while the code builds.
  CodeText? of(Object key, List<String> lines, String? grammar) {
    final read = _read.remove(key);
    if (read != null) return _read[key] = read;
    if (grammar == null) return _plain(key, lines, const {});
    if (_reading.add(key)) unawaited(_readSoon(key, lines, grammar));
    return null;
  }

  /// The text named [key], its [lines], given only as it's first asked,
  /// with their grammar's [tokens] read already, as Files reads a file's
  /// whole (A134): its brackets read now, once; none for a text of no
  /// grammar, its [tokens] none, as the language's server's alone colour
  /// it.
  CodeText ofRead(
    Object key,
    List<String> Function() lines,
    CodeTokens? tokens,
  ) {
    final read = _read.remove(key);
    if (read != null && identical(read.tokens, tokens ?? _noTokens)) {
      return _read[key] = read;
    }
    if (tokens == null) return _plain(key, lines(), _noTokens);
    final whole = lines();
    final text = (
      lines: whole,
      tokens: tokens,
      brackets: bracketsOf(whole, tokens),
    );
    _keep(key, text);
    return text;
  }

  /// No tokens, a text of no grammar's.
  static const CodeTokens _noTokens = {};

  /// Keeps [lines] by [key] as a text of no grammar: no code to read
  /// brackets in.
  CodeText _plain(Object key, List<String> lines, CodeTokens tokens) {
    final text = (lines: lines, tokens: tokens, brackets: CodeBrackets.none);
    _keep(key, text);
    return text;
  }

  /// Keeps [text] by [key], the latest [most] alone.
  void _keep(Object key, CodeText text) {
    _read[key] = text;
    while (_read.length > most) {
      _read.remove(_read.keys.first);
    }
  }

  Future<void> _readSoon(Object key, List<String> lines, String grammar) async {
    CodeTokens? tokens;
    try {
      tokens = await CodeGrammar.shared.readSoon(lines.join('\n'), grammar);
    } catch (_) {
      // Plain, its brackets uncoloured.
    }
    if (_disposed) return;
    _reading.remove(key);
    if (tokens == null) {
      _plain(key, lines, _noTokens);
    } else {
      _keep(key, (
        lines: lines,
        tokens: tokens,
        brackets: bracketsOf(lines, tokens),
      ));
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
