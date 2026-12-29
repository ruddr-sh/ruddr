import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// A part of what Ruddr is made with, as Licences lists it (changelog.md,
/// *Licences*): its [name], what its texts say their licences are, by name,
/// and the [texts] themselves, each once, in the order they were read.
@immutable
class LicencePart {
  const LicencePart({
    required this.name,
    required this.licences,
    required this.texts,
  });

  final String name;

  /// Each licence its texts name ([licencesOf]), once, in their order; none
  /// for a part whose texts name none. Two that any of its texts lets you
  /// choose between stand as that choice alone, though others hold each
  /// whole.
  final List<String> licences;

  final List<LicenceText> texts;

  /// Its licences as its row says them, as "MIT · EPL 2.0"; empty for none.
  String get licence => licences.join(' · ');
}

/// A licence's text, by its paragraphs.
typedef LicenceText = List<LicenseParagraph>;

/// Gathers what Flutter's [LicenseRegistry] holds into the parts Licences
/// lists: each name once, with every text that names it, from A to Z
/// whatever the case.
class LicenceParts {
  final _texts = <String, List<LicenceText>>{};
  final _licences = <String, Set<String>>{};

  /// Takes in [entries], a small step each time it's asked for the next,
  /// so that whoever reads them stops as often as it needs: the registry
  /// holds megabytes of text.
  Iterable<void> take(Iterable<LicenseEntry> entries) sync* {
    for (final entry in entries) {
      final text = List<LicenseParagraph>.unmodifiable(entry.paragraphs);
      yield null;
      final licences = licencesOf(text);
      for (final name in entry.packages) {
        if (!misreadNames.containsKey(name)) _add(name, text, licences);
      }
      // What was read as names is the first paragraph of the text.
      final misread = {for (final name in entry.packages) ?misreadNames[name]};
      for (final (:package, :paragraph) in misread) {
        final whole = [LicenseParagraph(paragraph, 0), ...text];
        _add(package, whole, licences);
      }
      yield null;
    }
  }

  void _add(String name, LicenceText text, List<String> licences) {
    (_texts[name] ??= []).add(text);
    (_licences[name] ??= {}).addAll(licences);
  }

  /// The parts it has taken in.
  List<LicencePart> get all {
    final names = [..._texts.keys]
      ..sort((a, b) {
        final whatever = a.toLowerCase().compareTo(b.toLowerCase());
        return whatever != 0 ? whatever : a.compareTo(b);
      });
    return [
      for (final name in names)
        LicencePart(
          name: name,
          licences: List.unmodifiable(_settled(_licences[name]!)),
          texts: List.unmodifiable(_texts[name]!),
        ),
    ];
  }
}

/// What Flutter reads as a package's name that is none, each with the
/// package it is of and the paragraph it is from.
///
/// Flutter splits a LICENSE at its lines of 80 dashes, and takes the first
/// paragraph of each part as the names of the packages it covers. The
/// LICENSE of positioned_sliver_list has such lines, for the code it ports,
/// and names no package under them: its own copyright and what each part
/// says it is of came as names, and it had no row of its own.
const misreadNames = {
  'Copyright (c) 2024 Matej Knopp, Superlist and the contributors': _own,
  'Copyright (c) 2026 The Otzaria contributors': _own,
  'lib/src/compat/ and test/compat/ contain code ported from '
          'scrollable_positioned_list':
      _compat,
  '(https://github.com/google/flutter.widgets), licensed as follows:': _compat,
  'example/lib/widgets/sticky_header/sliver_sticky_header.dart is adapted '
          'from':
      _header,
  'flutter_sticky_header '
          '(https://github.com/letsar/flutter_sticky_headers):':
      _header,
};

const _own = (
  package: 'positioned_sliver_list',
  paragraph:
      'Copyright (c) 2024 Matej Knopp, Superlist and the contributors '
      'Copyright (c) 2026 The Otzaria contributors',
);

const _compat = (
  package: 'positioned_sliver_list',
  paragraph:
      'lib/src/compat/ and test/compat/ contain code ported from '
      'scrollable_positioned_list '
      '(https://github.com/google/flutter.widgets), licensed as follows:',
);

const _header = (
  package: 'positioned_sliver_list',
  paragraph:
      'example/lib/widgets/sticky_header/sliver_sticky_header.dart is '
      'adapted from flutter_sticky_header '
      '(https://github.com/letsar/flutter_sticky_headers):',
);

/// What [text] says its licence is, by the name people know it by: read from
/// its title, or from the wording that defines it, as BSD's clauses. None
/// where it says neither, never a guess. One that holds several names each,
/// in their order, and one that lets you choose between two names the two as
/// one, "MIT or Apache 2.0", by a line that says so or by holding both.
List<String> licencesOf(LicenceText text) {
  final words = _wordsOf(text);
  final found = <(int, String)>[
    for (final (name, says) in _licences)
      for (final each in says)
        if (words.indexOf(each) case final at when at >= 0) (at, name),
    ..._bsdIn(words),
    ..._choicesIn(words),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final names = _settled({for (final (_, name) in found) name});
  return names.length == 2 &&
          !names.any((name) => name.contains(_or)) &&
          _eithers.any(words.contains)
      ? [names.join(_or)]
      : names;
}

/// What stands between two licences you choose between; no licence's own
/// name holds it.
const _or = ' or ';

/// [licences] without what a choice among them says already: the two it is
/// between, each by itself, and the same choice the other way round.
List<String> _settled(Set<String> licences) {
  final choices = <String, Set<String>>{};
  for (final each in licences.where((each) => each.contains(_or))) {
    final two = {...each.split(_or)};
    if (!choices.values.any((other) => setEquals(other, two))) {
      choices[each] = two;
    }
  }
  return [
    for (final each in licences)
      if (each.contains(_or)
          ? choices.containsKey(each)
          : !choices.values.any((two) => two.contains(each)))
        each,
  ];
}

/// [text]'s words on one line, in lower case, a space between each and the
/// next: any quote as `"`, and what marks a line as a comment left out, as
/// a licence copied out of a source file has it.
String _wordsOf(LicenceText text) {
  final length = text.fold(0, (sum, each) => sum + each.text.length + 1);
  final words = Uint16List(length);
  var end = 0;
  // Where the word being read starts, and whether it only marks a comment.
  var start = 0;
  var marks = true;
  void close() {
    if (marks) {
      end = start;
    } else {
      words[end++] = 0x20;
    }
    start = end;
    marks = true;
  }

  for (final paragraph in text) {
    for (final unit in paragraph.text.codeUnits) {
      switch (unit) {
        case 0x20 || 0x09 || 0x0a || 0x0d || 0xa0:
          close();
        case 0x22 || 0x27 || 0x60 || 0x2018 || 0x2019 || 0x201c || 0x201d:
          // Two in a row, as TeX quotes, are one.
          if (end == start || words[end - 1] != 0x22) words[end++] = 0x22;
          marks = false;
        default:
          marks = marks && (unit == 0x2a || unit == 0x2f || unit == 0x23);
          words[end++] = unit >= 0x41 && unit <= 0x5a ? unit + 0x20 : unit;
      }
    }
    close();
  }
  return String.fromCharCodes(words, 0, end);
}

/// What a text says that lets you choose between the two licences it holds.
const _eithers = ['under either ', 'under the terms of either '];

/// Each place [words] say in one line that you may choose between two
/// licences, which it names in short: "licensed under the Apache License,
/// Version 2.0 or the MIT license", "dual-licensed under the Unlicense and
/// MIT licenses" or "MIT OR Apache-2.0".
Iterable<(int, String)> _choicesIn(String words) sync* {
  for (final (says, past) in _choiceLines) {
    for (var at = words.indexOf(says); at >= 0;) {
      final from = past ? at + says.length : at;
      final two = _twoNamed.matchAsPrefix(words, from);
      // "And" is a choice only where it says dual.
      if (two != null &&
          (two[2] == 'or' || words.startsWith('dual', math.max(0, at - 5)))) {
        yield (at, '${_named(two[1]!)}$_or${_named(two[3]!)}');
      }
      at = words.indexOf(says, at + says.length);
    }
  }
}

/// How a line that names two licences starts, and whether they come after
/// that, rather than being it.
const _choiceLines = [
  ('licensed under ', true),
  ('licenced under ', true),
  ('mit or apache', false),
  ('apache-2.0 or mit', false),
];

/// Two licences named in short, with what may stand after the first: its
/// file, its address or a footnote's number.
final _twoNamed = RegExp(
  r'(?:the )?(apache(?: license)?,?[ -]\(?(?:version )?2\.0\)?|mit|unlicense)'
  r'(?: licen[sc]es?| <[^>]*>| \[\d+\]| or(?= <))*,? (or|and) (?:the )?'
  r'(apache(?: license)?,?[ -]\(?(?:version )?2\.0\)?|mit|unlicense)(?![a-z])',
);

/// The licence named in short as [said] by [_twoNamed].
String _named(String said) => switch (said) {
  'mit' => 'MIT',
  'unlicense' => 'Unlicense',
  _ => 'Apache 2.0',
};

/// The licences known by their title or by the wording that only they have,
/// as [_wordsOf] writes them.
const _licences = [
  (
    'MIT',
    [
      'permission is hereby granted, free of charge, to any person obtaining '
          'a copy of this software and associated documentation files (the '
          '"software"), to deal in the software without restriction',
    ],
  ),
  (
    'ISC',
    [
      'permission to use, copy, modify, and/or distribute this software for '
          'any purpose with or without fee is hereby granted, provided that '
          'the above copyright notice and this permission notice appear in '
          'all copies',
      'permission to use, copy, modify, and distribute this software for '
          'any purpose with or without fee is hereby granted, provided that '
          'the above copyright notice and this permission notice appear in '
          'all copies',
    ],
  ),
  (
    'Apache 2.0',
    [
      'apache license version 2.0, january 2004',
      'apache license, version 2.0, january 2004',
      'licensed under the apache license, version 2.0',
      'spdx-license-identifier: apache-2.0',
    ],
  ),
  (
    'OFL 1.1',
    ['sil open font license version 1.1', 'sil open font license, version 1.1'],
  ),
  ('EPL 2.0', ['eclipse public license - v 2.0']),
  (
    'MPL 2.0',
    [
      'mozilla public license version 2.0 1. definitions',
      'mozilla public license, version 2.0 1. definitions',
      'subject to the terms of the mozilla public license, v. 2.0',
    ],
  ),
  (
    'Zlib',
    [
      'the origin of this software must not be misrepresented; you must not '
          'claim that you wrote the original software',
    ],
  ),
  ('Unicode 3.0', ['unicode license v3']),
  ('Boost 1.0', ['boost software license - version 1.0']),
  ('CC0 1.0', ['cc0 1.0 universal']),
  (
    'CC BY 4.0',
    ['creative commons attribution 4.0 international public license'],
  ),
  (
    'CC BY-SA 3.0',
    ['creative commons attribution-sharealike 3.0 unported license'],
  ),
  (
    'CDLA Permissive 2.0',
    ['community data license agreement - permissive - version 2.0'],
  ),
  (
    'Unlicense',
    [
      'this is free and unencumbered software released into the public '
          'domain',
    ],
  ),
  ('PolyForm Shield 1.0.0', ['polyform shield license 1.0.0']),
  ('SSPL 1.0', ['server side public license version 1, october']),
  (
    'LGPL 2.1',
    ['gnu lesser general public license version 2.1, february 1999'],
  ),
  ('LGPL 3.0', ['gnu lesser general public license version 3, 29 june 2007']),
  ('GPL 2.0', ['gnu general public license version 2, june 1991']),
  ('GPL 3.0', ['gnu general public license version 3, 29 june 2007']),
];

/// Each place [words] grant what BSD's licences do, and which one it is, by
/// the clauses of that grant alone, up to its disclaimer or the next grant:
/// the source's and the binary's; that no one's name endorses what's made
/// with it; and that ads name who made it.
Iterable<(int, String)> _bsdIn(String words) sync* {
  const grant =
      'redistribution and use in source and binary forms, with or without '
      'modification, are permitted provided that the following conditions are '
      'met';
  for (var at = words.indexOf(grant); at >= 0;) {
    final next = words.indexOf(grant, at + grant.length);
    final disclaimer = words.indexOf('this software is provided', at);
    final ends = [next, disclaimer, words.length].where((end) => end >= 0);
    final clauses = words.substring(at, ends.reduce(math.min));
    if (clauses.contains('source code must retain the above copyright') &&
        clauses.contains('binary form must reproduce the above copyright')) {
      final count =
          2 +
          (clauses.contains('endorse or promote products derived from')
              ? 1
              : 0) +
          (clauses.contains('advertising materials mentioning features')
              ? 1
              : 0);
      yield (at, 'BSD $count-Clause');
    }
    at = next;
  }
}
