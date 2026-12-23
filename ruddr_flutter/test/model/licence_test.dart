import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/licence.dart';

import '../support/licence_fixtures.dart';

// What a licence's text says it is, and the parts the registry's entries
// make (changelog.md, *Licences*; A412).

/// What the text of an entry that says [text] names.
List<String> _named(String text) =>
    licencesOf(licensed(['part'], text).paragraphs.toList());

/// The parts [entries] make, taken in whole.
List<LicencePart> _partsOf(List<LicenseEntry> entries) {
  final parts = LicenceParts();
  parts.take(entries).length;
  return parts.all;
}

/// [part]'s texts, each as its words.
List<String> _textsOf(LicencePart part) => [
  for (final text in part.texts)
    text.map((paragraph) => paragraph.text).join('\n'),
];

void main() {
  test("Given MIT's text under a copyright line, "
      'when it is read, '
      'then it names MIT.', () {
    expect(_named(LicenceTexts.mit('Ada')), ['MIT']);
  });

  test("Given MIT's text with no title, "
      'when it is read, '
      'then it names MIT by its wording.', () {
    expect(
      _named(LicenceTexts.mit('Ada').replaceFirst('MIT License\n\n', '')),
      ['MIT'],
    );
  });

  test("Given BSD's text with its clauses for the source and the binary, "
      'when it is read, '
      'then it names BSD 2-Clause.', () {
    expect(_named(LicenceTexts.bsd2('Ada')), ['BSD 2-Clause']);
  });

  test("Given BSD's text with a third clause, that no name endorses, "
      'when it is read, '
      'then it names BSD 3-Clause.', () {
    expect(_named(LicenceTexts.bsd3('Ada')), ['BSD 3-Clause']);
  });

  test("Given BSD's three clauses as a source file's comment, "
      'when it is read, '
      'then it names BSD 3-Clause.', () {
    final comment = LicenceTexts.bsd3(
      'Ada',
    ).split('\n').map((line) => '// $line').join('\n');

    expect(_named(comment), ['BSD 3-Clause']);
  });

  test("Given Apache's title and version, "
      'when they are read, '
      'then they name Apache 2.0.', () {
    expect(_named(LicenceTexts.apache), ['Apache 2.0']);
  });

  test(
    "Given a font's words that it is under the SIL Open Font License, Version 1.1, "
    'when they are read, '
    'then they name OFL 1.1.',
    () {
      expect(_named(LicenceTexts.geist), ['OFL 1.1']);
    },
  );

  test("Given the Eclipse Public License's title, "
      'when it is read, '
      'then it names EPL 2.0.', () {
    expect(_named(LicenceTexts.epl), ['EPL 2.0']);
  });

  test("Given a text under either MIT's licence or Apache's, "
      'when it is read, '
      'then it names the two as one choice.', () {
    expect(_named(LicenceTexts.either), ['MIT or Apache 2.0']);
  });

  test("Given MIT's text and then BSD's three clauses in one text, "
      'when it is read, '
      'then it names both, in their order.', () {
    expect(
      _named('${LicenceTexts.mit('Ada')}\n\n${LicenceTexts.bsd3('Ada')}'),
      ['MIT', 'BSD 3-Clause'],
    );
  });

  test("Given a BSD grant of three clauses and then one of two in one text, "
      'when it is read, '
      'then it names each by its own clauses, in their order.', () {
    expect(
      _named('${LicenceTexts.bsd3('Ada')}\n\n${LicenceTexts.bsd2('Lee')}'),
      ['BSD 3-Clause', 'BSD 2-Clause'],
    );
  });

  test("Given a BSD grant of two clauses and then one of three in one text, "
      'when it is read, '
      'then it names each by its own clauses, in their order.', () {
    expect(
      _named('${LicenceTexts.bsd2('Ada')}\n\n${LicenceTexts.bsd3('Lee')}'),
      ['BSD 2-Clause', 'BSD 3-Clause'],
    );
  });

  test(
    'Given a BSD grant of two clauses with its disclaimer, and under it another text that no name endorses, '
    'when it is read, '
    'then it names BSD 2-Clause.',
    () {
      expect(
        _named('''
${LicenceTexts.bsd2('Ada')}

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS "AS IS".

The name of Tide must not be used to endorse or promote products derived from
this software.'''),
        ['BSD 2-Clause'],
      );
    },
  );

  test(
    "Given a line that a project is dual-licensed under the Unlicense and MIT licenses, "
    'when it is read, '
    'then it names the two as one choice.',
    () {
      expect(
        _named(
          'This project is dual-licensed under the Unlicense and MIT licenses.',
        ),
        ['Unlicense or MIT'],
      );
    },
  );

  test(
    "Given a line that a project is licensed under Apache's licence or MIT's, each with its file and address, "
    'when it is read, '
    'then it names the two as one choice.',
    () {
      expect(
        _named('''
Licensed under the Apache License, Version 2.0 <LICENSE-APACHE or
http://www.apache.org/licenses/LICENSE-2.0> or the MIT license <LICENSE-MIT or
http://opensource.org/licenses/MIT>, at your option.'''),
        ['Apache 2.0 or MIT'],
      );
    },
  );

  test('Given a text that says MIT OR Apache-2.0 alone, '
      'when it is read, '
      'then it names the two as one choice.', () {
    expect(_named('MIT OR Apache-2.0'), ['MIT or Apache 2.0']);
  });

  test(
    "Given a line that a project is licensed under Apache's licence and MIT's, with no choice, "
    'when it is read, '
    'then it names no choice.',
    () {
      expect(
        _named(
          'Licensed under the Apache License, Version 2.0 and the MIT license.',
        ),
        ['Apache 2.0'],
      );
    },
  );

  test('Given a text that points at a BSD-style licence in another file, '
      'when it is read, '
      'then it names none.', () {
    expect(
      _named(
        'Use of this source code is governed by a BSD-style license that can '
        'be found in the LICENSE file.',
      ),
      isEmpty,
    );
  });

  test('Given one entry whose text covers tide and harbor, '
      'when the parts are made, '
      'then harbor and tide are a part each, with that text.', () {
    final parts = _partsOf([
      licensed(['tide', 'harbor'], 'Kept by its authors.'),
    ]);

    expect(
      [for (final part in parts) (part.name, _textsOf(part).join('|'))],
      [('harbor', 'Kept by its authors.'), ('tide', 'Kept by its authors.')],
    );
  });

  test("Given two entries for atlas, MIT's text and the EPL's, "
      'when the parts are made, '
      'then atlas is one part, with both texts and MIT · EPL 2.0.', () {
    final parts = _partsOf([
      licensed(['atlas'], LicenceTexts.mit('Ada')),
      licensed(['atlas'], LicenceTexts.epl),
    ]);

    expect(
      [for (final part in parts) (part.name, part.licence, part.texts.length)],
      [('atlas', 'MIT · EPL 2.0', 2)],
    );
  });

  test(
    'Given an entry for atlas that lets you choose the Unlicense or MIT, and one with the text of each, '
    'when the parts are made, '
    'then atlas says the choice alone, and holds the three texts.',
    () {
      final parts = _partsOf([
        licensed(['atlas'], LicenceTexts.mit('Ada')),
        licensed(
          ['atlas'],
          '''
This project is dual-licensed under the Unlicense and MIT licenses.

You may use this code under the terms of either license.''',
        ),
        licensed(['atlas'], LicenceTexts.unlicense),
      ]);

      expect(
        [
          for (final part in parts)
            (part.name, part.licence, part.texts.length),
        ],
        [('atlas', 'Unlicense or MIT', 3)],
      );
    },
  );

  test(
    'Given an entry for atlas that lets you choose, one that says the same the other way round, and one under BSD, '
    'when the parts are made, '
    'then atlas says the choice once, and BSD beside it.',
    () {
      final parts = _partsOf([
        licensed(['atlas'], 'MIT OR Apache-2.0'),
        licensed(['atlas'], 'Apache-2.0 OR MIT'),
        licensed(['atlas'], LicenceTexts.bsd2('Ada')),
      ]);

      expect(
        [for (final part in parts) part.licence],
        ['MIT or Apache 2.0 · BSD 2-Clause'],
      );
    },
  );

  test('Given entries for tide, Harbor and atlas, '
      'when the parts are made, '
      'then they stand from A to Z, whatever the case.', () {
    final parts = _partsOf([
      licensed(['tide'], 'Tide.'),
      licensed(['Harbor'], 'Harbor.'),
      licensed(['atlas'], 'Atlas.'),
    ]);

    expect([for (final part in parts) part.name], ['atlas', 'Harbor', 'tide']);
  });
}
