import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart' show LineRun;

import 'code_grammar.dart' show codeLanguages, grammarOfFence;
import 'page_change.dart';
import 'page_edits.dart' show PageDid;
import 'page_elements.dart' show ItemPlace;
import 'page_text.dart' show TypedWords;

// What a Markdown page says to a screen reader (docs.md, *You type into the page*;
// A761): what each block is, before its own words. It's said in words, as Windows
// and macOS are told of no list, no table and no heading's level.

/// What a row of a page is, as a screen reader says it.
@immutable
final class PageHeard {
  const PageHeard(this.kinds, {this.level});

  /// What each of its texts is, a table's row's one for each cell; empty for one
  /// that is its words alone, as a paragraph's.
  final List<String> kinds;

  /// Which level of heading it is; null for any other.
  final int? level;

  @override
  bool operator ==(Object other) =>
      other is PageHeard &&
      other.level == level &&
      listEquals(other.kinds, kinds);

  @override
  int get hashCode => Object.hash(level, Object.hashAll(kinds));
}

/// What [part] is: what your changes made of it, what it stands in, the place of
/// the [item] it begins, if any, and its own kind.
PageHeard pageHeardOf(PagePart part, {ItemPlace? item}) {
  final block = part.block.block;
  final own = block.within.whereType<MarkdownItem>().lastOrNull;
  final over = [
    switch (part.stands) {
      PageStands.gone => 'removed',
      PageStands.came => 'added',
      PageStands.edited => 'changed',
      PageStands.same => null,
    },
    for (final holder in block.within)
      switch (holder) {
        MarkdownQuote(:final alert) => alert?.label ?? 'quote',
        MarkdownItem() when item != null && identical(holder, own) => _itemAt(
          holder,
          item,
        ),
        MarkdownItem() => null,
      },
  ].nonNulls;
  final kinds = switch (block) {
    MarkdownHeading(:final level) => ['heading $level'],
    MarkdownRow() => _cellsOf(block, part.block.words.length),
    MarkdownCodeLine() => [_codeAt(block)],
    MarkdownBreak() => ['line across'],
    MarkdownWritten(:final kind) => [_undrawn(kind)],
    MarkdownParagraph() => [''],
  };
  return PageHeard([
    for (final (at, kind) in kinds.indexed)
      _said([if (at == 0) ...over, if (kind.isNotEmpty) kind]),
  ], level: block is MarkdownHeading ? block.level : null);
}

String _said(List<String> kinds) {
  final all = kinds.join(', ');
  return all.isEmpty ? all : all[0].toUpperCase() + all.substring(1);
}

/// An item by its place, and by its number too where that's another.
String _itemAt(MarkdownItem item, ItemPlace at) {
  final (:place, :count, :level) = at;
  final number = item.number;
  return [
    if (number == null || number == place)
      '${item.checked == null ? 'item' : 'task'} $place of $count'
    else
      'item $number, $place of $count',
    if (level > 1) 'level $level',
    switch (item.checked) {
      true => 'ticked',
      false => 'not ticked',
      null => null,
    },
  ].nonNulls.join(', ');
}

/// Each of [row]'s [cells] by its column's head and its row, the head's own by
/// their columns.
List<String> _cellsOf(MarkdownRow row, int cells) {
  final MarkdownRow(:table, :lines) = row;
  final heads = _headsOf(table);
  if (row.isHead) {
    return [
      for (var at = 0; at < cells; at++) 'column ${at + 1} of ${heads.length}',
    ];
  }
  // Its head and the line under that come before its rows.
  final place = lines.first - table.lines.first - 1;
  final count = table.lines.last - table.lines.first - 1;
  return [
    for (var at = 0; at < cells; at++)
      '${switch (heads.elementAtOrNull(at)) {
        final head? when head.isNotEmpty => head,
        _ => 'column ${at + 1}',
      }}, row $place of $count',
  ];
}

List<String> _headsOf(MarkdownTable table) => [
  for (final part in table.node.children ?? const <md.Node>[])
    if (part case md.Element(
      tag: 'thead',
      children: [final md.Element row, ...],
    ))
      for (final cell in row.children ?? const <md.Node>[])
        cell.textContent.trim(),
];

/// A line of code by its place, the first by its block's language too.
String _codeAt(MarkdownCodeLine line) {
  final MarkdownCode(:own, :language) = line.code;
  final (first, last) = switch (own) {
    (:final first, :final last) => (first, last),
    null => (line.lines.first, line.lines.first),
  };
  final place = line.lines.first - first + 1;
  final named = place == 1 ? _languageOf(language) : null;
  return '${named == null ? 'code' : '$named code'}, '
      'line $place of ${last - first + 1}';
}

String? _languageOf(String? fence) {
  if (fence == null || fence.trim().isEmpty) return null;
  final id = grammarOfFence(fence);
  return codeLanguages.where((each) => each.id == id).firstOrNull?.name ??
      fence.trim().split(RegExp(r'\s')).first;
}

String _undrawn(MarkdownUndrawn kind) => switch (kind) {
  MarkdownUndrawn.frontMatter => 'front matter',
  MarkdownUndrawn.html => 'HTML',
  MarkdownUndrawn.module => 'import or export',
  MarkdownUndrawn.component => 'component',
  MarkdownUndrawn.directive => 'directive',
  MarkdownUndrawn.definition => "a link's address",
  MarkdownUndrawn.footnote => 'footnote',
  MarkdownUndrawn.unread => 'Markdown',
};

/// What a Mermaid block's drawing is.
const diagramHeard = 'Diagram';

/// The words the file gives a picture, [alt]; what it is, for one it gives none.
String pictureHeard(String? alt) => switch (alt?.trim()) {
  final said? when said.isNotEmpty => said,
  _ => 'Picture',
};

/// What [run] says: its letters, or, for a picture, that one's own words.
String _heardIn(LineRun run) =>
    run.marks.picture == null ? run.words : pictureHeard(run.marks.alt);

/// The links among [field]'s words, each by its letters and by what it's heard as.
List<({int from, int to, String words})> linksHeardIn(TypedWords field) {
  final links = <({int from, int to, String words})>[];
  String? last;
  var from = 0;
  for (final run in field.words.runs) {
    final to = from + run.words.length;
    final link = run.marks.link;
    if (link != null) {
      // One in several runs, as with a word of it in bold.
      final begun = link == last ? links.removeLast() : null;
      links.add((
        from: begun?.from ?? from,
        to: to,
        words: '${begun?.words ?? ''}${_heardIn(run)}',
      ));
    }
    last = link;
    from = to;
  }
  return links;
}

/// What an edit did, for one who hears the page; null where what the caret comes to
/// says it, as a new item. One that moved an item in its list says that one's [kind].
String? didHeard(PageDid did, {required String kind}) => switch (did) {
  PageDid.bold => 'Bold on',
  PageDid.notBold => 'Bold off',
  PageDid.italic => 'Italic on',
  PageDid.notItalic => 'Italic off',
  PageDid.item => null,
  PageDid.listEnded => 'List ended',
  PageDid.itemIn || PageDid.itemOut => kind,
  PageDid.itemGone => 'No longer an item',
  PageDid.ticked => 'Ticked',
  PageDid.notTicked => 'Not ticked',
  PageDid.rowAdded => 'Row added',
  PageDid.code => 'Code block',
  PageDid.lineBreak => 'Line break',
};

/// Some words you type in as a screen reader has them: a picture among them by its
/// own words, which is one thing to the caret.
final class WordsHeard {
  const WordsHeard._(this.text, this._pictures);

  factory WordsHeard.of(TypedWords field) {
    final pictures = <({int from, int to, int at, int end})>[];
    final text = StringBuffer();
    var from = 0;
    for (final run in field.words.runs) {
      final to = from + run.words.length;
      final at = text.length;
      text.write(_heardIn(run));
      if (run.marks.picture != null) {
        pictures.add((from: from, to: to, at: at, end: text.length));
      }
      from = to;
    }
    return WordsHeard._(text.toString(), pictures);
  }

  final String text;

  /// Each picture's letters among the field's, and among [text].
  final List<({int from, int to, int at, int end})> _pictures;

  /// Where a caret before the field's letter [letter] stands in [text].
  int heardAt(int letter) {
    var by = 0;
    for (final (:from, :to, at: _, :end) in _pictures) {
      if (letter <= from) break;
      if (letter < to) return end;
      by = end - to;
    }
    return letter + by;
  }

  /// The letter that a caret at [heard] in [text] stands before.
  int letterAt(int heard) {
    var by = 0;
    for (final (from: _, :to, :at, :end) in _pictures) {
      if (heard <= at) break;
      if (heard < end) return to;
      by = end - to;
    }
    return heard - by;
  }

  /// What of the field's letters a reader changes that says [now] in place of [text]:
  /// those from the first up to the last by what's put there, none beside them. A
  /// picture whose own words changed changes whole. Null for no change.
  ({int from, int to, String put})? changeTo(String now) {
    if (now == text) return null;
    final most = math.min(text.length, now.length);
    var head = 0;
    while (head < most && text[head] == now[head]) {
      head++;
    }
    var foot = 0;
    while (foot < most &&
        text[text.length - 1 - foot] == now[now.length - 1 - foot]) {
      foot++;
    }
    bool cuts(int at) =>
        _pictures.any((picture) => picture.at < at && at < picture.end);
    // The same letters on both sides of a change leave it two places: the one that
    // cuts no picture.
    final changes = <({int from, int to})>[
      (from: head, to: text.length - math.min(foot, most - head)),
      (from: math.min(head, most - foot), to: text.length - foot),
    ];
    var (:from, :to) = changes.firstWhere(
      (each) => !cuts(each.from) && !cuts(each.to),
      orElse: () => changes.first,
    );
    for (final (from: _, to: _, :at, :end) in _pictures) {
      if (at < from && from < end) from = at;
      if (at < to && to < end) to = end;
    }
    return (
      from: letterAt(from),
      to: letterAt(to),
      put: now.substring(from, now.length - (text.length - to)),
    );
  }
}
