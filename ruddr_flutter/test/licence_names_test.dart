import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/licences.dart';
import 'package:ruddr_flutter/src/model/licence.dart';

// The parts Licences lists of what the app itself is built with (A412;
// changelog.md, *Licences*): what Flutter packs of its packages' LICENSEs,
// and what the app adds beside them.

/// The entries of the NOTICES Flutter packs with the app, which its registry
/// leaves out under a test.
Future<List<LicenseEntry>> _packed() async {
  final notices = await rootBundle.load('NOTICES.Z');
  final all = utf8.decode(gzip.decode(Uint8List.sublistView(notices)));
  return [
    for (final notice in all.split('\n${'-' * 80}\n'))
      if (notice.split('\n\n') case [final names, ...final text])
        LicenseEntryWithLineBreaks(names.split('\n'), text.join('\n\n')),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Given the packages the app is built with,', () {
    late List<LicenseEntry> entries;

    setUpAll(() async {
      registerLicences();
      entries = [
        ...await _packed(),
        ...await LicenseRegistry.licenses.toList().timeout(
          const Duration(seconds: 30),
        ),
      ];
    });

    group('when their parts are made,', () {
      late List<LicencePart> parts;

      setUpAll(() {
        final made = LicenceParts();
        made.take(entries).length;
        parts = made.all;
      });

      test('then no name is a copyright, a licence or an address.', () {
        expect(
          [
            for (final part in parts)
              if (_noName.hasMatch(part.name)) part.name,
          ],
          isEmpty,
          reason:
              "A package's LICENSE has a line of 80 dashes, which Flutter "
              'splits it at: add what it reads as names to misreadNames.',
        );
      });

      test(
        'then each name an entry gives is one part, a misread one its package.',
        () {
          final given = {
            for (final entry in entries)
              for (final name in entry.packages)
                misreadNames[name]?.package ?? name,
          };

          expect(
            [for (final part in parts) part.name]..sort(),
            [...given]..sort(),
          );
        },
      );

      test('then Material Icons is under the CC BY 4.0.', () {
        expect(
          parts.singleWhere((part) => part.name == 'Material Icons').licences,
          ['CC BY 4.0'],
        );
      });

      test(
        'then positioned_sliver_list has the three texts of its LICENSE.',
        () {
          final part = parts.singleWhere(
            (part) => part.name == 'positioned_sliver_list',
          );

          // Its LICENSE's own words, of version 0.2.5: what each text starts
          // with, and a line it alone holds under that.
          expect(
            [
              for (final text in part.texts)
                [for (final paragraph in text) paragraph.text],
            ],
            unorderedEquals([
              allOf(
                _startsWith(
                  'Copyright (c) 2024 Matej Knopp, Superlist and the '
                  'contributors Copyright (c) 2026 The Otzaria contributors',
                ),
                contains('MIT LICENSE'),
              ),
              allOf(
                _startsWith(
                  'lib/src/compat/ and test/compat/ contain code ported from '
                  'scrollable_positioned_list '
                  '(https://github.com/google/flutter.widgets), licensed as '
                  'follows:',
                ),
                contains(
                  startsWith(
                    'Copyright 2018 the Dart project authors, Inc. All '
                    'rights reserved.',
                  ),
                ),
              ),
              allOf(
                _startsWith(
                  'example/lib/widgets/sticky_header/'
                  'sliver_sticky_header.dart is adapted from '
                  'flutter_sticky_header '
                  '(https://github.com/letsar/flutter_sticky_headers):',
                ),
                contains('Copyright (c) 2018 Romain Rastel'),
              ),
            ]),
          );
        },
      );
    });

    test('when their names are read, '
        'then each misread one is still among them.', () {
      final given = {for (final entry in entries) ...entry.packages};

      expect(
        misreadNames.keys.where((name) => !given.contains(name)),
        isEmpty,
        reason:
            'The locked positioned_sliver_list no longer splits so: take '
            'what is gone out of misreadNames.',
      );
    });
  });
}

/// What no part's name holds. An address, not `http` alone, which names
/// packages.
final _noName = RegExp('copyright|licensed|https?://', caseSensitive: false);

/// A text whose first paragraph is [words].
Matcher _startsWith(String words) =>
    isA<List<String>>().having((text) => text.first, 'its first words', words);
