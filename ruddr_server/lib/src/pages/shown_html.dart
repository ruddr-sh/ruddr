import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/markdown_file.dart' show FileLines;
import 'package:ruddr_client/page_loads.dart';

/// Leaves in [nodes], a Markdown file's as its page is drawn of them, only what
/// a page shows (S959; pages.md, *A Markdown file is a page*): what stands in a
/// file is shown, and never run. The HTML the file brings is [shownHtml], and a
/// link goes, and a picture loads, only where [_reaches] says, a link to
/// anywhere else being its words. What stands for a node has its [lines].
void keepShown(List<md.Node> nodes, Map<md.Node, FileLines> lines) {
  void put(int at, md.Node node) {
    if (lines[nodes[at]] case final own?) lines[node] = own;
    nodes[at] = node;
  }

  for (var at = 0; at < nodes.length; at++) {
    final node = nodes[at];
    if (node is md.Text) {
      if (node.text.contains('<')) put(at, md.Text(shownHtml(node.text)));
    } else if (node is md.Element) {
      if (node.children case final children?) keepShown(children, lines);
      final attributes = node.attributes;
      if (attributes['href'] case final href? when !_reaches(href)) {
        put(at, md.Element('span', node.children));
        continue;
      }
      if (attributes['src'] case final src? when !_reaches(src, loads: true)) {
        attributes.remove('src');
      }
      attributes.updateAll((_, value) => _quoted(value));
    }
  }
}

/// [html], the HTML a Markdown file brings where it stands, a tag alone or a
/// block of them, with what a page shows of it (S959), a list, as GitHub's: the
/// elements [_words] and [_own] name, each with the attributes that say how it
/// looks, where it goes or what it loads. Of any other, its words alone stand;
/// one whose words are no words of the page ([_unshown]) isn't there at all. Of
/// those GitHub writes out ([_asWritten]), a tag nothing closes here reads as
/// it's written, as in a sentence about a `<script>`. A comment isn't there
/// either.
///
/// Every tag is written anew from what was read of it, and any other `<` as
/// `&lt;`, so what a browser makes of a tag that breaks its rules, or never
/// ends, is what was read here.
String shownHtml(String html) => edited(html, _changes(html));

Iterable<({int start, int end, String text})> _changes(String html) sync* {
  final lastEnd = html.lastIndexOf('>');
  // Those nothing closes from here on, each looked for once.
  final unclosed = <String>{};
  // Whether a tag still ends: one that doesn't takes the rest for itself.
  var tagsEnd = true;
  int next;
  for (var at = html.indexOf('<'); at != -1; at = html.indexOf('<', next)) {
    if (html.startsWith('<!--', at)) {
      final end = html.indexOf('-->', at + 2);
      next = end == -1 ? html.length : end + 3;
      yield (start: at, end: next, text: '');
      continue;
    }
    final tag = tagsEnd && at < lastEnd ? _tag.matchAsPrefix(html, at) : null;
    final end = tag == null ? -1 : endOfTag(html, tag.end);
    if (tag == null || end == -1) {
      if (tag != null) tagsEnd = false;
      // What a browser reads as a comment up to its `>`, as a doctype, or a `<`
      // that stands for itself.
      final aside = at < lastEnd && _aside.matchAsPrefix(html, at) != null;
      next = aside ? html.indexOf('>', at) + 1 : at + 1;
      yield (start: at, end: next, text: aside ? '' : '&lt;');
      continue;
    }
    next = end;
    final name = tag[2]!.toLowerCase();
    final closes = tag[1]!.isNotEmpty;
    if (_unshown.contains(name)) {
      final close = closes || unclosed.contains(name)
          ? null
          : closeOf(name, html, end);
      if (close == null) {
        if (!closes) unclosed.add(name);
        yield (
          start: at,
          end: end,
          text: _asWritten.contains(name)
              ? html.substring(at, end).replaceAll('<', '&lt;')
              : '',
        );
        continue;
      }
      next = endOfTag(html, close + 2 + name.length);
      if (next == -1) next = html.length;
      yield (start: at, end: next, text: '');
      continue;
    }
    final own = _own[name] ?? (_words.contains(name) ? const <String>{} : null);
    yield (
      start: at,
      end: end,
      text: switch (own) {
        null => '',
        _ when closes => '</$name>',
        _ => _opened(name, own, html, tag.end, end),
      },
    );
  }
}

/// The tag of [html] from its name's end, [from], to its own, [end], that opens
/// [name], with what it keeps: its [own] attributes and those of any. None for a
/// link to where a page's don't go, whose words stand by themselves.
String _opened(String name, Set<String> own, String html, int from, int end) {
  final kept = StringBuffer('<$name');
  for (final MapEntry(:key, value: at) in attributesIn(
    html,
    from,
    end,
  ).entries) {
    if (!own.contains(key) && !_any.contains(key)) continue;
    if (at == null) {
      kept.write(' $key');
      continue;
    }
    var value = html.substring(at.start, at.end);
    switch (key) {
      case 'href' when !_reaches(value):
        return '';
      case 'src' || 'poster' when !_reaches(value, loads: true):
      case 'srcset'
          when !value.split(',').every((each) => _reaches(each, loads: true)):
        continue;
      case 'style':
        value = value.split(';').where(_look.hasMatch).join(';');
        if (value.isEmpty) continue;
    }
    kept.write(' $key="${_quoted(value)}"');
  }
  return '$kept>';
}

/// [value], an attribute's as written, its references unread, as it stands
/// between two `"`: with no `<` either, as a heading's tags stand in the page's
/// title too, which a `</title` would end.
String _quoted(String value) =>
    value.replaceAll('"', '&quot;').replaceAll('<', '&lt;');

/// Whether [address], an attribute's as written, is the web's, a mail's or one
/// beside the page, as a file's or a heading's; or, for one the page [loads], a
/// picture, a film or a sound written in the address itself. One that writes its
/// start in references, as `javascript&colon;`, is none.
bool _reaches(String address, {bool loads = false}) {
  final read = address.trim().replaceAll('&amp;', '&');
  return _web.hasMatch(read) ||
      loads && _inItself.hasMatch(read) ||
      !_elsewhere.hasMatch(read);
}

final _web = RegExp('^(?:https?|mailto):', caseSensitive: false);

final _inItself = RegExp('^data:(?:image|video|audio)/', caseSensitive: false);

/// A `:`, or a reference, which may be read as one, before an address's first
/// `/`, `?` or `#`: what stands before it is no file's name.
final _elsewhere = RegExp(r'^[^/?#]*(?::|&(?:#|\w+;))');

/// A tag as it opens or closes, its `/`, then its name.
final _tag = RegExp(r'<(/?)([a-zA-Z][^\s/>]*)');

/// What starts what a browser reads as a comment but isn't written as one.
final _aside = RegExp(r'<(?:[!?]|/(?![a-zA-Z]))');

/// The attributes any element keeps.
const _any = {
  'align', 'aria-hidden', 'aria-label', 'dir', 'id', 'lang', 'style', //
  'title',
};

/// The elements that show words, tables and folds with no attribute of their
/// own.
const _words = {
  'abbr', 'address', 'article', 'aside', 'b', 'bdi', 'bdo', 'big', //
  'blockquote', 'caption', 'center', 'cite', 'code', 'dd', 'del', 'dfn',
  'div', 'dl', 'dt', 'em', 'figcaption', 'figure', 'footer', 'h1', 'h2',
  'h3', 'h4', 'h5', 'h6', 'header', 'hgroup', 'i', 'ins', 'kbd', 'mark',
  'nav', 'p', 'picture', 'pre', 'q', 'rp', 'rt', 'ruby', 's', 'samp',
  'section', 'small', 'span', 'strike', 'strong', 'sub', 'summary', 'sup',
  'tt', 'u', 'ul', 'var', 'wbr',
};

/// The elements with attributes of their own, and those they keep.
const _own = {
  'a': {'href', 'name'},
  'audio': {'controls', 'loop', 'muted', 'src'},
  'br': {'clear'},
  'col': {'span', 'width'},
  'colgroup': {'span', 'width'},
  'details': {'open'},
  'font': {'color', 'face', 'size'},
  'hr': {'color', 'size', 'width'},
  'img': {
    'alt', 'border', 'height', 'hspace', 'sizes', 'src', 'srcset', //
    'vspace', 'width',
  },
  'li': {'value'},
  'ol': {'reversed', 'start', 'type'},
  'source': {'height', 'media', 'sizes', 'src', 'srcset', 'type', 'width'},
  'table': {'bgcolor', 'border', 'cellpadding', 'cellspacing', 'width'},
  'tbody': {'valign'},
  'td': _cell,
  'tfoot': {'valign'},
  'th': _cell,
  'thead': {'valign'},
  'time': {'datetime'},
  'tr': {'bgcolor', 'valign'},
  'video': {
    'autoplay', 'controls', 'height', 'loop', 'muted', 'playsinline', //
    'poster', 'src', 'width',
  },
};

const _cell = {
  'bgcolor', 'colspan', 'height', 'nowrap', 'rowspan', 'scope', //
  'valign', 'width',
};

/// The elements whose words are none of the page's: a program, a look, a
/// drawing's parts, a field, or what a frame shows where frames don't.
const _unshown = {'svg', 'template', ..._asWritten};

/// The elements GitHub's flavour never lets by (its *Disallowed Raw HTML*),
/// whose words a browser reads no tags in.
const _asWritten = {
  'iframe', 'noembed', 'noframes', 'plaintext', 'script', 'style', //
  'textarea', 'title', 'xmp',
};

/// What a `style` keeps, one of its declarations at a time: an element's own
/// size, room and look, in plain words and figures. None loads anything, by a
/// `url()`, or has the element stand over what's outside it, by its position or
/// by less than no room.
final _look = RegExp(
  r'^\s*(?:(?:m(?:ax|in)-)?(?:width|height)'
  r'|(?:margin|padding)(?:-(?:top|right|bottom|left))?'
  r'|(?:text|vertical)-align|float|clear|display|white-space'
  r'|(?:background-)?color|font-(?:size|style|weight)|line-height'
  r'|border(?:-collapse|-radius)?|list-style-type|image-rendering)'
  r'\s*:(?:[\w\s#%.,!]|(?<=[a-z])-(?=[a-z]))+$',
  caseSensitive: false,
);
