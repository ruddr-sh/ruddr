import 'package:flutter/foundation.dart';
import 'package:ruddr_client/word_edits.dart' show diffOf;

// What changed between two versions of a page (decisions.md, *One version
// per round*; pages.md, *K4's results*): both as rendered, the page's own
// script run, compared element by element, aligned by their subtrees.

/// An element of a page as rendered, in document order, as the app's script
/// reads it: how deep it is, where it is by the index of each element on
/// its way down, its tag, a hash of its attributes but `style` and a
/// Markdown block's lines (`data-lines`; S408), a hash of its own text, and
/// the start of that text.
@immutable
class RenderedElement {
  const RenderedElement({
    required this.depth,
    required this.path,
    required this.tag,
    required this.attributes,
    required this.ownText,
    this.textStart = '',
  });

  /// [json], one element as the script gives it:
  /// `[depth, path, tag, attributes, ownText, textStart]`.
  factory RenderedElement.fromJson(List<dynamic> json) => RenderedElement(
    depth: (json[0] as num).toInt(),
    path: json[1] as String,
    tag: json[2] as String,
    attributes: json[3] as String,
    ownText: json[4] as String,
    textStart: json.length > 5 ? json[5] as String : '',
  );

  final int depth;

  /// Where it is, as `html>body:2>main:2>p:3`: each element's tag and its
  /// place among its parent's elements, from 1.
  final String path;

  final String tag;

  /// A hash of its attributes, `style` and `data-lines` left out.
  final String attributes;

  /// A hash of its own text, that of its text nodes alone.
  final String ownText;

  /// Its own text's first 80 characters.
  final String textStart;

  /// What it is in itself, which a change to it changes.
  String get signature => '$depth|$tag|$attributes|$ownText';

  @override
  bool operator ==(Object other) =>
      other is RenderedElement &&
      other.depth == depth &&
      other.path == path &&
      other.tag == tag &&
      other.attributes == attributes &&
      other.ownText == ownText &&
      other.textStart == textStart;

  @override
  int get hashCode =>
      Object.hash(depth, path, tag, attributes, ownText, textStart);
}

/// What changed from one version of a page to another, as the newer one
/// renders: the elements that changed in themselves and those that came,
/// the topmost of each new subtree, never one inside another, by their
/// paths in the newer version, scripts left out, as the app outlines and
/// counts them.
@immutable
class PageChanges {
  const PageChanges(this.outline);

  /// None: the versions render alike.
  static const none = PageChanges([]);

  /// The paths of the elements the app outlines, in document order.
  final List<String> outline;

  /// How many changes the bar counts: as many as it outlines.
  int get count => outline.length;

  @override
  bool operator ==(Object other) =>
      other is PageChanges && listEquals(other.outline, outline);

  @override
  int get hashCode => Object.hashAll(outline);
}

/// What changed from [older] to [newer], each a version as rendered. The
/// elements are aligned by their whole subtrees first, so that a row added
/// among rows alike stands as the one that came; then each that didn't
/// align is read: one at a path the older had too changed in itself when
/// its own signature differs, and only holds a change otherwise; one at a
/// path the older hadn't came. Of an element so read and one inside it,
/// only the outer is outlined, unless it changed in its attributes alone,
/// as a drawing's list of states does: then what changed inside it is
/// (decisions.md, *One version per round*). Null when more than
/// [maxEdits] differ.
PageChanges? changesOf(
  List<RenderedElement> older,
  List<RenderedElement> newer, {
  int maxEdits = 3000,
}) {
  final diff = diffOf(
    _subtreeSignatures(older),
    _subtreeSignatures(newer),
    maxEdits: maxEdits,
  );
  if (diff == null) return null;
  final gone = {for (final i in diff.deleted) older[i].path: i};
  final came = <int>[];
  final changed = <int>[];
  // Those changed in their attributes alone.
  final restyled = <String>{};
  for (final j in diff.inserted) {
    switch (gone[newer[j].path]) {
      case null:
        came.add(j);
      case final i when older[i].signature != newer[j].signature:
        changed.add(j);
        if (older[i].ownText == newer[j].ownText) restyled.add(newer[j].path);
    }
  }
  final cameAt = {for (final j in came) newer[j].path};
  final topmost = [
    for (final j in came)
      if (!cameAt.contains(parentPathOf(newer[j].path))) j,
  ];
  final candidates = [
    for (final j in [...changed, ...topmost]..sort())
      if (newer[j].tag != 'script') newer[j],
  ];
  // Never one outline inside another: of an element and one inside it, the
  // outer is outlined, but one changed in its attributes alone gives way to
  // what changed inside it. In document order, what's inside an element
  // comes right after it.
  final outline = <String>[];
  String? outer;
  for (final (n, element) in candidates.indexed) {
    final path = element.path;
    if (outer != null && path.startsWith('$outer>')) continue;
    final next = n + 1 < candidates.length ? candidates[n + 1].path : null;
    if (restyled.contains(path) && (next?.startsWith('$path>') ?? false)) {
      continue;
    }
    outline.add(path);
    outer = path;
  }
  return PageChanges(outline);
}

/// The path of the element that holds the one at [path]; empty for the
/// root.
String parentPathOf(String path) {
  final end = path.lastIndexOf('>');
  return end < 0 ? '' : path.substring(0, end);
}

/// Each element's signature with its whole subtree's: its own, then a hash
/// of its children's, each with theirs, so that elements alike in
/// themselves but holding different things don't align.
List<String> _subtreeSignatures(List<RenderedElement> elements) {
  final out = List<String>.filled(elements.length, '');
  // The hashes of the children met so far, by their depth, newest first:
  // the walk goes from the end, so each element's children come before it.
  final pending = <int, List<String>>{};
  for (var i = elements.length - 1; i >= 0; i--) {
    final element = elements[i];
    final children = (pending.remove(element.depth + 1) ?? const <String>[])
        .reversed
        .join(',');
    final own = element.signature;
    final hash =
        '${_fnv('$own[$children]').toRadixString(36)}'
        '.${children.length}';
    out[i] = '$own#$hash';
    (pending[element.depth] ??= []).add(hash);
  }
  return out;
}

/// FNV-1a over [text]'s code units: steady from run to run, as Dart's
/// hashCode of a string needn't be.
int _fnv(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}
