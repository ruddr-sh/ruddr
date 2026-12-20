import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mermaid_core/mermaid_core.dart' as mermaid;
import 'package:mermaid_flutter/mermaid_flutter.dart'
    show FlutterTextMeasurer, ScenePainter;
import 'package:url_launcher/url_launcher.dart';

import '../backend/backend.dart' show agentProvider, chatsProvider;
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/code_grammar.dart' show CodeGrammar, grammarOf, grammarOfFence;
import '../model/project.dart';
import '../model/review.dart' show CodeTokens;
import '../model/shortcuts.dart';
import '../model/thread.dart';
import '../theme/highlight.dart' show codeLinesSpan, codeSpan;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/cross_fade.dart';
import '../widgets/quiet_scrollbar.dart' show AppScrollBehavior;
import '../widgets/scrolled_selection.dart';
import '../widgets/selection_lines.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'box_lists.dart';
import 'copy_button.dart';
import 'image_marks.dart';
import 'live_pages.dart';
import 'mentions.dart';
import 'open_chat.dart';

/// What a message's Markdown parses to, which a bubble draws (shell.md,
/// *Formatted messages*): GitHub's flavour of Markdown, its HTML kept as
/// written, each mention of an agent [targets] has a [_WrittenMention] or a
/// [_Mention], and each token of one of the [images] the message carried an
/// [_ImageToken], and each chat it lists written by its number, `chat 26`,
/// that chat's [_ChatByNumber]. Read as a line's words ([line]), each
/// mention written out reads its name alone ([_MentionAsName]), and each
/// chat [chats] lists written by its number `@name`, or its mention where
/// the line draws [chips]. Your words to [agent] draw each skill, command
/// and file you picked back as its chip ([_WrittenPicks]), as [lists], what
/// the box listed for it, name them.
List<md.Node> _parseMessage(
  String text, {
  MentionTargets targets = MentionTargets.none,
  ChatNames chats = ChatNames.none,
  int images = 0,
  bool line = false,
  bool chips = false,
  AgentDescriptor? agent,
  ChatShortcuts? lists,
}) {
  final nodes = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
    inlineSyntaxes: [
      if (line) _MentionAsName(),
      if (line && !chats.isEmpty) _ChatByNumber(chats, line: !chips),
      if (targets.names.isNotEmpty || targets.bare.isNotEmpty)
        _WrittenMention(targets),
      if (targets.bare.isNotEmpty) _Mention(targets.bare),
      if (agent != null) ..._WrittenPicks.of(text, agent, lists),
      if (!targets.chats.isEmpty) _ChatByNumber(targets.chats),
      if (images > 0) _ImageToken(images),
    ],
  ).parseLines(const LineSplitter().convert(text));
  return targets.chats.isEmpty && chats.isEmpty
      ? nodes
      : _chatsInLinksAsWritten(nodes);
}

/// The numbers of the images, of the [images] a message of yours carried,
/// whose tokens its [text] holds where your bubble draws them as markers:
/// none in code, none past its images (A66).
Set<int> markedImagesIn(String text, int images) {
  if (images == 0 || !imageTokens.hasMatch(text)) return const {};
  final numbers = <int>{};
  void visit(md.Node node) {
    if (node is! md.Element) return;
    if (node.tag == _ImageMark.tag) numbers.add(int.parse(node.textContent));
    node.children?.forEach(visit);
  }

  _parseMessage(text, images: images).forEach(visit);
  return numbers;
}

/// The token of one of the [images] a message of yours carried, where it
/// stood in your words (A66): `[image 1]`, read among Markdown's own
/// syntaxes, so that one in code stays as written, which the bubble draws
/// as the image's numbered marker ([_ImageMark]). One whose number is past
/// the images stays as written.
class _ImageToken extends md.InlineSyntax {
  _ImageToken(this.images) : super(imageTokens.pattern, startCharacter: _open);

  final int images;

  /// The code unit of the `[` it starts with.
  static const _open = 0x5B;

  /// Leaves a token past the images to the other syntaxes, as written: an
  /// [onMatch] that declines leaves the parser where it stood, so the
  /// token is declined here, before it matches.
  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final match = pattern.matchAsPrefix(
      parser.source,
      startMatchPos ?? parser.pos,
    );
    final number = match == null ? null : int.tryParse(match[1]!);
    return number != null &&
        number <= images &&
        super.tryMatch(parser, startMatchPos);
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text(_ImageMark.tag, match[1]!));
    return true;
  }
}

/// An @ naming an agent the app lists by one of the names in [bare]
/// (mentions.md, *Every message draws its mentions as chips*), its chat's
/// team's first, else every other chat's ([MentionTargets.bare]), which the
/// Markdown parser reads among its own syntaxes, so that one in code or in
/// a link's address stays as written. It reads an @ as the server does (SPEC
/// §20, *Names*): not after a letter, a digit, `_`, `-` or another @, nor
/// before one, so that an address or a longer name names no one, the
/// longest name first. An @ written out with its chat is the written
/// mention's, whatever its words start with ([_WrittenMention]). It parses
/// to a mention's element ([_MentionMark]).
class _Mention extends md.InlineSyntax {
  _Mention(this.bare)
    : super(
        '(?<![A-Za-z0-9_@-])@('
        '${([...bare.keys]..sort((a, b) => b.length - a.length)).map(RegExp.escape).join('|')}'
        ')(?![A-Za-z0-9_-])',
        startCharacter: _MentionMark.at,
      );

  final Map<String, ChatId> bare;

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final name = match[1]!;
    parser.addNode(_MentionMark.element(Mention(bare[name]!, name)));
    return true;
  }
}

/// A skill, a command or a file you picked, as your words reached their
/// agent in its own form (A175; shortcuts.md, *What the agent gets*): the
/// agent's mark before a skill's name the agent lists, before a command's
/// it lists at the message's start, and before a file's path, quoted where
/// it holds a space (Claude's `@`). Each parses to its pick's element
/// ([_PickMark]), read among Markdown's syntaxes so that one in code or in
/// a link's address stays as written. A name the lists don't hold, and a
/// file of an agent that takes a path alone, with no mark, stays as
/// written: nothing marks it (the coordinator's answer 1 on A175). A file
/// is one the app lists, as an @ draws a chat's chip only where the app
/// lists the chat (mentions.md): of the chat's worktree, in Files' tree, or
/// on the machine, from `~/` or `/`; any other @ stays as written.
class _WrittenPicks extends md.InlineSyntax {
  _WrittenPicks(
    super.pattern,
    this.kind, {
    required String mark,
    this.once = false,
  }) : super(startCharacter: mark.codeUnitAt(0));

  final ChipKind kind;

  /// Whether it reads one alone, the first, as a command at the message's
  /// start.
  final bool once;
  var _read = false;

  /// The syntaxes [text], your words to [agent], reads its picks with: a
  /// file by its absolute path alone, as every pick sends one (A175's
  /// ruling), with nothing read of where it is.
  static List<md.InlineSyntax> of(
    String text,
    AgentDescriptor agent,
    ChatShortcuts? lists,
  ) {
    String names(List<Shortcut> of) => ([
      for (final each in of) each.name,
    ]..sort((a, b) => b.length - a.length)).map(RegExp.escape).join('|');
    // An absolute path, quoted where it holds a space, else up to what ends
    // it.
    const quoted = r'/[^"\n]*';
    const bare = r'/[^\s"]*[^\s".,;:!?)\]]';
    final commandMark = agent.commandMark;
    final command = lists == null || commandMark == null
        ? null
        : switch (writtenCommandIn(text, commandMark)) {
            final name? when lists.lists(ChipKind.command, name) => name,
            _ => null,
          };
    return [
      if (command != null)
        _WrittenPicks(
          '${RegExp.escape(commandMark!)}(${RegExp.escape(command)})'
          r'(?![\w:-])',
          ChipKind.command,
          mark: commandMark,
          once: true,
        ),
      if (agent.skillMark case final mark?
          when lists != null && lists.skills.isNotEmpty)
        _WrittenPicks(
          r'(?<![A-Za-z0-9_$/-])'
          '${RegExp.escape(mark)}(${names(lists.skills)})'
          r'(?![\w:-])',
          ChipKind.skill,
          mark: mark,
        ),
      if (agent.fileMark case final mark?)
        _WrittenPicks(
          '(?<![A-Za-z0-9_@-])${RegExp.escape(mark)}'
          '(?:"($quoted)"|($bare)'
          r'(?![^\s".,;:!?)\]]))',
          ChipKind.file,
          mark: mark,
        ),
    ];
  }

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) =>
      !(once && _read) && super.tryMatch(parser, startMatchPos);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    _read = true;
    parser.addNode(
      _PickMark.element(ShortcutChip(kind, match[1] ?? match[2]!)),
    );
    return true;
  }
}

/// The command [text] starts with, after [mark], by its name, as an agent
/// takes one at a message's start; null for none.
String? writtenCommandIn(String text, String mark) {
  final words = text.trimLeft();
  if (!words.startsWith(mark)) return null;
  return RegExp(
    r'^[A-Za-z0-9](?:[\w:.-]*\w)?',
  ).stringMatch(words.substring(mark.length));
}

/// A mention as your words went out of the box, `@app-implementer (chat
/// 8)` (mentions.md, *A mention sends nothing anywhere*), which is its
/// chat's: of a chat [targets] lists, by a name it goes by, it parses to
/// the mention's element as a bare one does; any other, of a chat gone or
/// renamed, stays as written, whole, so that no name it starts with names
/// another chat (A85, rounds 1 and 2).
class _WrittenMention extends md.InlineSyntax {
  _WrittenMention(this.targets)
    : super(writtenMentions.pattern, startCharacter: _MentionMark.at);

  final MentionTargets targets;

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(switch (targets.writtenAs(
      match[1]!,
      ChatId(int.parse(match[2]!)),
    )) {
      final mention? => _MentionMark.element(mention),
      null => md.Text(match[0]!),
    });
    return true;
  }
}

/// A chat written by its number, `chat 26` or `chat:26`, as agents write one
/// (mentions.md, *A chat written by its number is its chip too*; L181),
/// read among Markdown's own syntaxes, so that one in code or in a URL
/// stays as written: of a chat [chats] lists, it parses to that chat's
/// mention, by its name now, as a mention's element ([_MentionMark]) that
/// keeps its words ([_MentionMark.written]), or, read as a line's words
/// ([line]), to `@name`, plain. A number the app lists no chat by stays as
/// written. `@name (chat N)` is the written mention's, whole, before this
/// reads its `chat N` ([_WrittenMention]).
///
/// A list of them, `chats 16 and 25` (L185), parses to a chip for each,
/// the word `chats` gone and the words between kept, only while the app
/// lists every chat in it; else the whole list stays as written. The first
/// chip keeps `chats 16`, the others their numbers, so that a link's words
/// read as written again.
class _ChatByNumber extends md.InlineSyntax {
  _ChatByNumber(this.chats, {this.line = false}) : super(chatNumbers.pattern);

  final ChatNames chats;
  final bool line;

  /// The code units of the `c` and the `C` it starts with.
  static const _lower = 0x63, _upper = 0x43;

  /// The tag of a chat by its number as a line reads it, its words `@name`,
  /// which a line draws plain.
  static const _lineTag = 'chat-name';

  /// Leaves a number the app lists no chat by to the other syntaxes, as
  /// written, as [_ImageToken.tryMatch] does.
  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final at = startMatchPos ?? parser.pos;
    final unit = parser.source.codeUnitAt(at);
    if (unit != _lower && unit != _upper) return false;
    final match = pattern.matchAsPrefix(parser.source, at);
    final numbers = match == null ? null : _numbersIn(match);
    return numbers != null &&
        numbers.every((number) => chats.numbered(number) != null) &&
        super.tryMatch(parser, startMatchPos);
  }

  /// The numbers [match] writes: its one chat's, or each of its list's.
  static List<int>? _numbersIn(Match match) => switch ((match[1], match[2])) {
    (final one?, _) => [int.parse(one)],
    (null, final list?) => [
      for (final number in chatListNumbers.allMatches(list))
        int.parse(number[0]!),
    ],
    (null, null) => null,
  };

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final whole = match[0]!;
    final list = match[2];
    if (list == null) {
      parser.addNode(_chip(int.parse(match[1]!), whole));
      return true;
    }
    // `chats `, which the first chip keeps.
    final lead = whole.substring(0, whole.length - list.length);
    var from = 0;
    for (final number in chatListNumbers.allMatches(list)) {
      if (number.start > from) {
        parser.addNode(md.Text(list.substring(from, number.start)));
      }
      parser.addNode(
        _chip(
          int.parse(number[0]!),
          from == 0 ? '$lead${number[0]}' : number[0]!,
        ),
      );
      from = number.end;
    }
    return true;
  }

  /// Chat [number]'s chip, or its `@name` on a line, keeping [written].
  md.Element _chip(int number, String written) {
    final mention = chats.numbered(number)!;
    return (line
          ? md.Element.text(_lineTag, '@${mention.name}')
          : _MentionMark.element(mention))
      ..attributes[_MentionMark.written] = written;
  }
}

/// [nodes], with each chat written by its number inside a link's words
/// back as written ([_ChatByNumber]): a link's words are the link's, and a
/// chip in them would take a click away from it.
List<md.Node> _chatsInLinksAsWritten(List<md.Node> nodes) {
  void unmark(md.Element element, {required bool inLink}) {
    final children = element.children;
    if (children == null) return;
    final linked = inLink || element.tag == 'a';
    for (final (index, child) in children.indexed) {
      if (child is! md.Element) continue;
      switch (child.attributes[_MentionMark.written]) {
        case final words? when linked:
          children[index] = md.Text(words);
        case null:
          unmark(child, inLink: linked);
        case _:
      }
    }
  }

  for (final node in nodes) {
    if (node is md.Element) unmark(node, inLink: false);
  }
  return nodes;
}

/// A mention written out, `@app-reviewer (chat 92)`, as a line's words read
/// it, the rail's and a notification's, read most (the coordinator's gate on
/// A85): `@app-reviewer`, plain, its chat's number left out; one in code
/// stays as written.
class _MentionAsName extends md.InlineSyntax {
  _MentionAsName()
    : super(writtenMentions.pattern, startCharacter: _MentionMark.at);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Text('@${match[1]}'));
    return true;
  }
}

/// The first line of a message's words as its Markdown reads them, with no
/// marks: those its line draws ([MessageLine]), each chat [chats] lists
/// written by its number `@name`.
String firstLineOf(String text, {ChatNames chats = ChatNames.none}) =>
    _linesOf(text, first: true, chats: chats).map((run) => run.words).join();

/// A message's words as its bubble reads them, with no marks, every
/// block's, a block a line, as [MessageLine] reads them where it shows them
/// all, or as a table's cell's where [inline]: what a Find looks in for the
/// words you see (A295), whatever marks they're written with.
String messageWordsOf(String text, {bool inline = false}) =>
    _linesOf(text, first: false, inline: inline).map((run) => run.words).join();

/// A message's words where they show on a line, or a title's few, as its
/// bubble reads them (A69): their bold, italic, struck and code words drawn
/// so, a link as its words and an image as its own, and never a mark as
/// written; after [lead], the app's own words before them, as written, in
/// [leadStyle] over the line's when given.
///
/// Its [first] line alone, by default where it shows on one, as [maxLines]
/// or the [DefaultTextStyle]'s holds it: the words of the first block that
/// has any, such as a paragraph, a heading, a list's item or a code block's
/// code, up to their first line break. A block's words are all those of its
/// own line, formatted or not, and none of a block it holds, such as a list
/// in a list's item. Otherwise every block's words, each block on lines of
/// its own, a list's item after its disc or its number. Where Markdown reads
/// none, its first line, or its words, as written. Words that hold no
/// blocks, [inline], as a table's cell's, are read as GitHub reads a cell.
///
/// A mention written out reads `@name` alone, and so does a chat [chats]
/// lists written by its number, `chat 26` (L181), as the rail's line and a
/// notification's have it. A line that draws [chips], as a run's and an
/// information line's do (L248), draws each chat the app lists written by
/// its number as its chip instead, as a message does, as tall as the line.
///
/// Its words read [written] are as written, Markdown's marks too, as a
/// tool's summary is: only its chats by their numbers are read, by the
/// same syntax.
class MessageLine extends StatelessWidget {
  const MessageLine(
    this.text, {
    super.key,
    this.lead = '',
    this.leadStyle,
    this.style,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.textAlign,
    this.first,
    this.inline = false,
    this.chats = ChatNames.none,
    this.chips = false,
    this.written = false,
  });

  final String text;
  final String lead;
  final TextStyle? leadStyle;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final TextAlign? textAlign;
  final bool? first;
  final bool inline;
  final ChatNames chats;

  /// Whether each chat the app lists written by its number draws as its
  /// chip, which opens it, as a message's does; [chats] is then the app's
  /// own.
  final bool chips;

  /// Whether its words are as written, Markdown left unread.
  final bool written;

  @override
  Widget build(BuildContext context) {
    if (chips && chatNumbers.hasMatch(text)) {
      return Consumer(
        builder: (context, ref, _) =>
            _line(context, ref.watch(chatNamesProvider)),
      );
    }
    return _line(context, chips ? ChatNames.none : chats);
  }

  Widget _line(BuildContext context, ChatNames chats) {
    final around = DefaultTextStyle.of(context);
    final words = around.style.merge(style);
    final fontSize = words.fontSize ?? FontSizes.m;
    final palette = Palette.of(context);
    final runs = _linesOf(
      text,
      first: !written && (first ?? (maxLines ?? around.maxLines) == 1),
      inline: inline,
      chats: chats,
      chips: chips,
      written: written,
    );
    return Text.rich(
      TextSpan(
        children: [
          if (lead.isNotEmpty) TextSpan(text: lead, style: leadStyle),
          for (final run in runs)
            switch (run.chip) {
              // As tall as the line, so that nothing around the line
              // cuts it (L248).
              final mention? => WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Consumer(
                  builder: (context, ref, _) => MentionChip(
                    mention: mention,
                    fontSize: fontSize,
                    line: fontSize * (words.height ?? Fonts.height),
                    onTap: () => openMentioned(ref, mention),
                  ),
                ),
              ),
              null => TextSpan(
                text: run.words,
                style: run.marks.style(palette, fontSize),
              ),
            },
        ],
      ),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      textAlign: textAlign,
    );
  }
}

/// [text]'s words as [MessageLine] draws them, in a type of [fontSize]: its
/// [first] line alone, or else all its blocks', a block a line; read as a
/// table's cell where [inline]; each chat [chats] lists written by its
/// number `@name`.
List<TextSpan> messageLineSpans(
  String text, {
  required Palette palette,
  required double fontSize,
  bool first = true,
  bool inline = false,
  ChatNames chats = ChatNames.none,
}) => [
  for (final run in _linesOf(text, first: first, inline: inline, chats: chats))
    TextSpan(text: run.words, style: run.marks.style(palette, fontSize)),
];

/// The runs of [text]'s line, or of its lines, as [MessageLine] reads them,
/// which each text keeps once read: a long message is read once, however
/// often its row is drawn. Words that write no chat by its number read
/// alike whatever [chats] lists; each it lists is its chip's run where the
/// line draws [chips]. Words read [written] are a run as written, but for
/// those chats.
List<_Run> _linesOf(
  String text, {
  required bool first,
  bool inline = false,
  ChatNames chats = ChatNames.none,
  bool chips = false,
  bool written = false,
}) {
  final named = chats.isEmpty || !chatNumbers.hasMatch(text)
      ? ChatNames.none
      : chats;
  if (written && named.isEmpty) return [_Run(text)];
  final key = (text, first, inline, named, chips, written);
  if (_read.remove(key) case final runs?) return _read[key] = runs;
  if (_read.length == _readMost) _read.remove(_read.keys.first);
  return _read[key] = written
      ? _readWritten(text, chats: named)
      : inline
      ? _readCell(text, first: first, chats: named, chips: chips)
      : _readLines(text, first: first, chats: named, chips: chips);
}

final _read = <(String, bool, bool, ChatNames, bool, bool), List<_Run>>{};

/// The runs of [text] as written, each chat [chats] lists by its number its
/// chip's, read by the syntax a message reads them with ([_ChatByNumber])
/// and no other.
List<_Run> _readWritten(String text, {required ChatNames chats}) {
  final runs = <_Run>[];
  _runsOf(
    md.Document(
      extensionSet: md.ExtensionSet.none,
      encodeHtml: false,
      withDefaultInlineSyntaxes: false,
      inlineSyntaxes: [_ChatByNumber(chats)],
    ).parseInline(text),
    const _Marks(),
    runs,
    first: false,
  );
  return runs;
}

/// How many texts' lines are kept read: more than a screen shows at once.
const _readMost = 512;

/// The runs of [text] read as GitHub reads a table's cell, its words alone.
List<_Run> _readCell(
  String text, {
  required bool first,
  required ChatNames chats,
  bool chips = false,
}) {
  final runs = <_Run>[];
  _runsOf(
    _chatsInLinksAsWritten(
      md.Document(
        extensionSet: md.ExtensionSet.gitHubFlavored,
        encodeHtml: false,
        inlineSyntaxes: [
          _MentionAsName(),
          if (!chats.isEmpty) _ChatByNumber(chats, line: !chips),
        ],
      ).parseInline(text),
    ),
    const _Marks(),
    runs,
    first: first,
  );
  return runs.any((run) => run.words.trim().isNotEmpty)
      ? _trimmed(runs)
      : [_Run(text.trim())];
}

List<_Run> _readLines(
  String text, {
  required bool first,
  required ChatNames chats,
  bool chips = false,
}) {
  final lines = <List<_Run>>[];
  // What the next line leads with on lines of their own: its list item's
  // disc, or its number and a stop, as the bubble draws them.
  String? item;
  void visit(List<md.Node> nodes, {md.Element? list}) {
    var own = <md.Node>[];
    void close() {
      if (first && lines.isNotEmpty) return;
      final runs = <_Run>[];
      _runsOf(own, const _Marks(), runs, first: first);
      own = [];
      if (!runs.any((run) => run.words.trim().isNotEmpty)) return;
      lines.add([if (item case final lead? when !first) _Run(lead), ...runs]);
      item = null;
    }

    for (final (index, node) in nodes.indexed) {
      if (node is md.Element && _blocks.contains(node.tag)) {
        close();
        if (node.tag == 'li' && list != null) {
          item = list.tag == 'ol'
              ? '${(int.tryParse(list.attributes['start'] ?? '') ?? 1) + index}. '
              : '• ';
        }
        visit(node.children ?? const [], list: node);
        item = null;
      } else {
        own.add(node);
      }
    }
    close();
  }

  visit(_parseMessage(text, chats: chats, line: true, chips: chips));
  if (lines.isEmpty) {
    final written = text.trim();
    return [_Run(first ? written.split('\n').first.trim() : written)];
  }
  return [
    for (final (index, line) in lines.indexed) ...[
      if (index > 0) const _Run('\n'),
      ..._trimmed(line),
    ],
  ];
}

/// [line]'s runs without the room before its first words and after its
/// last, such as the line break that ends a code block's code.
List<_Run> _trimmed(List<_Run> line) {
  final runs = [...line];
  while (runs.first.words.trim().isEmpty) {
    runs.removeAt(0);
  }
  while (runs.last.words.trim().isEmpty) {
    runs.removeLast();
  }
  final start = runs.first;
  if (start.chip == null) {
    runs.first = _Run(start.words.trimLeft(), start.marks);
  }
  final end = runs.last;
  if (end.chip == null) runs.last = _Run(end.words.trimRight(), end.marks);
  return runs;
}

/// Adds the runs of [nodes], a block's own, with [marks] and each node's
/// own, to [runs]: up to the first line break past its first words when
/// [first], which it returns whether it reached. A chat's mention adds its
/// chip's run.
bool _runsOf(
  List<md.Node> nodes,
  _Marks marks,
  List<_Run> runs, {
  required bool first,
}) {
  bool add(String words) {
    final begun = runs.any((run) => run.words.trim().isNotEmpty);
    final from = first && !begun ? words.trimLeft() : words;
    final end = first ? from.indexOf('\n') : -1;
    runs.add(_Run(end < 0 ? from : from.substring(0, end), marks));
    return end >= 0;
  }

  bool chip(md.Element mention) {
    runs.add(_Run.chip(_MentionMark.mentionOf(mention)));
    return false;
  }

  for (final node in nodes) {
    final ended = switch (node) {
      md.Text(:final text) => add(text),
      md.Element(tag: _MentionMark.tag) => chip(node),
      md.Element(tag: 'br') => add('\n'),
      md.Element(tag: 'img') => add(node.attributes['alt'] ?? ''),
      md.Element(:final tag, :final children?) => _runsOf(
        children,
        marks.and(tag),
        runs,
        first: first,
      ),
      _ => false,
    };
    if (ended) return true;
  }
  return false;
}

/// Some of a line's words, and the [marks] they are drawn with.
@immutable
class _Run {
  const _Run(this.words, [this.marks = const _Marks()]) : chip = null;

  /// A chat's chip ([chip]), its words `@name`, as a line reads it.
  _Run.chip(Mention this.chip)
    : words = '@${chip.name}',
      marks = const _Marks();

  final String words;
  final _Marks marks;

  /// The chat whose chip it draws in place of its words; null for words.
  final Mention? chip;
}

/// The marks a line draws: bold, italic, struck and code, as the bubble's
/// own (MessageText's sheet and its code spans).
@immutable
class _Marks {
  const _Marks({
    this.bold = false,
    this.italic = false,
    this.struck = false,
    this.code = false,
  });

  final bool bold;
  final bool italic;
  final bool struck;
  final bool code;

  /// These marks and [tag]'s, a Markdown element's.
  _Marks and(String tag) => _Marks(
    bold: bold || tag == 'strong',
    italic: italic || tag == 'em',
    struck: struck || tag == 'del',
    code: code || tag == 'code',
  );

  /// Their style on words of [fontSize]: code in the bubble's code type, as
  /// much smaller than the words as a bubble's, its weight and slant its own.
  TextStyle? style(Palette palette, double fontSize) =>
      !(bold || italic || struck || code)
      ? null
      : TextStyle(
          fontFamily: code ? Fonts.code : null,
          fontFamilyFallback: code ? Fonts.fallback : null,
          fontSize: code ? fontSize * _CodeSpan._size / FontSizes.m : null,
          color: code ? palette.code : null,
          fontWeight: code
              ? FontWeight.w400
              : bold
              ? FontWeight.w600
              : null,
          fontStyle: code
              ? FontStyle.normal
              : italic
              ? FontStyle.italic
              : null,
          decoration: struck ? TextDecoration.lineThrough : null,
        );
}

/// The tags of the blocks Markdown parses to, which hold lines of their own;
/// every other tag is formatting within a line, such as bold or a code span.
const _blocks = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'blockquote',
  'pre',
  'hr',
  'ul',
  'ol',
  'li',
  'table',
  'thead',
  'tbody',
  'tr',
  'th',
  'td',
  'section',
};

/// Whether a link to [href] opens: one to a page on the web. A link of any
/// other kind draws as its words alone, since it opens nothing.
bool opensLink(String? href) => webAddressOf(href) != null;

/// Opens a link as url_launcher's `launchUrl` does, which tests stand in for.
final launchLinkProvider =
    Provider<Future<bool> Function(Uri link, {LaunchMode mode})>(
      (ref) => launchUrl,
    );

/// Opens the page at [url], a link's or an artifact's (decisions.md, *Any
/// page by its address*), as a live page among the chat's ([openLivePage];
/// live.md): on the desktop under the side panel's Pages, docked beside the
/// chat unless the panel has the window, and on the phone on its own
/// screen, claude.ai's too, Chrome's tab a choice in its ⋯ (live/p4 B;
/// A93); its head naming [from], the chat it came from, else the chat
/// open.
void openWebPage(WidgetRef ref, Uri url, {ChatId? from}) =>
    openLivePage(ref.read, url, from: from ?? ref.read(openChatIdProvider));

/// A message's words as its bubble draws them (shell.md, *Formatted
/// messages*): its Markdown, in the bubble's own type, which
/// [DefaultTextStyle] gives, through flutter_markdown_plus. Lists, quotes,
/// code and tables are styled as app.css's `.bubble` has them; a code block
/// or a table keeps its lines whole and scrolls sideways when it is wider
/// than the bubble, and a code block's lines take the colours of the
/// language its fence names, as a review's code does (A272). A link to the
/// web opens; an image shows its words, fetching nothing; a line break is
/// one, as you typed it.
///
/// A code block has its own Copy inside its top right corner, for its code
/// alone, with room on its right for it; it shows with its message's Copy
/// (chat.md, *Hover and copy*).
///
/// [onPage], as the agent's words are drawn, with no bubble (chat.md, *The
/// agent writes on the page*): each block is as wide as what it holds, up to
/// the room it has, and a code block or a table stands on the surface ground
/// (the chat page's `.b-c` rules).
///
/// A mention of an agent the app lists is its chip, a click opening its
/// chat (mentions.md, *Every message draws its mentions as chips*): one
/// written out, `@app-implementer (chat 8)`, as your words go, and an @
/// naming one bare, as an agent's may, the team of the chat its place is
/// for first ([MentionsFor]), then every other chat
/// ([mentionTargetsProvider]). Every other @ stays as it was written.
class MessageText extends ConsumerStatefulWidget {
  const MessageText(
    this.text, {
    super.key,
    this.onPage = false,
    this.images = 0,
    this.picks = false,
    this.codeGrammar,
  });

  final String text;

  /// The grammar a code block fenced with no language is read with, by its
  /// id ([grammarOf]), as a hover's takes its file's (A272; review.md,
  /// *Round 5*); none for none, such a block plain.
  final String? codeGrammar;

  /// Whether it is drawn on the page rather than in a bubble.
  final bool onPage;

  /// How many images the message carried, whose tokens in it are drawn as
  /// their numbered markers (A66): those of yours.
  final int images;

  /// Whether it's your words to the agent of the chat its place is for
  /// ([MentionsFor]), which draw each skill, command and file you picked
  /// back as its chip, as that agent got it (A175).
  final bool picks;

  /// The room between blocks (app.css's `.bubble > * + *`).
  static const blockGap = 8.0;

  @override
  ConsumerState<MessageText> createState() => _MessageTextState();
}

class _MessageTextState extends ConsumerState<MessageText>
    implements MarkdownBuilderDelegate {
  /// What opens each link drawn, which goes with the blocks.
  final _links = <GestureRecognizer>[];

  /// The code blocks too long to read on the window's thread, by their
  /// text and grammar, each asked for on a thread of its own once: none
  /// while it's read there, then its tokens, which it keeps while it shows,
  /// however many other reads the grammars have kept since.
  final _readApart = <(String, String), CodeTokens?>{};

  /// The blocks drawn, and what they were drawn from: the screen's pixels a
  /// point, and the lines' (lineRatioOf), last; and what a mention can name
  /// ([MentionTargets]).
  List<Widget>? _blocks;
  (
    String,
    bool,
    TextStyle,
    Palette,
    double,
    double?,
    int,
    MentionTargets,
    AgentDescriptor?,
    ChatShortcuts?,
    ProjectId?,
    String?,
    ({String? text, String? grammar}),
  )?
  _drawnFrom;

  /// What a mention in it can name, as it was drawn.
  MentionTargets _targets = MentionTargets.none;

  /// The agent your words in it went to, and what its box listed, as it was
  /// drawn; none where it draws no picks.
  AgentDescriptor? _agent;
  ChatShortcuts? _lists;

  /// The project whose worktrees a file's chip shows its path inside, as
  /// it was drawn.
  ProjectId? _project;

  @override
  void dispose() {
    _forgetLinks();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = DefaultTextStyle.of(context).style;
    final palette = Palette.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final chat = MentionsFor.of(context, ref);
    final targets = ref.watch(mentionTargetsProvider(chat));
    final kind = !widget.picks || chat == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (all) =>
                  all.value?.where((each) => each.id == chat).firstOrNull?.kind,
            ),
          );
    final agent = kind == null ? null : ref.watch(agentProvider(kind));
    // By their names alone, which are all it reads (A175, round 1).
    final lists = kind == null
        ? null
        : ref.watch(
            shortcutsProvider(
              ChatListsFor(chat!),
            ).select((lists) => lists.value?.named),
          );
    final project = kind == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (all) => all.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull
                  ?.projectId,
            ),
          );
    final from = (
      widget.text,
      widget.onPage,
      text,
      palette,
      ratio,
      lineRatioOf(context),
      widget.images,
      targets,
      agent,
      lists,
      project,
      widget.codeGrammar,
      switch (SuggestedLines.of(context)) {
        final lines? => (text: lines.text, grammar: lines.grammar),
        null => (text: null, grammar: null),
      },
    );
    if (_blocks == null || _drawnFrom != from) {
      _forgetLinks();
      _targets = targets;
      _agent = agent;
      _lists = lists;
      _project = project;
      _blocks = _draw(text, palette, ratio, from.$13);
      _drawnFrom = from;
    }
    // CSS sets a line's extra height evenly above and below its glyphs, and
    // the package holds each block's lines to its type's height.
    return DefaultTextHeightBehavior(
      textHeightBehavior: const TextHeightBehavior(
        leadingDistribution: TextLeadingDistribution.even,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.onPage
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: _blocks!,
      ),
    );
  }

  /// The blocks of the message, in [text]'s type on a screen that draws
  /// [ratio] pixels a point.
  List<Widget> _draw(
    TextStyle text,
    Palette palette,
    double ratio,
    ({String? text, String? grammar}) suggested,
  ) {
    final onPage = widget.onPage;
    final sheet = _sheet(text, palette, ratio);
    // A builder builds one run of blocks at a time: a diagram's code, drawn
    // only once it can't be read, takes one of its own.
    late final MarkdownBuilder Function() markdown;
    // A mermaid block, wherever it is, as its diagram, or as the code block
    // it is where it can't be read: with its Copy as a block of the
    // message's own, as any code block there ([_codeBlock]).
    Widget diagram(_DiagramBlock block) => _Diagram(
      source: block.pre.textContent,
      onPage: onPage,
      asCode: () {
        final code = markdown().build([block.pre]).single;
        return block.top
            ? _codeBlock(code, block.pre.textContent, palette)
            : code;
      },
    );
    markdown = () => MarkdownBuilder(
      delegate: this,
      selectable: false,
      styleSheet: sheet,
      // On the page, a block inside a list or a quote is as wide as what it
      // holds too.
      fitContent: onPage,
      imageDirectory: null,
      imageBuilder: null,
      checkboxBuilder: null,
      bulletBuilder: _bullet,
      builders: {
        _CodeSpan.tag: _CodeSpan(palette, (link) => createLink('', link, '')),
        _CodeLines.tag: _CodeLines(
          sheet,
          (code, fence) => _codeLines(sheet, palette, code, fence),
        ),
        _ImageMark.tag: _ImageMark(),
        _DiagramMark.tag: _DiagramMark(diagram),
        _MentionMark.tag: _MentionMark(
          // In your bubble, on the page's ground (design page 16's
          // `.msg.me .bubble .mn`).
          ground: onPage ? null : palette.page,
          open: (mention) => openMentioned(ref, mention),
        ),
        // As your bubble draws a mention (design page 39's `.msg.me
        // .bubble .mn`).
        _PickMark.tag: _PickMark(
          ground: onPage ? null : palette.page,
          project: _project,
        ),
      },
      paddingBuilders: const {},
      listItemCrossAxisAlignment: MarkdownListItemCrossAxisAlignment.baseline,
      softLineBreak: true,
    );
    final builder = markdown();
    // Each block on its own, so that blocks sit a gap apart while a list's
    // items sit closer.
    final blocks = <Widget>[];
    for (final node in _shown(
      _parseMessage(
        widget.text,
        targets: _targets,
        images: widget.images,
        agent: _agent,
        lists: _lists,
      ),
      top: true,
    )) {
      final tag = node is md.Element ? node.tag : null;
      for (final block in builder.build([node])) {
        if (blocks.isNotEmpty) {
          blocks.add(const SizedBox(height: MessageText.blockGap));
        }
        blocks.add(switch (node) {
          // A suggestion as the change it makes to its thread's lines
          // (review.md, *Round 6*'s *A note's card*).
          md.Element(tag: 'pre') when _fenceOf(node) == suggestionFence =>
            _onPageWhole(
              SuggestedChange(
                was: suggested.text,
                now: node.textContent.replaceFirst(RegExp(r'\n$'), ''),
                grammar: suggested.grammar,
                style: _CodeSpan.block(
                  text,
                ).copyWith(color: palette.codeInks.ink),
              ),
            ),
          _ when tag == 'pre' => _codeBlock(block, node.textContent, palette),
          // Its lines whole, scrolling sideways when it is wider than the
          // room it has.
          _ when tag == 'table' => _onPageWhole(
            _onSurface(
              _SideScroll(
                child: CustomPaint(
                  foregroundPainter: _LastFoot(
                    BorderSide(color: palette.line),
                    ratio: ratio,
                  ),
                  child: block,
                ),
              ),
              palette,
            ),
          ),
          _ => block,
        });
      }
    }
    return blocks;
  }

  /// [block] on the page as wide as what it holds, out to a whole pixel, so
  /// its edge draws crisp; in a bubble, as wide as the bubble.
  Widget _onPageWhole(Widget block) =>
      widget.onPage ? WholePixelWidth(child: block) : block;

  /// A code block with its own Copy inside its top right corner, for its
  /// [code] alone, without the line break that ends it. Its Copy stands on
  /// the block's ground, so that a line running under it passes under that.
  Widget _codeBlock(Widget block, String code, Palette palette) => _onPageWhole(
    Stack(
      fit: StackFit.passthrough,
      children: [
        block,
        // Its ground out to the block's line, so that a long line shows
        // nothing of itself past it.
        Positioned(
          top: _copyInset,
          right: _codeLine,
          child: _CodeCopy(
            code.replaceFirst(RegExp(r'\n$'), ''),
            ground: _codeGround(palette),
            groundPast: _copyInset - _codeLine,
          ),
        ),
      ],
    ),
  );

  /// How far a code block's Copy sits inside its corner (the chat page's
  /// `.bubble pre > .cpy`).
  static const _copyInset = 4.0;

  /// How wide the line around a code block is.
  static const _codeLine = 1.0;

  /// A code block's ground ([_codeGroundOf]).
  Color _codeGround(Palette palette) =>
      _codeGroundOf(palette, onPage: widget.onPage);

  /// A table on the page, on the surface ground with its corners rounded and
  /// room inside it (the chat page's `.b-c .msg.agent .bubble table`); in a
  /// bubble, as it is.
  Widget _onSurface(Widget table, Palette palette) => !widget.onPage
      ? table
      : Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: palette.surface,
            // A table, a box in the page (look.md, *Corners*).
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: table,
        );

  /// app.css's `.bubble` rules for what Markdown draws, on [text], the
  /// bubble's type, on a screen that draws [ratio] pixels a point.
  MarkdownStyleSheet _sheet(TextStyle text, Palette palette, double ratio) {
    final strong = text.copyWith(fontWeight: FontWeight.w600);
    // A table's type is smaller, and its line the type's own, as the page
    // draws it (Chrome rounds its ascent and descent, to 17 px).
    final table = text.copyWith(
      fontSize: FontSizes.s,
      height: 17 / FontSizes.s,
    );
    const cell = EdgeInsets.fromLTRB(0, 4, 14, 5);
    final line = BorderSide(color: palette.line);
    return MarkdownStyleSheet(
      // A link keeps a line its words have from around them, as History's
      // strike through an old block's, beside its underline.
      a: TextStyle(
        decoration: TextDecoration.combine([
          ?text.decoration,
          TextDecoration.underline,
        ]),
        decorationColor: palette.accent,
      ),
      p: text,
      pPadding: EdgeInsets.zero,
      code: _CodeSpan.block(text),
      // Headings in the bubble's own type, as its bold.
      h1: strong,
      h1Padding: EdgeInsets.zero,
      h2: strong,
      h2Padding: EdgeInsets.zero,
      h3: strong,
      h3Padding: EdgeInsets.zero,
      h4: strong,
      h4Padding: EdgeInsets.zero,
      h5: strong,
      h5Padding: EdgeInsets.zero,
      h6: strong,
      h6Padding: EdgeInsets.zero,
      em: const TextStyle(fontStyle: FontStyle.italic),
      strong: const TextStyle(fontWeight: FontWeight.w600),
      del: const TextStyle(decoration: TextDecoration.lineThrough),
      blockquote: text.copyWith(color: palette.ink2),
      img: text,
      checkbox: text.copyWith(color: palette.ink3),
      // A list's items, two apart (`.bubble li + li`).
      blockSpacing: 2,
      listIndent: _listIndent,
      listBullet: text,
      listBulletPadding: EdgeInsets.zero,
      tableHead: TextStyle(fontWeight: FontWeight.w600, color: palette.ink2),
      tableBody: table,
      tableHeadAlign: TextAlign.left,
      tablePadding: EdgeInsets.zero,
      // Each row's line along its foot, which the cell's room under it makes
      // room for: the last row's is the table's own (_LastFoot).
      tableBorder: _RowLines(line, ratio: ratio),
      // Each column as wide as what it holds, as IntrinsicColumnWidth is,
      // which the package would scroll itself; the table's own scroll
      // (_SideScroll) keeps a selection across its cells apart.
      tableColumnWidth: const MaxColumnWidth(
        IntrinsicColumnWidth(),
        IntrinsicColumnWidth(),
      ),
      tableCellsPadding: cell,
      tableHeadCellsPadding: cell,
      blockquotePadding: const EdgeInsets.only(left: 10),
      blockquoteDecoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          left: BorderSide(color: palette.line2, width: 2),
        ),
      ),
      // Its room inside, past the line around it, with room on its right for
      // its Copy.
      codeblockPadding: const EdgeInsets.fromLTRB(9, 7, 35, 7),
      codeblockDecoration: BoxDecoration(
        color: _codeGround(palette),
        borderRadius: BorderRadius.circular(Radii.card),
        border: PixelBorder.allOf(
          context,
          color: palette.line,
          width: _codeLine,
        ),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: PixelBorder.of(context, top: line),
      ),
    );
  }

  /// A list item's room before its words (`.bubble ul`'s padding).
  static const _listIndent = 18.0;

  /// A list's mark, in the room before its item: a disc, or the item's
  /// number and a stop.
  Widget _bullet(MarkdownBulletParameters bullet) => switch (bullet.style) {
    // On the item's first line, where the disc places itself.
    BulletStyle.unorderedList => const Text.rich(
      TextSpan(
        children: [
          // Its foot on the baseline, which a bubble measuring its width
          // first can find with no baseline of the disc's own.
          WidgetSpan(
            alignment: PlaceholderAlignment.aboveBaseline,
            baseline: TextBaseline.alphabetic,
            child: ListDisc(),
          ),
        ],
      ),
      textAlign: TextAlign.end,
    ),
    BulletStyle.orderedList => Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Text(
        '${bullet.index + 1}.',
        textAlign: TextAlign.end,
        softWrap: false,
        overflow: TextOverflow.visible,
      ),
    ),
  };

  /// [nodes] as the bubble shows them: a link that opens nothing as its
  /// words, an image as its words, a code span as its own element, and a
  /// mermaid block, at the [top] of the message or in a list or a quote, as
  /// its diagram's (decisions.md, *Embeds*; A346).
  List<md.Node> _shown(
    List<md.Node> nodes, {
    String? link,
    bool top = false,
  }) => [
    for (final node in nodes)
      ...switch (node) {
        md.Element(tag: 'a') when !opensLink(node.attributes['href']) => _shown(
          node.children ?? const [],
          link: link,
        ),
        md.Element(tag: 'a') => [
          _copy(
            node,
            _shown(node.children ?? const [], link: node.attributes['href']),
          ),
        ],
        md.Element(tag: 'img') => [md.Text(node.attributes['alt'] ?? '')],
        md.Element(tag: 'pre') when _fenceOf(node) == 'mermaid' => [
          _DiagramBlock(node, top: top),
        ],
        md.Element(tag: 'pre') => [node],
        md.Element(tag: 'code') => [
          md.Element(_CodeSpan.tag, node.children)
            ..attributes.addAll({'href': ?link}),
        ],
        md.Element(children: final children?) => [
          _copy(node, _shown(children, link: link)),
        ],
        _ => [node],
      },
  ];

  md.Element _copy(md.Element element, List<md.Node> children) =>
      md.Element(element.tag, children)..attributes.addAll(element.attributes);

  void _open(Uri link) => openWebPage(ref, link);

  void _forgetLinks() {
    for (final link in _links) {
      link.dispose();
    }
    _links.clear();
  }

  @override
  GestureRecognizer createLink(String text, String? href, String title) {
    final link = TapGestureRecognizer()..onTap = () => _open(Uri.parse(href!));
    _links.add(link);
    return link;
  }

  @override
  TextSpan formatText(MarkdownStyleSheet styleSheet, String code) => TextSpan(
    style: styleSheet.code,
    text: code.replaceAll(RegExp(r'\n$'), ''),
  );

  /// A code block's [code] as [formatText] draws it, in the colours of the
  /// grammar of the language its [fence] names, else, fenced with none,
  /// [MessageText.codeGrammar]'s, as a review's and Files' code take them
  /// (theme/highlight.dart): read now when that can't stall the window,
  /// else plain until read on a thread of its own, once ([_readApart]).
  TextSpan _codeLines(
    MarkdownStyleSheet sheet,
    Palette palette,
    String code,
    String? fence,
  ) {
    final plain = formatText(sheet, code);
    final grammar = fence == null ? widget.codeGrammar : grammarOfFence(fence);
    final text = plain.text;
    if (grammar == null || text == null) return plain;
    final grammars = CodeGrammar.shared;
    final apart = (text, grammar);
    final tokens = grammars.readNow(text, grammar) ?? _readApart[apart];
    if (tokens == null && !_readApart.containsKey(apart)) {
      _readApart[apart] = null;
      unawaited(
        grammars.readSoon(text, grammar).then((read) {
          if (!mounted) return;
          setState(() {
            _readApart[apart] = read;
            _blocks = null;
          });
        }),
      );
    }
    return codeLinesSpan(text, tokens ?? const {}, plain.style, palette);
  }
}

/// A list item's disc, in the colour of the words around it, drawn as Chrome
/// draws `list-style: disc` (app.css's `.bubble ul`), in whole pixels from
/// the type's ascent: two thirds of it, halved, across; its foot above the
/// baseline by what the rest of the ascent leaves; and its start before the
/// item's words by those two thirds and Chrome's own room. It sits at the end
/// of the room before them.
class ListDisc extends StatelessWidget {
  const ListDisc({super.key});

  /// Geist's ascent, a share of its size.
  static const _ascent = 1.005;

  /// The room Chrome keeps between a marker and its item's words.
  static const _room = 7;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final ascent = ((style.fontSize ?? FontSizes.m) * _ascent).round();
    final twoThirds = ascent * 2 ~/ 3;
    final across = (twoThirds + 1) ~/ 2;
    final top = 3 * (ascent - twoThirds) ~/ 2;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        end: (twoThirds + _room - across).toDouble(),
        bottom: (ascent - top - across).toDouble(),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: style.color),
        child: SizedBox.square(dimension: across.toDouble()),
      ),
    );
  }
}

/// Draws [line] along the foot of [row], inside it, as the page draws a
/// cell's `border-bottom` (app.css's `.bubble td`): on whole pixels of a
/// screen that draws [ratio] pixels a point, in the line's full colour.
void _drawFoot(Canvas canvas, Rect row, BorderSide line, double ratio) {
  // As thick as the whole pixels of the screen it covers, one at least.
  final thick = math.max(1, (line.width * ratio).floorToDouble()) / ratio;
  // Not smoothed, so the rasterizer fills whole pixels of the screen in the
  // line's full colour wherever the table sits, as the compaction marker
  // draws its lines: the table's place moves with the scroll.
  canvas.drawRect(
    Rect.fromLTRB(row.left, row.bottom - thick, row.right, row.bottom),
    Paint()
      ..color = line.color
      ..isAntiAlias = false,
  );
}

/// A table's lines between its rows, each along the foot of the row above
/// it ([_drawFoot]), where [TableBorder] centres them on the boundary, so
/// that each draws across two rows of pixels, paler. The last row's line is
/// [_LastFoot]'s.
@immutable
class _RowLines extends TableBorder {
  const _RowLines(this.line, {required this.ratio})
    : super(horizontalInside: line);

  final BorderSide line;

  /// The screen's pixels a point.
  final double ratio;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    required Iterable<double> rows,
    required Iterable<double> columns,
  }) {
    for (final foot in rows) {
      _drawFoot(
        canvas,
        Rect.fromLTRB(rect.left, rect.top, rect.right, rect.top + foot),
        line,
        ratio,
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _RowLines && other.line == line && other.ratio == ratio;

  @override
  int get hashCode => Object.hash(line, ratio);
}

/// A table's last row's line, along the foot of the table ([_drawFoot]),
/// drawn over it: the package clips a table with lines, smoothly, which
/// would pale a line inside its foot wherever the table ends between two
/// rows of pixels.
class _LastFoot extends CustomPainter {
  _LastFoot(this.line, {required this.ratio});

  final BorderSide line;

  /// The screen's pixels a point.
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) =>
      _drawFoot(canvas, Offset.zero & size, line, ratio);

  @override
  bool shouldRepaint(_LastFoot oldDelegate) =>
      oldDelegate.line != line || oldDelegate.ratio != ratio;
}

/// A code block's lines (`.bubble pre code`), as the package draws them,
/// in a [_SideScroll] rather than the package's own scroll, as a table's
/// are: a drag over them takes them where they're drawn, however far
/// they're scrolled sideways under the window's zoom, as in every
/// [GlideScrollView] (A265), and its bar, over its last line, a press on
/// its thumb alone. They take the colours of the language their fence
/// names, as a review's and Files' code does (A272).
class _CodeLines extends MarkdownElementBuilder {
  _CodeLines(this.sheet, this.format);

  /// The tag of a code block, whose lines are the text inside it.
  static const tag = 'pre';

  final MarkdownStyleSheet sheet;

  /// Its lines as the bubble's words, coloured by the grammar of the
  /// language its fence names, none for none (A272).
  final TextSpan Function(String code, String? fence) format;

  /// The language the block's fence names after its backticks, as the
  /// parser gives its code's class (`language-dart`); none for none.
  String? _fence;

  @override
  void visitElementBefore(md.Element element) => _fence = _fenceOf(element);

  @override
  Widget visitText(md.Text text, TextStyle? preferredStyle) {
    final lines = format(text.text, _fence);
    final style = lines.style ?? sheet.p;
    return _SideScroll(
      lines: false,
      child: Padding(
        padding: sheet.codeblockPadding ?? EdgeInsets.zero,
        child: Text.rich(
          lines,
          textScaler: sheet.textScaler,
          // Each line as tall as its type, as the package holds a block's.
          strutStyle: style == null
              ? null
              : StrutStyle(
                  fontFamily: style.fontFamily,
                  fontSize: style.fontSize ?? sheet.p?.fontSize,
                  height: style.height ?? sheet.p?.height,
                  leading: 0,
                  forceStrutHeight: true,
                ),
        ),
      ),
    );
  }
}

/// A code span: its words in code's type and a colour of their own, with no
/// ground and no line around them (the chat page's `.bubble code`), where a
/// code block keeps its ground. Opens its link when a link holds it.
///
/// Its words are a run of the line's own, so they break where their text
/// can, as the words around them do, and a span with no break in it, such
/// as a long path, breaks anywhere rather than run past the line (L79): a
/// box of their own, laid out apart, wrapped inside itself over the words
/// after it.
class _CodeSpan extends MarkdownElementBuilder {
  _CodeSpan(this.palette, this.linkTo);

  /// The tag the bubble gives a code span, apart from a code block's.
  static const tag = 'code-span';

  final Palette palette;

  /// What opens [link] when its words are tapped.
  final GestureRecognizer Function(String link) linkTo;

  /// A code block's lines (`.bubble pre code`), on [text], the bubble's type.
  static TextStyle block(TextStyle text) => text.copyWith(
    fontFamily: Fonts.code,
    fontSize: _size,
    fontWeight: FontWeight.w400,
    fontStyle: FontStyle.normal,
    height: 1.5,
  );

  static const _size = 12.0;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    // The type's own height, as CSS draws an inline box; its weight and
    // slant its own too, as `font` resets them. The package merges it into
    // the line's words.
    return Text.rich(
      TextSpan(
        text: element.textContent,
        recognizer: switch (element.attributes['href']) {
          final link? => linkTo(link),
          null => null,
        },
        style: TextStyle(
          inherit: false,
          fontFamily: Fonts.code,
          fontFamilyFallback: Fonts.fallback,
          fontSize: _size,
          color: palette.code,
          decoration: parentStyle?.decoration,
          decorationColor: parentStyle?.decorationColor,
        ),
      ),
    );
  }
}

/// An image's token in your words, as its numbered marker (A66).
class _ImageMark extends MarkdownElementBuilder {
  /// The tag the bubble gives an image's token.
  static const tag = 'image-mark';

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: ImageMarker(number: int.parse(element.textContent)),
        ),
      ],
    ),
  );
}

/// A mention in a message's words, as its chip ([MentionChip]), on
/// [ground], a click on it opening its chat through [open].
class _MentionMark extends MarkdownElementBuilder {
  _MentionMark({required this.ground, required this.open});

  /// The tag the bubble gives a mention.
  static const tag = 'mention';

  /// The code unit of the @ a mention starts with.
  static const at = 0x40;

  /// The attribute that keeps the words of a chat written by its number
  /// ([_ChatByNumber]), as they were written.
  static const written = 'written';

  /// The element [mention] parses to: its name its words, its chat's number
  /// its attribute.
  static md.Element element(Mention mention) =>
      md.Element.text(tag, mention.name)
        ..attributes['chat'] = '${mention.chat.value}';

  /// The mention [element] stands for, as [_MentionMark.element] made it.
  static Mention mentionOf(md.Element element) => Mention(
    ChatId(int.parse(element.attributes['chat']!)),
    element.textContent,
  );

  final Color? ground;
  final void Function(Mention mention) open;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final mention = mentionOf(element);
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: MentionChip(
              mention: mention,
              ground: ground,
              fontSize: parentStyle?.fontSize,
              onTap: () => open(mention),
            ),
          ),
        ],
      ),
    );
  }
}

/// A skill, a command or a file you picked, in your words, as its chip
/// ([ShortcutChipView]) on [ground], a file's path from [project]'s
/// worktree that holds it.
class _PickMark extends MarkdownElementBuilder {
  _PickMark({required this.ground, required this.project});

  /// The tag the bubble gives a pick.
  static const tag = 'pick';

  /// The element [chip] parses to: its value its words, its kind its
  /// attribute.
  static md.Element element(ShortcutChip chip) =>
      md.Element.text(tag, chip.value)..attributes['kind'] = chip.kind.name;

  final Color? ground;
  final ProjectId? project;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: ShortcutChipView(
            chip: ShortcutChip(
              ChipKind.values.byName(element.attributes['kind']!),
              element.textContent,
            ),
            ground: ground,
            fontSize: parentStyle?.fontSize,
            project: project,
          ),
        ),
      ],
    ),
  );
}

/// A code block's Copy, which shows with its message's, on the block's
/// [ground].
class _CodeCopy extends StatelessWidget {
  const _CodeCopy(this.code, {required this.ground, required this.groundPast});

  final String code;
  final Color ground;

  /// How far its ground reaches past it.
  final double groundPast;

  @override
  Widget build(BuildContext context) => CopyButton(
    text: code,
    label: 'Copy the code',
    shown: CopyShown.of(context),
    ground: ground,
    groundPast: groundPast,
  );
}

/// The language code block [pre]'s fence names after its backticks, as the
/// parser gives its code's class (`language-dart`); none for none.
String? _fenceOf(md.Element pre) {
  final named = pre.children
      ?.whereType<md.Element>()
      .where((child) => child.tag == 'code')
      .firstOrNull
      ?.attributes['class'];
  const marked = 'language-';
  return named != null && named.startsWith(marked)
      ? named.substring(marked.length)
      : null;
}

/// A mermaid block where Markdown put it (decisions.md, *Embeds*; A346): its
/// code block, [pre], at the [top] of the message, as a block of its own,
/// or in a list or a quote.
class _DiagramBlock extends md.Element {
  _DiagramBlock(this.pre, {required this.top}) : super.empty(_DiagramMark.tag);

  final md.Element pre;
  final bool top;
}

/// A mermaid block, wherever Markdown puts it, drawn by [draw] ([_Diagram]);
/// any other element of its tag, as a footnotes' section, as the package
/// draws it.
class _DiagramMark extends MarkdownElementBuilder {
  _DiagramMark(this.draw);

  /// The tag of a mermaid block ([_DiagramBlock]): one the package draws as
  /// a block of its own already, with nothing around it, so that no builder
  /// of the app's says it draws a block. The package adds the tag of each
  /// builder that does to its one list of block tags each time it builds
  /// (flutter_markdown_plus 1.0.12's `MarkdownBuilder.build`), which every
  /// later build of every message reads through.
  static const tag = 'section';

  final Widget Function(_DiagramBlock block) draw;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => switch (element) {
    final _DiagramBlock block => draw(block),
    _ => null,
  };
}

/// A mermaid block drawn as its diagram (decisions.md, *Embeds*; A346), in
/// the app's palette and type, on a code block's ground with room around
/// it (the decisions page's `.ediag`), scrolling sideways when it is wider
/// than the room it has, as a code block's lines do. Dagre lays out every
/// diagram, one whose words ask for ELK too (mermaid/p1 A), and the app's
/// palette colours every one, one whose words ask for a theme too
/// ([_appDirective]). One the package can't read draws [asCode], as it did
/// before diagrams drew, with why under it in one muted line.
///
/// It's laid out in the palette the theme stands at or turns to, again only
/// as its words, that palette or its place change: as the theme turns, it
/// cross-fades once to its drawing in the other ([CrossFade]), as every
/// colour does, at once with reduced motion, rather than laid out at each
/// step of the turn.
///
/// It lays out through mermaid_core and paints with mermaid_flutter's
/// [ScenePainter], the two pieces that package's own widget is made of: that
/// widget draws its error in the place of the diagram, inside whatever holds
/// it, where a block that can't be read draws outside the diagram's ground,
/// as the code block it then is.
class _Diagram extends StatefulWidget {
  const _Diagram({
    required this.source,
    required this.onPage,
    required this.asCode,
  });

  /// The diagram's words, as its block holds them.
  final String source;

  /// Whether it's on the page, where a block is as wide as what it holds,
  /// out to a whole pixel, rather than in your bubble, as wide as it.
  final bool onPage;

  /// The block drawn as its code.
  final Widget Function() asCode;

  /// How much room the diagram has around it on its ground (`.ediag`).
  static const room = 10.0;

  /// What lays every diagram out, in the app's type, as mermaid.js 11 did.
  static const mermaidOf = mermaid.Mermaid(
    measurer: FlutterTextMeasurer(),
    appearance: mermaid.MermaidAppearance.classic,
    layout: mermaid.MermaidLayout.dagre,
  );

  @override
  State<_Diagram> createState() => _DiagramState();
}

class _DiagramState extends State<_Diagram> {
  /// What [_scene] or [_error] was drawn from: the diagram's words, the
  /// theme's brightness, whose palette it takes, and its place.
  (String, Brightness, bool)? _drawnFrom;
  mermaid.RenderScene? _scene;
  Object? _error;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final from = (widget.source, brightness, widget.onPage);
    if (_drawnFrom != from) {
      _drawnFrom = from;
      final palette = brightness == Brightness.dark
          ? Palette.dark
          : Palette.light;
      final ground = _codeGroundOf(palette, onPage: widget.onPage);
      try {
        final scene = _Diagram.mermaidOf.render(
          '${widget.source}${_appDirective(palette, brightness, ground)}',
        );
        // On its block's ground, with no canvas of its own.
        _scene = mermaid.RenderScene(size: scene.size, nodes: scene.nodes);
        _error = null;
      } on Object catch (error) {
        _scene = null;
        _error = error;
      }
    }
    final palette = Palette.of(context);
    final scene = _scene;
    if (scene == null) {
      // Its code as wide as any code block where it is: as what it holds
      // on the page, as the bubble in yours.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.onPage
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          widget.asCode(),
          Text(
            _whyNotDrawn(_error),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
          ),
        ],
      );
    }
    final drawn = DecoratedBox(
      decoration: BoxDecoration(
        color: _codeGroundOf(palette, onPage: widget.onPage),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: _SideScroll(
        child: Padding(
          padding: const EdgeInsets.all(_Diagram.room),
          child: CrossFade(
            child: CustomPaint(
              key: ValueKey(brightness),
              painter: ScenePainter(scene),
              size: Size(scene.size.width, scene.size.height),
            ),
          ),
        ),
      ),
    );
    return widget.onPage ? WholePixelWidth(child: drawn) : drawn;
  }
}

/// Why a diagram wasn't drawn, in the package's words: where in its words
/// it stopped reading them, and what it found there.
String _whyNotDrawn(Object? error) => switch (error) {
  mermaid.MermaidParseException(:final message, line: final line?) =>
    'Line $line: $message',
  mermaid.MermaidParseException(:final message) => message,
  UnsupportedError(:final message?) => message,
  _ => '$error',
};

/// A code block's ground in [palette]: the surface on the page, and the
/// page in your bubble.
Color _codeGroundOf(Palette palette, {required bool onPage}) =>
    onPage ? palette.surface : palette.page;

/// What follows every diagram's words: mermaid's own directive, read last,
/// so that it outweighs the layout and the theme its words ask for, by its
/// front matter, its own directive or `flowchart-elk`. Dagre lays it out
/// (mermaid/p1 A), on mermaid's light or dark theme as [brightness] is, in
/// [palette]'s colours and the app's type, as the decisions page draws one
/// (`.ediag`): its boxes on the page's ground with a line around them, its
/// words in ink, its lines and arrows in ink 4, a line's label on the
/// diagram's [ground], and a group's box on the well with a lighter line,
/// its title in ink 2. A flowchart's line labels take its boxes' ink, as
/// mermaid draws both with the one text colour. What the page draws none
/// of, as a pie's slices, keeps mermaid's own light or dark colours.
///
/// A comment line comes first, closing a directive its words left open,
/// which would take this one in as its own end and be read as nothing.
String _appDirective(Palette palette, Brightness brightness, Color ground) {
  // CSS's `#rrggbbaa`.
  String css(Color colour) {
    final argb = colour.toARGB32();
    String hex(int byte) => byte.toRadixString(16).padLeft(2, '0');
    return '#${hex(argb >> 16 & 0xff)}${hex(argb >> 8 & 0xff)}'
        '${hex(argb & 0xff)}${hex(argb >> 24 & 0xff)}';
  }

  final config = jsonEncode({
    'layout': 'dagre',
    'theme': brightness == Brightness.dark ? 'dark' : 'default',
    'themeVariables': {
      'background': css(Colors.transparent),
      'primaryColor': css(palette.page),
      'mainBkg': css(palette.page),
      'primaryBorderColor': css(palette.line2),
      'nodeBorder': css(palette.line2),
      'primaryTextColor': css(palette.ink),
      'textColor': css(palette.ink),
      'titleColor': css(palette.ink2),
      'lineColor': css(palette.ink4),
      'arrowheadColor': css(palette.ink4),
      'edgeLabelBackground': css(ground),
      'clusterBkg': css(palette.well),
      'clusterBorder': css(palette.line),
      'fontFamily': Fonts.ui,
      'fontSize': FontSizes.s,
    },
  });
  return '\n%% }%%\n%%{init: $config}%%\n';
}

/// What scrolls sideways when it is wider than the room it has, as the
/// package scrolls a table and a code block's lines, which this stands for
/// ([_CodeLines]), so that a selection across a table's cells is copied
/// apart: its [GlideScrollView] puts
/// [SelectionLines] inside it, where the package's scroll would join them.
/// A drag over its words takes them where they're drawn, however far it's
/// scrolled, as in every [GlideScrollView] ([ScrolledSelection]), and its
/// bar, over its last row, a press on its thumb alone (A226).
class _SideScroll extends StatefulWidget {
  const _SideScroll({required this.child, this.lines = true});

  final Widget child;

  /// Whether it's copied a line break between its lines, as a table's
  /// rows are; a code block's lines are copied as their one text is
  /// ([GlideScrollView.lines]).
  final bool lines;

  @override
  State<_SideScroll> createState() => _SideScrollState();
}

class _SideScrollState extends State<_SideScroll> {
  final _scroll = WheelGlideController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: const AppScrollBehavior(thumbAlone: true),
    child: GlideScrollView(
      scrollbar: true,
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      lines: widget.lines,
      child: widget.child,
    ),
  );
}

/// The fence a suggestion's block goes by, as GitHub reads it
/// (```` ```suggestion ````): the lines that would stand in place of its
/// thread's (review.md, *Round 6*'s *A note's card*).
const suggestionFence = 'suggestion';

/// [lines], a thread's, in a ```` ```suggestion ```` block, as a note's
/// card's suggestion puts them in (review.md, *A note's card*); and where
/// the caret stands in it, at the end of their last line, to change them.
({String block, int caret}) suggestionOf(String lines) {
  final open = '```$suggestionFence\n$lines';
  return (block: '$open\n```', caret: open.length);
}

/// The lines of the thread a message is written in, as they read where it
/// was written, and the grammar their file is read with: what a suggestion
/// in it would change, drawn as removed before its own lines
/// ([SuggestedChange]). None outside a review's thread or card.
class SuggestedLines extends InheritedWidget {
  const SuggestedLines({
    super.key,
    required this.text,
    this.grammar,
    required super.child,
  });

  final String? text;
  final String? grammar;

  static SuggestedLines? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SuggestedLines>();

  @override
  bool updateShouldNotify(SuggestedLines oldWidget) =>
      oldWidget.text != text || oldWidget.grammar != grammar;
}

/// A suggestion drawn as the change it makes, as the thread will draw it
/// and Preview does (review.md, *Round 6*'s *A note's card*; page 93's
/// `.sugg`): under its head, Suggested change, the lines it changes,
/// [was], removed, then its own, [now], added, on the code's grounds and
/// signs, in their file's [grammar]'s colours. With no lines known, as
/// outside a review, its own stand alone. Its box has no ground of its
/// own, as `.sugg` has none: its head stands on what holds it, the
/// composer's grey in Preview (review-r6/p3 A, #note-d).
class SuggestedChange extends StatelessWidget {
  const SuggestedChange({
    super.key,
    required this.was,
    required this.now,
    required this.style,
    this.grammar,
  });

  final String? was;
  final String now;
  final String? grammar;

  /// Its lines' type, a code block's in the message.
  final TextStyle style;

  /// What its head says.
  static const label = 'Suggested change';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    List<Widget> side(String text, {required bool added}) {
      final grammar = this.grammar;
      final tokens = grammar == null
          ? null
          : CodeGrammar.shared.readNow(text, grammar);
      return [
        for (final (at, line) in text.split('\n').indexed)
          SuggestedLine(
            key: ValueKey((added, at)),
            text: line,
            added: added,
            style: style,
            span: codeSpan(
              line.isEmpty ? ' ' : line,
              tokens?[at + 1] ?? const [],
              style,
              palette,
            ),
          ),
      ];
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control(26)),
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              border: PixelBorder.of(
                context,
                bottom: BorderSide(color: palette.line),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: FontSizes.xs,
                fontWeight: FontWeight.w500,
                color: palette.ink3,
              ),
            ),
          ),
          if (was case final was?) ...side(was, added: false),
          ...side(now, added: true),
        ],
      ),
    );
  }
}

/// One line of a [SuggestedChange], [added] or removed: its sign, − or +,
/// and its [text], on an added line's ground or a removed one's, as the
/// code draws them ([CodeInks.added], [CodeInks.removed]).
class SuggestedLine extends StatelessWidget {
  const SuggestedLine({
    super.key,
    required this.text,
    required this.added,
    required this.style,
    required this.span,
  });

  final String text;
  final bool added;
  final TextStyle style;
  final TextSpan span;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      label: '${added ? 'Added' : 'Removed'}: $text',
      excludeSemantics: true,
      child: Container(
        color: added ? palette.codeInks.added : palette.codeInks.removed,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 14,
              child: Text(
                added ? '+' : '−',
                style: style.copyWith(
                  color: added ? palette.positive : palette.negative,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text.rich(span, maxLines: 1, softWrap: false),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
