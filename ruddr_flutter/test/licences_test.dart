import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/licences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Given the elk the app\'s lock holds, with its files headed EPL-2.0 alone and those headed EPL-2.0 OR GPL-3.0-or-later, ',
    () {
      late Directory elk;

      setUpAll(() {
        elk = _lockedPackage('elk');
      });

      group('when the app registers its licences and they are read, ', () {
        late List<LicenseEntry> entries;

        setUpAll(() async {
          registerLicences();
          entries = await LicenseRegistry.licenses
              .where((entry) => entry.packages.contains('elk'))
              .where(
                (entry) => entry.paragraphs.any(
                  (p) => p.text.contains('Eclipse Public License 2.0'),
                ),
              )
              .toList()
              .timeout(const Duration(seconds: 30));
        });

        test('then one entry under elk names the version the lock holds.', () {
          expect(entries, hasLength(1));
          expect(
            entries.single.paragraphs.first.text,
            startsWith('Portions of elk ${_versionOf(elk)}, '),
          );
        });

        test(
          'then it lists each file headed EPL-2.0 alone by its path under "Under the EPL-2.0 alone:".',
          () {
            expect(
              _listedUnder(entries.single, 'Under the EPL-2.0 alone:'),
              _headed(elk, 'EPL-2.0'),
            );
          },
        );

        test(
          'then it lists each file headed EPL-2.0 OR GPL-3.0-or-later by its path under the heading that takes them under the EPL-2.0.',
          () {
            expect(
              _listedUnder(
                entries.single,
                'Under the EPL-2.0 or the GPL-3.0-or-later, taken here under '
                'the EPL-2.0:',
              ),
              _headed(elk, 'EPL-2.0 OR GPL-3.0-or-later'),
            );
          },
        );

        test(
          'then it says where their source is, the Eclipse Layout Kernel\'s and its Dart port\'s.',
          () {
            expect(
              entries.single.paragraphs.elementAt(1).text,
              'Their source: the Eclipse Layout Kernel, '
              'https://github.com/eclipse-elk/elk, and its Dart port and '
              'generators, https://github.com/orestesgaolin/mermaid.',
            );
          },
        );

        test(
          'then it ends with the EPL-2.0\'s text as the locked elk ships it, line by line.',
          () {
            final shipped = LineSplitter.split(
              File('${elk.path}/licenses/EPL-2.0.txt').readAsStringSync(),
            ).where((line) => line.isNotEmpty).toList();
            final paragraphs = entries.single.paragraphs.toList();

            expect(
              paragraphs
                  .skip(paragraphs.length - shipped.length)
                  .map((p) => p.text),
              shipped,
            );
          },
        );
      });
    },
  );
}

/// The root of [name] as this package's resolved packages place it.
Directory _lockedPackage(String name) {
  final config = File('.dart_tool/package_config.json');
  final packages = (jsonDecode(config.readAsStringSync()) as Map)['packages'];
  final entry = (packages as List).cast<Map>().singleWhere(
    (p) => p['name'] == name,
  );
  final root = Directory.fromUri(
    config.absolute.uri.resolve(entry['rootUri'] as String),
  ).path;
  return Directory(
    root.endsWith('/') ? root.substring(0, root.length - 1) : root,
  );
}

String _versionOf(Directory package) => RegExp(
  r'^version: (\S+)$',
  multiLine: true,
).firstMatch(File('${package.path}/pubspec.yaml').readAsStringSync())![1]!;

/// The package's `lib/` files whose first SPDX line names [identifier]
/// exactly, by their path in the package, in order.
List<String> _headed(Directory package, String identifier) {
  final spdx = RegExp(r'SPDX-License-Identifier: (.+)$', multiLine: true);
  return [
    for (final file in Directory(
      '${package.path}/lib',
    ).listSync(recursive: true))
      if (file is File &&
          file.path.endsWith('.dart') &&
          spdx.firstMatch(file.readAsStringSync())?[1]?.trim() == identifier)
        file.path.substring(package.path.length + 1).replaceAll(r'\', '/'),
  ]..sort();
}

/// The paths [entry] lists, indented, after its paragraph [heading].
List<String> _listedUnder(LicenseEntry entry, String heading) => entry
    .paragraphs
    .skipWhile((p) => p.text != heading)
    .skip(1)
    .takeWhile((p) => p.indent == 1)
    .map((p) => p.text)
    .toList();
