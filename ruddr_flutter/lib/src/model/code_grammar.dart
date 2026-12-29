import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:shiki_flutter/engine.dart' as shiki;
import 'package:shiki_flutter/langs.dart' as shiki;
// Shiki's list names every grammar but this one, C++'s for its macros.
// ignore: implementation_imports
import 'package:shiki_flutter/src/langs/cpp_macro.dart' as shiki show cppMacro;

import 'grammars/serverpod.dart';
import 'highlight.dart';
import 'review.dart' show CodeTokens;
import 'seti.dart' show languageOf;

// Every file's colours at once (A129; review/p1 A): VS Code's TextMate
// grammars, read by Shiki's tokenizer as shiki_flutter ports it to Dart, as the
// review's first design colours code with Shiki. Each scope takes the kind VS
// Code's Dark+ and Light+ themes colour it by, through a theme of the kinds
// themselves ([_kindScopes]), so that one read serves both themes and the
// palette gives the colours (theme/highlight.dart). A language server's tokens
// refine them as they come ([refinedBy]).

/// The grammars the app reads files with, by their ids: those the review's
/// first design colours, with Serverpod's for its protocol files, and one for
/// each language the server's registry names (`languages.dart`'s
/// `Languages.usual`), so that each of its files is coloured in its first
/// frame, before its server's tokens come.
final _grammars = <String, shiki.CodeLanguage>{
  for (final language in [
    shiki.CodeLanguages.c,
    _cpp,
    shiki.CodeLanguages.css,
    shiki.CodeLanguages.dart,
    shiki.CodeLanguages.diff,
    shiki.CodeLanguages.docker,
    shiki.CodeLanguages.go,
    shiki.CodeLanguages.groovy,
    shiki.CodeLanguages.html,
    shiki.CodeLanguages.ini,
    shiki.CodeLanguages.javascript,
    shiki.CodeLanguages.json,
    shiki.CodeLanguages.jsonc,
    shiki.CodeLanguages.jsx,
    shiki.CodeLanguages.kotlin,
    shiki.CodeLanguages.make,
    _markdown,
    shiki.CodeLanguages.objectiveC,
    shiki.CodeLanguages.objectiveCpp,
    shiki.CodeLanguages.proto,
    shiki.CodeLanguages.python,
    shiki.CodeLanguages.rust,
    _serverpod,
    shiki.CodeLanguages.shellscript,
    shiki.CodeLanguages.sql,
    shiki.CodeLanguages.swift,
    shiki.CodeLanguages.toml,
    shiki.CodeLanguages.tsx,
    shiki.CodeLanguages.typescript,
    shiki.CodeLanguages.xml,
    shiki.CodeLanguages.yaml,
  ])
    language.id: language,
};

/// Markdown's grammar, its fenced code read by the grammars the app reads
/// files with, not by every one Shiki bundles.
final _markdown = shiki.CodeLanguage(
  id: 'markdown',
  scopeName: shiki.CodeLanguages.markdown.scopeName,
  displayName: 'Markdown',
  json: shiki.CodeLanguages.markdown.json,
  embeddedLanguages: _fenced,
  aliases: shiki.CodeLanguages.markdown.aliases,
);

List<shiki.CodeLanguage> _fenced() => [
  for (final language in _grammars.values)
    if (language.id != 'markdown') language,
];

/// C++'s grammar, reading the macros, regular expressions and SQL in its
/// strings, not the GLSL Shiki also has it read: that grammar's repository
/// gives no licence, so no build of the app may hold it (S584). As Markdown's
/// does, it names Shiki's parts one by one: a build keeps every grammar that
/// Shiki's own [shiki.CodeLanguage] would read.
final _cpp = shiki.CodeLanguage(
  id: 'cpp',
  scopeName: shiki.CodeLanguages.cpp.scopeName,
  displayName: 'C++',
  json: shiki.CodeLanguages.cpp.json,
  embeddedLanguages: () => [
    _cppMacros,
    shiki.CodeLanguages.regexp,
    shiki.CodeLanguages.sql,
  ],
  aliases: shiki.CodeLanguages.cpp.aliases,
);

/// The macros' part of [_cpp].
final _cppMacros = shiki.CodeLanguage(
  id: 'cpp-macro',
  scopeName: shiki.cppMacro.scopeName,
  displayName: 'C++',
  json: shiki.cppMacro.json,
  embeddedLanguages: () => const [
    shiki.CodeLanguages.regexp,
    shiki.CodeLanguages.sql,
  ],
);

/// Every grammar a build of the app holds: those it reads files with, and
/// those they read inside theirs.
@visibleForTesting
Set<shiki.CodeLanguage> get grammarsHeld {
  final held = <shiki.CodeLanguage>{};
  void hold(shiki.CodeLanguage language) {
    if (held.add(language)) language.embeddedLanguages().forEach(hold);
  }

  _grammars.values.forEach(hold);
  return held;
}

/// Serverpod's protocol files' grammar (grammars/serverpod.dart).
const _serverpod = shiki.CodeLanguage(
  id: 'serverpod',
  scopeName: 'source.serverpod',
  displayName: 'Serverpod',
  json: serverpodGrammar,
);

/// The grammar of the file at [path], by its id, as the review's first design
/// picks one: Serverpod's for its language's files ([languageOf]); else by its
/// name, else by its extension; none for plain text.
String? grammarOf(String path) {
  final name = path.substring(path.lastIndexOf('/') + 1);
  final lower = name.toLowerCase();
  if (languageOf(path) == 'serverpod') return 'serverpod';
  switch (name) {
    case 'Dockerfile':
      return 'docker';
    case 'Makefile':
      return 'make';
  }
  final dot = lower.lastIndexOf('.');
  if (dot < 0) return null;
  return switch (lower.substring(dot + 1)) {
    'dart' => 'dart',
    'yaml' || 'yml' => 'yaml',
    'json' || 'arb' => 'json',
    'jsonc' => 'jsonc',
    'md' => 'markdown',
    'sql' => 'sql',
    'sh' || 'bash' || 'zsh' => 'shellscript',
    'js' || 'mjs' || 'cjs' => 'javascript',
    'jsx' => 'jsx',
    'ts' || 'mts' || 'cts' => 'typescript',
    'tsx' => 'tsx',
    'py' || 'pyi' => 'python',
    'go' => 'go',
    'rs' => 'rust',
    'c' => 'c',
    // A header is C++'s, as VS Code and clangd read it.
    'h' || 'cc' || 'cpp' || 'cxx' || 'hh' || 'hpp' || 'hxx' => 'cpp',
    'm' => 'objective-c',
    'mm' => 'objective-cpp',
    'html' || 'htm' => 'html',
    'css' => 'css',
    'xml' || 'plist' => 'xml',
    'kt' || 'kts' => 'kotlin',
    'swift' => 'swift',
    'proto' => 'proto',
    'toml' => 'toml',
    'gradle' || 'groovy' => 'groovy',
    'diff' || 'patch' => 'diff',
    'ini' || 'cfg' || 'properties' => 'ini',
    _ => null,
  };
}

/// The grammar a Markdown code block fenced as [info] is read with, by its
/// id (A272; review.md, *Round 5*: one way the app colours a code block):
/// its first word's, by a grammar's id or one of the names Shiki gives it,
/// as `js` for JavaScript's and `sh` for the shell's; none for a language
/// the app has no grammar of.
String? grammarOfFence(String info) {
  final word = info.trim().split(RegExp(r'\s')).first.toLowerCase();
  if (word.isEmpty) return null;
  for (final language in _grammars.values) {
    if (language.id == word || language.aliases.contains(word)) {
      return language.id;
    }
  }
  return null;
}

/// Reads code with the app's grammars: each line's tokens, by kind.
class CodeGrammar {
  CodeGrammar._();

  /// The app's one: its grammars compile once, as each is first read with.
  static final shared = CodeGrammar._();

  final _shiki = shiki.ShikiHighlighter();

  /// How long a text is read on the window's own thread, at most, in UTF-16
  /// code units; a longer one is read on a thread of its own, so that the
  /// window doesn't stall.
  static const readsNow = 16 * 1024;

  /// A line this long or longer, as a minified file's, is left plain, as
  /// the review's first design leaves it.
  static const _longest = 2000;

  shiki.TokenizeOptions _loaded(shiki.CodeLanguage language) {
    _shiki.ensureShikiTheme(_kinds);
    _shiki.ensureLanguage(language);
    return shiki.TokenizeOptions(
      lang: language.id,
      theme: _kinds.id,
      tokenizeMaxLineLength: _longest,
    );
  }

  /// Each text's tokens as last read, by its grammar's id and its text, the
  /// latest of them, no more than [kept] and [_mostUnits] code units in all:
  /// a file opened again, or a review's change at a new head, reads nothing
  /// again.
  final _read = <(String, String), CodeTokens>{};
  var _units = 0;

  /// How many texts' tokens it keeps at most, the latest read.
  static const kept = 4096;
  static const _mostUnits = 8 << 20;

  CodeTokens? _had((String, String) key) {
    final had = _read.remove(key);
    if (had != null) _read[key] = had;
    return had;
  }

  CodeTokens _keep((String, String) key, CodeTokens tokens) {
    if (_read.remove(key) == null) _units += key.$2.length;
    _read[key] = tokens;
    while (_read.length > kept || _units > _mostUnits) {
      final oldest = _read.keys.first;
      _read.remove(oldest);
      _units -= oldest.$2.length;
    }
    return tokens;
  }

  /// [text]'s tokens by its lines' numbers from 1, as [grammar]'s reads
  /// them ([grammarOf]), now; none for no grammar.
  CodeTokens read(String text, String? grammar) {
    final language = _grammars[grammar];
    if (language == null || text.isEmpty) return const {};
    final key = (language.id, text);
    return _had(key) ?? _keep(key, _readNow(text, language));
  }

  CodeTokens _readNow(String text, shiki.CodeLanguage language) =>
      _tokensOf(_shiki.codeToTokens(text, _loaded(language)));

  /// [text]'s tokens as [read] gives them, now, when they're read already
  /// or it's no longer than [readsNow]; else none, as [readSoon] reads them
  /// on a thread of their own, so that the window doesn't stall.
  CodeTokens? readNow(String text, String? grammar) {
    final language = _grammars[grammar];
    if (language == null || text.isEmpty) return const {};
    if (text.length > readsNow && !_read.containsKey((language.id, text))) {
      return null;
    }
    return read(text, grammar);
  }

  /// [text]'s tokens as [read] gives them: now for a text no longer than
  /// [readsNow], else from a thread of their own once read there.
  Future<CodeTokens> readSoon(String text, String? grammar) async =>
      (await readAllSoon([(text, grammar)])).single;

  /// Each of [texts]' tokens, a text with the grammar named beside it, as
  /// [read] gives them: now while those not read yet come to no more than
  /// [readsNow] in all, else each from a thread of its own once read there,
  /// so that the window never stalls on all of them at once.
  Future<List<CodeTokens>> readAllSoon(List<(String, String?)> texts) async {
    var unread = 0;
    for (final (text, grammar) in texts) {
      final language = _grammars[grammar];
      if (language != null && !_read.containsKey((language.id, text))) {
        unread += text.length;
      }
    }
    if (unread <= readsNow) {
      return [for (final (text, grammar) in texts) read(text, grammar)];
    }
    return Future.wait([
      for (final (text, grammar) in texts) _readApart(text, grammar),
    ]);
  }

  /// [text]'s tokens as [read] gives them, read on a thread of their own and
  /// sorted there ([_Apart]); one asked for again meanwhile, read once.
  Future<CodeTokens> _readApart(String text, String? grammar) async {
    final language = _grammars[grammar];
    if (language == null || text.isEmpty) return const {};
    final key = (language.id, text);
    if (_had(key) case final had?) return had;
    return _reading[key] ??= () async {
      try {
        return _keep(key, await _apart.read(text, language.id));
      } finally {
        unawaited(_reading.remove(key));
      }
    }();
  }

  final _apart = _Apart();

  /// Ends the thread that reads long texts, if one stands, as the system
  /// can at any time.
  @visibleForTesting
  void endReading() => _apart._isolate?.kill(priority: Isolate.immediate);

  final _reading = <(String, String), Future<CodeTokens>>{};

  /// Each line's tokens of [lines], by kind, those of no kind left out, a
  /// kind's run as one.
  static CodeTokens _tokensOf(List<List<shiki.ThemedToken>> lines) {
    final tokens = <int, List<CodeToken>>{};
    for (final (at, line) in lines.indexed) {
      final kinds = <CodeToken>[];
      var start = 0;
      for (final token in line) {
        final length = token.content.length;
        final kind = _kindOf(token.color);
        if (kind != null && length > 0) {
          final last = kinds.lastOrNull;
          if (last != null && last.kind == kind && last.end == start) {
            kinds.last = CodeToken(last.start, last.length + length, kind);
          } else {
            kinds.add(CodeToken(start, length, kind));
          }
        }
        start += length;
      }
      if (kinds.isNotEmpty) tokens[at + 1] = kinds;
    }
    return tokens;
  }
}

/// Reads code on a thread of its own, begun as it's first asked and kept
/// from then on, its grammars compiled once there: each text comes back as
/// its lines' tokens by kind, so that the window's thread sorts none of them
/// (A604). One that ends fails what waited for it, and the next text begins
/// another.
class _Apart {
  Future<SendPort>? _thread;
  Isolate? _isolate;
  final _asked = <int, Completer<CodeTokens>>{};
  var _asks = 0;

  /// [text]'s tokens, as the grammar [language] names reads them.
  Future<CodeTokens> read(String text, String language) async {
    final thread = await (_thread ??= _begin());
    final ask = _asks++;
    final asked = _asked[ask] = Completer<CodeTokens>();
    thread.send((ask, text, language));
    return asked.future;
  }

  Future<SendPort> _begin() async {
    final said = ReceivePort();
    final thread = Completer<SendPort>();
    said.listen(
      (message) => switch (message) {
        final SendPort asks => thread.complete(asks),
        (final int ask, final CodeTokens tokens) =>
          _asked.remove(ask)?.complete(tokens),
        (final int ask, final String error) =>
          _asked.remove(ask)?.completeError(StateError(error)),
        // Said by its end, as [Isolate.spawn]'s `onExit`.
        _ => _ended(said, thread),
      },
    );
    try {
      _isolate = await Isolate.spawn(
        _reads,
        said.sendPort,
        onExit: said.sendPort,
        errorsAreFatal: false,
        debugName: 'code colours',
      );
    } catch (_) {
      said.close();
      _thread = null;
      rethrow;
    }
    return thread.future;
  }

  /// The thread that spoke through [said] ended, before it was ready
  /// ([thread]) or since.
  void _ended(ReceivePort said, Completer<SendPort> thread) {
    said.close();
    _thread = null;
    _isolate = null;
    final ended = StateError('The thread that reads code ended.');
    final asked = [..._asked.values];
    _asked.clear();
    if (!thread.isCompleted) thread.completeError(ended);
    for (final each in asked) {
      each.completeError(ended);
    }
  }

  /// The thread itself: answers each text it's sent with its tokens, or
  /// with why it couldn't read it.
  static void _reads(SendPort to) {
    final grammar = CodeGrammar._();
    final asks = ReceivePort()
      ..listen((message) {
        final (ask, text, language) = message as (int, String, String);
        try {
          to.send((ask, grammar._readNow(text, _grammars[language]!)));
        } catch (error) {
          to.send((ask, '$error'));
        }
      });
    to.send(asks.sendPort);
  }
}

/// [lines] of the file at [path] from its line [first] on, as a peek or a
/// fold shows them: read by its grammar as one run ([CodeGrammar.readSoon]),
/// each line's tokens refined by its language's server's, [server], by
/// their numbers in the file.
Future<CodeTokens> linesRead(
  String path,
  int first,
  List<String> lines, {
  CodeTokens server = const {},
}) async {
  final read = await CodeGrammar.shared.readSoon(
    lines.join('\n'),
    grammarOf(path),
  );
  return {
    for (var at = 0; at < lines.length; at++)
      if (refinedBy(read[at + 1] ?? const [], server[first + at] ?? const [])
          case final tokens when tokens.isNotEmpty)
        first + at: tokens,
  };
}

/// The kind a token of [_kinds] stands for, by its colour; none for code's
/// own ink.
CodeKind? _kindOf(String? colour) {
  if (colour == null || colour.length != 7) return null;
  final at = (int.tryParse(colour.substring(1), radix: 16) ?? 0) - 1;
  return at >= 0 && at < CodeKind.values.length ? CodeKind.values[at] : null;
}

/// The colour that stands for [kind] in [_kinds]: its index, one up, as
/// black is code's own ink.
String _colourOf(CodeKind kind) =>
    '#${(kind.index + 1).toRadixString(16).padLeft(6, '0')}';

/// A theme of kinds: each of [_kindScopes]'s scopes in the colour that
/// stands for its kind, every other in black.
final _kinds = shiki.ShikiTheme(
  id: 'ruddr-kinds',
  type: 'dark',
  json: jsonEncode({
    'name': 'ruddr-kinds',
    'type': 'dark',
    'colors': {'editor.foreground': '#000000', 'editor.background': '#ffffff'},
    'tokenColors': [
      {
        'settings': {'foreground': '#000000'},
      },
      for (final (kind, scopes) in _kindScopes)
        {
          'scope': scopes,
          'settings': {
            'foreground': kind == null ? '#000000' : _colourOf(kind),
          },
        },
    ],
  }),
);

/// The scopes VS Code's Dark+ and Light+ colour, by the kind of their
/// colours, as both themes set them; none for those they keep in code's own
/// ink, which a broader scope would colour otherwise.
const _kindScopes = <(CodeKind?, List<String>)>[
  (
    CodeKind.keyword,
    [
      'constant.character',
      'constant.language',
      'constant.other.option',
      'entity.name.function.preprocessor',
      'keyword',
      'keyword.operator.alignas',
      'keyword.operator.alignof',
      'keyword.operator.cast',
      'keyword.operator.expression',
      'keyword.operator.instanceof',
      'keyword.operator.logical.python',
      'keyword.operator.new',
      'keyword.operator.noexcept',
      'keyword.operator.sizeof',
      'keyword.operator.typeid',
      'keyword.operator.wordlike',
      'markup.changed',
      'meta.diff.header',
      'meta.preprocessor',
      'punctuation.definition.list.begin.markdown',
      'punctuation.definition.template-expression.begin',
      'punctuation.definition.template-expression.end',
      'punctuation.section.embedded',
      'storage',
      'storage.modifier',
      'storage.type',
      'variable.language',
    ],
  ),
  (
    CodeKind.control,
    [
      'entity.name.operator',
      'keyword.control',
      'keyword.operator.delete',
      'keyword.other.directive.using',
      'keyword.other.operator',
      'keyword.other.using',
      'source.cpp keyword.operator.delete',
      'source.cpp keyword.operator.new',
    ],
  ),
  (
    CodeKind.type,
    [
      'entity.name.class',
      'entity.name.scope-resolution',
      'entity.name.type',
      'entity.other.attribute',
      'entity.other.inherited-class',
      'meta.type.cast.expr',
      'meta.type.new.expr',
      'punctuation.separator.namespace.ruby',
      'storage.type.annotation.groovy',
      'storage.type.annotation.java',
      'storage.type.boolean.go',
      'storage.type.byte.go',
      'storage.type.cs',
      'storage.type.error.go',
      'storage.type.generic.cs',
      'storage.type.generic.groovy',
      'storage.type.generic.java',
      'storage.type.groovy',
      'storage.type.java',
      'storage.type.modifier.cs',
      'storage.type.numeric.go',
      'storage.type.object.array.groovy',
      'storage.type.object.array.java',
      'storage.type.parameters.groovy',
      'storage.type.primitive.array.groovy',
      'storage.type.primitive.array.java',
      'storage.type.primitive.groovy',
      'storage.type.primitive.java',
      'storage.type.rune.go',
      'storage.type.string.go',
      'storage.type.token.java',
      'storage.type.uintptr.go',
      'storage.type.variable.cs',
      'support.class',
      'support.constant.dom',
      'support.constant.json',
      'support.constant.math',
      'support.type',
    ],
  ),
  (CodeKind.namespace, ['entity.name.namespace']),
  (
    CodeKind.method,
    [
      'entity.name.function',
      'entity.name.operator.custom-literal',
      'source.powershell variable.other.member',
      'support.constant.handlebars',
      'support.function',
    ],
  ),
  (
    CodeKind.variable,
    [
      'constant.other.placeholder',
      'entity.name.variable',
      'meta.definition.variable.name',
      'meta.object-literal.key',
      'support.variable',
      'variable',
    ],
  ),
  (CodeKind.constant, ['variable.other.constant', 'variable.other.enummember']),
  (
    CodeKind.string,
    [
      'constant.other.color.rgb-value',
      'constant.other.rgb-value',
      'markup.deleted',
      'markup.inline.raw',
      'meta.embedded.assembly',
      'meta.preprocessor.string',
      'string',
      'string.tag',
      'string.value',
      'support.constant.color',
      'support.constant.font-name',
      'support.constant.media',
      'support.constant.media-type',
      'support.constant.property-value',
    ],
  ),
  (
    CodeKind.number,
    [
      'constant.numeric',
      'constant.sha.git-rebase',
      'keyword.operator.minus.exponent',
      'keyword.operator.plus.exponent',
      'keyword.other.unit',
      'markup.inserted',
      'meta.preprocessor.numeric',
    ],
  ),
  (
    CodeKind.comment,
    ['comment', 'punctuation.definition.quote.begin.markdown'],
  ),
  (
    CodeKind.regexp,
    [
      'constant.character.character-class.regexp',
      'constant.character.set.regexp',
      'constant.other.character-class.regexp',
      'constant.other.character-class.set.regexp',
      'constant.regexp',
      'keyword.operator.negation.regexp',
      'punctuation.character.set.begin.regexp',
      'punctuation.character.set.end.regexp',
      'punctuation.definition.character-class.regexp',
      'punctuation.definition.group.assertion.regexp',
      'punctuation.definition.group.regexp',
      'string.regexp',
      'support.other.parenthesis.regexp',
    ],
  ),
  (
    CodeKind.escape,
    [
      'constant.character.escape',
      'keyword.control.anchor.regexp',
      'keyword.operator.or.regexp',
      'keyword.operator.quantifier.regexp',
    ],
  ),
  (
    CodeKind.tag,
    [
      'entity.name.selector',
      'entity.name.tag',
      'entity.name.tag.css',
      'entity.name.tag.less',
      'entity.other.attribute-name.class.css',
      'entity.other.attribute-name.id.css',
      'entity.other.attribute-name.parent-selector.css',
      'entity.other.attribute-name.parent.less',
      'entity.other.attribute-name.pseudo-element.css',
      'entity.other.attribute-name.scss',
      'punctuation.section.embedded.begin.php',
      'punctuation.section.embedded.end.php',
      'source.css entity.other.attribute-name.class',
      'source.css entity.other.attribute-name.pseudo-class',
      'source.css.less entity.other.attribute-name.id',
    ],
  ),
  (
    CodeKind.key,
    [
      'entity.other.attribute-name',
      'meta.structure.dictionary.key.python',
      'source.css variable',
      'support.function.git-rebase',
      'support.type.property-name',
      'support.type.property-name.json',
      'support.type.vendored.property-name',
    ],
  ),
  (
    CodeKind.value,
    [
      'string.comment.buffered.block.pug',
      'string.interpolated.pug',
      'string.quoted.double.handlebars',
      'string.quoted.double.html',
      'string.quoted.double.xml',
      'string.quoted.pug',
      'string.quoted.single.handlebars',
      'string.quoted.single.html',
      'string.quoted.single.xml',
      'string.quoted.single.yaml',
      'string.unquoted.block.yaml',
      'string.unquoted.cdata.xml',
      'string.unquoted.html',
      'string.unquoted.plain.in.yaml',
      'string.unquoted.plain.out.yaml',
    ],
  ),
  (CodeKind.heading, ['header', 'markup.heading']),
  (CodeKind.strong, ['markup.bold', 'strong']),
  (CodeKind.emphasis, ['emphasis', 'markup.italic']),
  (
    null,
    [
      'entity.name.label',
      'invalid',
      'keyword.operator',
      'meta.embedded',
      'meta.template.expression',
      'punctuation.definition.tag',
      'source.coffee.embedded',
      'source.groovy.embedded',
      'storage.modifier.import.java',
      'storage.modifier.package.java',
      'string meta.image.inline.markdown',
      'variable.language.wildcard.java',
      'variable.legacy.builtin.python',
    ],
  ),
];
