// The selectors that a question on a Markdown page names its element by (`--on`),
// as a browser reads them on the page the server draws (A756): the app draws the
// page itself, and finds the same element on it.

/// An element as a selector sees it.
class SelectedElement<T> {
  SelectedElement(
    this.tag,
    this.of, {
    this.attributes = const {},
    SelectedElement<T>? around,
  }) : _around = around {
    around?._holds.add(this);
  }

  final String tag;
  final Map<String, String> attributes;

  /// What it is on the page: the element of a note there, or the one that holds it,
  /// for one among its words.
  final T of;

  final SelectedElement<T>? _around;
  final _holds = <SelectedElement<T>>[];

  List<SelectedElement<T>> get _beside => _around?._holds ?? [this];

  /// Those beside it that stand before it, and all that hold it, each the nearest
  /// first.
  Iterable<SelectedElement<T>> get _before =>
      _beside.take(_beside.indexOf(this)).toList().reversed;
  Iterable<SelectedElement<T>> get _over sync* {
    for (var over = _around; over != null; over = over._around) {
      yield over;
    }
  }

  /// Itself and all it holds, each before what it holds.
  Iterable<SelectedElement<T>> get _down sync* {
    yield this;
    for (final each in _holds) {
      yield* each._down;
    }
  }

  /// The first of it and what it holds that [selector] names; null for none, and
  /// for one that no browser reads.
  SelectedElement<T>? select(String selector) {
    final names = _Reader(selector).list();
    return names == null ? null : _down.where(names).firstOrNull;
  }
}

typedef _Names = bool Function(SelectedElement<Object?> each);

/// How the element before one in a selector stands to it.
enum _Way { around, over, before, beside }

/// Reads a selector, from its start on.
final class _Reader {
  _Reader(this._text);

  final String _text;
  var _at = 0;

  bool get _done => _at >= _text.length;
  bool _next(String says) {
    if (!_text.startsWith(says, _at)) return false;
    _at += says.length;
    return true;
  }

  String? _match(RegExp pattern) {
    final match = pattern.matchAsPrefix(_text, _at);
    if (match == null) return null;
    _at = match.end;
    return match[0];
  }

  /// Selectors apart by commas, all the text, or, [inside] a pseudo-class, up to
  /// its end; null for anything else.
  _Names? list({bool inside = false, bool within = false}) {
    final any = <_Names>[];
    do {
      _match(_blanks);
      final each = _one(within: within);
      if (each == null) return null;
      any.add(each);
      _match(_blanks);
    } while (_next(','));
    if (inside ? !_next(')') : !_done) return null;
    return (each) => any.any((names) => names(each));
  }

  /// One selector: its elements, each after how it stands to the one before.
  /// [within] another, it's of what that holds, or holds itself after a `>`.
  _Names? _one({required bool within}) {
    final steps = <(_Way, _Names)>[];
    var way = within && _next('>') ? _Way.over : _Way.around;
    _match(_blanks);
    while (true) {
      final names = _element();
      if (names == null) return null;
      steps.add((way, names));
      final spaced = _match(_blanks) != null;
      if (_done || _text[_at] == ',' || _text[_at] == ')') break;
      if (_next('>')) {
        way = _Way.over;
      } else if (_next('+')) {
        way = _Way.before;
      } else if (_next('~')) {
        way = _Way.beside;
      } else if (spaced) {
        way = _Way.around;
      } else {
        return null;
      }
      _match(_blanks);
    }

    // [from], the one it's of what that holds; null for the page's own.
    bool fits(
      SelectedElement<Object?> each,
      int step, [
      SelectedElement<Object?>? from,
    ]) {
      final (way, names) = steps[step];
      if (!names(each)) return false;
      if (step == 0) {
        return from == null ||
            (way == _Way.over
                ? identical(each._around, from)
                : each._over.contains(from));
      }
      bool before(SelectedElement<Object?> other) =>
          fits(other, step - 1, from);
      return switch (way) {
        _Way.over => each._over.take(1).any(before),
        _Way.around => each._over.any(before),
        _Way.before => each._before.take(1).any(before),
        _Way.beside => each._before.any(before),
      };
    }

    final last = steps.length - 1;
    return within
        ? (each) => each._down.skip(1).any((held) => fits(held, last, each))
        : (each) => fits(each, last);
  }

  /// What one element is: its tag, its name, its classes, its attributes, and where
  /// it stands; null for none, and for what isn't read.
  _Names? _element() {
    final all = <_Names>[];
    final tag = _next('*') ? '*' : _name();
    if (tag != null && tag != '*') {
      final its = tag.toLowerCase();
      all.add((each) => each.tag == its);
    }
    var some = tag != null;
    while (true) {
      final _Names? more;
      if (_next('#')) {
        final id = _name();
        more = id == null ? null : (each) => each.attributes['id'] == id;
      } else if (_next('.')) {
        final name = _name();
        more = name == null
            ? null
            : (each) => _wordsOf(each.attributes['class']).contains(name);
      } else if (_next('[')) {
        more = _attribute();
      } else if (!_text.startsWith('::', _at) && _next(':')) {
        more = _state();
      } else {
        break;
      }
      if (more == null) return null;
      all.add(more);
      some = true;
    }
    return some ? (each) => all.every((names) => names(each)) : null;
  }

  /// A tag, a class or an element's own name, a letter written by its number as
  /// CSS writes one no name starts with.
  String? _name() {
    final name = StringBuffer();
    while (!_done) {
      if (_match(_letters) case final letters?) {
        name.write(letters);
      } else if (_next(r'\')) {
        if (_match(_number) case final number?) {
          final unit = int.parse(number.trim(), radix: 16);
          if (unit == 0 || unit > 0x10ffff) return null;
          name.writeCharCode(unit);
        } else if (!_done) {
          name.write(_text[_at++]);
        }
      } else {
        break;
      }
    }
    return name.isEmpty ? null : '$name';
  }

  _Names? _attribute() {
    _match(_blanks);
    final name = _name()?.toLowerCase();
    if (name == null) return null;
    _match(_blanks);
    if (_next(']')) return (each) => each.attributes.containsKey(name);
    final how = _match(_compares);
    if (how == null) return null;
    _match(_blanks);
    final quoted = _match(_quoted);
    final wanted = quoted == null
        ? _name()
        : quoted
              .substring(1, quoted.length - 1)
              .replaceAllMapped(_escaped, (each) => each[1]!);
    if (wanted == null) return null;
    _match(_blanks);
    final alike = _match(_anyCase) != null;
    _match(_blanks);
    if (!_next(']')) return null;
    String cased(String text) => alike ? text.toLowerCase() : text;
    final value = cased(wanted);
    return (each) {
      final its = switch (each.attributes[name]) {
        final its? => cased(its),
        null => null,
      };
      if (its == null) return false;
      return switch (how) {
        '=' => its == value,
        '~=' => _wordsOf(its).contains(value),
        '|=' => its == value || its.startsWith('$value-'),
        // Nothing is in every text for a browser.
        _ when value.isEmpty => false,
        '^=' => its.startsWith(value),
        r'$=' => its.endsWith(value),
        _ => its.contains(value),
      };
    };
  }

  /// What `:` says of an element: where it stands among those beside it, or what it
  /// is, isn't or holds.
  _Names? _state() {
    final name = _name()?.toLowerCase();
    if (name == null) return null;
    if (!_next('(')) {
      return switch (name) {
        'first-child' => _stands((place) => place == 1),
        'last-child' => _stands((place) => place == 1, last: true),
        'only-child' => (each) => each._beside.length == 1,
        'first-of-type' => _stands((place) => place == 1, ofTag: true),
        'last-of-type' => _stands(
          (place) => place == 1,
          ofTag: true,
          last: true,
        ),
        'only-of-type' =>
          (each) =>
              each._beside.where((other) => other.tag == each.tag).length == 1,
        'root' => (each) => each._around == null,
        'link' || 'any-link' =>
          (each) => each.tag == 'a' && each.attributes.containsKey('href'),
        'checked' => (each) => each.attributes.containsKey('checked'),
        _ => null,
      };
    }
    switch (name) {
      case 'nth-child' ||
          'nth-of-type' ||
          'nth-last-child' ||
          'nth-last-of-type':
        final places = _places();
        if (places == null || !_next(')')) return null;
        return _stands(
          places,
          ofTag: name.endsWith('of-type'),
          last: name.startsWith('nth-last'),
        );
      case 'is' || 'where':
        return list(inside: true);
      case 'not':
        final others = list(inside: true);
        return others == null ? null : (each) => !others(each);
      case 'has':
        return list(inside: true, within: true);
      default:
        return null;
    }
  }

  /// Which places a formula names, as `3`, `odd` or `2n + 1`.
  bool Function(int place)? _places() {
    _match(_blanks);
    final match = _formula.matchAsPrefix(_text, _at);
    if (match == null) return null;
    _at = match.end;
    _match(_blanks);
    int numbered(String text) => switch (text.replaceAll(_blanks, '')) {
      '' || '+' => 1,
      '-' => -1,
      final number => int.parse(number),
    };
    final (each, from) = switch (match) {
      _ when match[1] != null => (2, match[1]!.toLowerCase() == 'odd' ? 1 : 0),
      _ when match[4] != null => (0, int.parse(match[4]!)),
      _ => (numbered(match[2]!), match[3] == null ? 0 : numbered(match[3]!)),
    };
    return (place) => each == 0
        ? place == from
        : (place - from) % each == 0 && (place - from) ~/ each >= 0;
  }

  static _Names _stands(
    bool Function(int place) at, {
    bool ofTag = false,
    bool last = false,
  }) => (each) {
    final beside = [
      for (final other in each._beside)
        if (!ofTag || other.tag == each.tag) other,
    ];
    final place = beside.indexOf(each);
    return at(last ? beside.length - place : place + 1);
  };

  static List<String> _wordsOf(String? text) =>
      text?.split(_blanks) ?? const [];

  static final _blanks = RegExp(r'\s+');
  static final _letters = RegExp(r'[\w\-\u0080-\uffff]+');
  static final _number = RegExp(r'[0-9a-fA-F]{1,6}\s?');
  static final _compares = RegExp(r'[~|^$*]?=');
  static final _quoted = RegExp(
    r'"(?:[^"\\]|\\.)*"|'
    r"'(?:[^'\\]|\\.)*'",
  );
  static final _escaped = RegExp(r'\\(.)');
  static final _anyCase = RegExp(r'i(?=\s*\])', caseSensitive: false);
  static final _formula = RegExp(
    r'(odd|even)\b|([+-]?\d*)n(?:\s*([+-]\s*\d+))?|([+-]?\d+)',
    caseSensitive: false,
  );
}
