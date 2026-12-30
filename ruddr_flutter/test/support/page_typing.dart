import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page_text.dart' show PagePlace;
import 'package:ruddr_flutter/src/model/page_typing.dart';

// A Markdown page's text as its typing's tests write it, with its caret in it
// (docs.md, *You type into the page*; A757).

/// What stands for the caret, or for each end of what's selected.
const _caret = '¦';

/// The page of [written], a Markdown file's text, as you type in it, its caret
/// where its `¦` is; or what's between two of them selected. A Mermaid block that
/// [draws] says is drawn; with none, each stands as its lines.
PageTyping typingIn(String written, {bool Function(String words)? draws}) {
  final base = written.indexOf(_caret);
  final extent = written.lastIndexOf(_caret);
  final typing = PageTyping(
    MarkdownEdits.of(1, written.replaceAll(_caret, '')),
    draws: draws,
  );
  typing.select(
    PagePlace.written(base),
    PagePlace.written(extent == base ? base : extent - 1),
  );
  return typing;
}

/// [typing]'s text, with its caret in it as [typingIn] has it.
String written(PageTyping typing) {
  final value = typing.value;
  final (base, extent) = (value.base.offset, value.extent.offset);
  final text = value.text.replaceRange(extent, extent, _caret);
  return typing.selects ? text.replaceRange(base, base, _caret) : text;
}

/// What [typing]'s page shows, a row a line, a table's cells apart.
String shown(PageTyping typing) => [
  for (final row in typing.rows)
    [for (final field in row.fields) field.text].join(' / '),
].join('\n');

/// Types [words] into [typing], a letter at a time.
void typeIn(PageTyping typing, String words) {
  for (final letter in words.split('')) {
    typing.type(letter);
  }
}

/// Presses Backspace [times] times.
void eraseIn(PageTyping typing, int times) {
  for (var time = 0; time < times; time++) {
    typing.erase();
  }
}
