import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/licences.dart';
import 'package:ruddr_flutter/src/model/code_grammar.dart';

import '../../tool/notices.dart' as tool;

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
          'then it says where their source is, the Eclipse Layout Kernel\'s and its Dart port\'s at the version the lock holds.',
          () {
            final version = _versionOf(elk);
            expect(
              entries.single.paragraphs.elementAt(1).text,
              'Their source: the Eclipse Layout Kernel, '
              'https://github.com/eclipse-elk/elk, and its Dart port and '
              'generators, at the version held here, '
              'https://pub.dev/api/archives/elk-$version.tar.gz and '
              'https://github.com/orestesgaolin/mermaid/tree/elk-v$version.',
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

  group(
    'Given the grammars and the fonts the app holds, the packages its lock holds and the pins of Windows\' web view, Apple\'s packages and Android\'s libraries, ',
    () {
      late Set<String> grammars;
      late Set<String> fonts;
      late Map<String, String> locked;

      setUpAll(() async {
        fonts = {
          for (final font
              in (jsonDecode(await rootBundle.loadString('FontManifest.json'))
                      as List)
                  .cast<Map>())
            font['family'] as String,
        };
        grammars = {
          for (final grammar in grammarsHeld)
            // The app's own copy, whose notice is with Serverpod's mark.
            if (grammar.id != 'serverpod') '${grammar.id} grammar',
        };
        locked = {
          for (final package in tool.packagesOf('../ruddr_flutter'))
            package.name: package.version,
        };
      });

      group('when the app registers its licences on Linux, ', () {
        late List<_Entry> entries;
        late Set<(String, String)> flutters;

        setUpAll(() async {
          entries = await _registeredOn(TargetPlatform.linux);
          final packed = await rootBundle.load('NOTICES.Z');
          flutters = {
            for (final notice in tool.read(
              utf8.decode(gzip.decode(packed.buffer.asUint8List())),
            ))
              for (final name in notice.names) (name, _words(notice.text)),
          };
        });

        test(
          'then each grammar it holds has an entry, as the locked shiki_flutter has it, and no other does.',
          () {
            final from = 'in shiki_flutter ${locked['shiki_flutter']}';
            expect(
              {
                for (final (:names, :text) in entries)
                  for (final name in names)
                    if (text.contains('$name $from')) name,
              },
              grammars,
              reason:
                  'gather them again, from the repository\'s root: dart run '
                  'tool/gather_notices.dart shiki '
                  '${grammars.map((name) => name.split(' ').first).join(' ')}',
            );
          },
        );

        test('then Kotlin\'s names George Fraser and fwcd.', () {
          expect(
            _of(entries, 'kotlin grammar').single,
            allOf(contains('George Fraser'), contains('fwcd')),
          );
        });

        test(
          'then YAML\'s and TOML\'s quote the leave their READMEs give.',
          () {
            expect(
              [
                ..._of(entries, 'yaml grammar'),
                ..._of(entries, 'toml grammar'),
              ],
              [
                for (var i = 0; i < 2; i++)
                  contains(
                    'Permission to copy, use, modify, sell and distribute this',
                  ),
              ],
            );
          },
        );

        test(
          'then iroh\'s crates have theirs, Tokio\'s among them, as the locked iroh_quic builds them.',
          () {
            final built = 'in iroh_quic ${locked['iroh_quic']}';
            expect(
              _of(entries, 'tokio').single,
              allOf(contains(built), contains('Copyright (c) Tokio')),
            );
            expect(_of(entries, 'iroh').join('\n'), contains(built));
          },
        );

        test(
          'then what each of its packages carries from others has its entry.',
          () {
            final said = entries.map((entry) => entry.text).join('\n');
            expect({
              for (final package in tool.packagesOf('../ruddr_flutter'))
                if (!_apart.contains(package.name))
                  for (final (:name, :version, text: _) in package.carried)
                    if (!said.contains('$name $version')) '$name $version',
            }, isEmpty);
          },
        );

        test(
          'then each entry that says what carries it names a version its lock holds.',
          () {
            expect(_behind(entries, locked), isEmpty);
          },
        );

        test(
          'then dbus, under the MPL-2.0, says where the source of the version its lock holds is.',
          () {
            expect(
              _of(entries, 'dbus').single,
              contains(
                'https://pub.dev/api/archives/dbus-${locked['dbus']}.tar.gz',
              ),
            );
          },
        );

        test(
          'then the root certificates in Dart\'s runtime say where the source of its Flutter\'s are.',
          () {
            final flutter = _lockedPackage('flutter').parent.parent.path;
            final dart = File(
              '$flutter/bin/cache/dart-sdk/version',
            ).readAsStringSync().trim();

            expect(
              _of(entries, 'fallback_root_certificates').single,
              contains(
                'https://github.com/dart-lang/sdk/tree/$dart/'
                'third_party/fallback_root_certificates',
              ),
            );
          },
        );

        test(
          'then zlib.js, which the locked archive\'s inflate is from, has its copyright and its whole permission.',
          () {
            expect(
              _words(_of(entries, 'zlib.js').single),
              allOf(
                startsWith('Of zlib.js in archive ${locked['archive']}:'),
                contains('Copyright (c) 2012 imaya'),
                contains('Permission is hereby granted, free of charge'),
                contains('THE SOFTWARE IS PROVIDED "AS IS"'),
              ),
            );
          },
        );

        test(
          'then Simple Icons stands at each version a mark is drawn from, and at no other.',
          () {
            final drawn = tool.simpleIconsDrawn('..');

            expect(drawn, isNotEmpty);
            expect({
              for (final text in _of(entries, 'Simple Icons'))
                for (final named in RegExp(
                  r'Simple Icons ([\d.]+)[;:]',
                ).allMatches(text.split('\n').first))
                  named[1],
            }, drawn);
          },
        );

        test(
          'then Flutter\'s icons\' says that they are Google\'s, and where they are.',
          () {
            expect(
              _of(entries, _fontNames[_flutterIcons]!).single.split('\n').first,
              allOf(
                contains('by Google'),
                contains('https://github.com/google/material-design-icons'),
              ),
            );
          },
        );

        test(
          'then each of its fonts has its licence, those a package has it ship and Flutter\'s own among them.',
          () {
            expect(
              fonts,
              containsAll([
                'packages/mermaid_flutter/Recursive',
                _flutterIcons,
              ]),
            );
            final licensed = {
              for (final (:names, text: _) in entries) ...names,
            };
            expect([
              for (final font in fonts)
                if (!licensed.contains(
                  _fontNames[font] ?? font.split('/').last,
                ))
                  font,
            ], isEmpty);
          },
        );

        test(
          'then Flutter\'s icons\' is the one Flutter keeps beside them.',
          () {
            final flutter = _lockedPackage('flutter').parent.parent.path;
            final kept = File(
              '$flutter/bin/cache/artifacts/material_fonts/'
              'MaterialIcons_LICENSE.txt',
            ).readAsStringSync();

            expect(
              _unheaded(_of(entries, _fontNames[_flutterIcons]!).single),
              _words(kept),
            );
          },
        );

        test('then none stands twice, nor in Flutter\'s own NOTICES.', () {
          final listed = [
            for (final (:names, :text) in entries)
              for (final name in names) (name, _unheaded(text)),
          ];
          final seen = {...flutters};
          expect([
            for (final entry in listed)
              if (!seen.add(entry)) entry.$1,
          ], isEmpty);
        });

        test(
          'then the JSON library of its keyring plugin and of its web view stands, and no other platform\'s SDK.',
          () {
            expect(_sdks(entries), {'JSON for Modern C++'});
            expect(
              _of(entries, 'JSON for Modern C++').single,
              allOf(
                contains(
                  'in flutter_secure_storage_linux '
                  '${locked['flutter_secure_storage_linux']}',
                ),
                contains(
                  'in flutter_inappwebview_linux '
                  '${locked['flutter_inappwebview_linux']}',
                ),
              ),
            );
          },
        );
      });

      group('when the app registers its licences on Windows, ', () {
        late List<_Entry> entries;

        setUpAll(() async {
          entries = await _registeredOn(TargetPlatform.windows);
        });

        test(
          'then the web view\'s six stand, at the versions its fork pins.',
          () {
            const view = 'third_party/flutter_inappwebview_windows';
            final pins = File(
              '$view/windows/CMakeLists.txt',
            ).readAsStringSync();
            String pinned(String name) =>
                RegExp('set\\($name "(.+?)"\\)').firstMatch(pins)![1]!;
            final version = _versionOf(Directory(view));

            expect(
              {
                for (final (names: _, :text) in entries)
                  if (RegExp(
                        '^Of (.*?),? in flutter_inappwebview_windows '
                        '${RegExp.escape(version)}:',
                      ).firstMatch(text)
                      case final own?)
                    own[1],
              },
              containsAll([
                'Skia',
                'flutter-webview-windows',
                'cpuid',
                'Microsoft WebView2 SDK ${pinned('WEBVIEW_VERSION')}',
                'Windows Implementation Library ${pinned('WIL_VERSION')}',
                'JSON for Modern C++ ${pinned('NLOHMANN_JSON')}',
              ]),
            );
          },
        );

        test(
          'then Firebase\'s C++ SDK stands at the version its locked plugin pins, and no other platform\'s SDK does.',
          () {
            final plugin = _lockedPackage('firebase_core').path;
            final pinned = RegExp(r'FIREBASE_SDK_VERSION "(.+?)"').firstMatch(
              File('$plugin/windows/CMakeLists.txt').readAsStringSync(),
            )![1];

            expect(_sdks(entries), {
              'Skia',
              'flutter-webview-windows',
              'cpuid',
              'Microsoft WebView2 SDK',
              'Windows Implementation Library',
              'JSON for Modern C++',
              'Firebase C++ SDK',
            });
            expect(
              _of(entries, 'Firebase C++ SDK').single,
              contains('Firebase\'s C++ SDK $pinned'),
            );
          },
        );

        test(
          'then each entry that says what carries it names a version its lock holds.',
          () {
            expect(_behind(entries, locked), isEmpty);
          },
        );
      });

      group('when the app registers its licences on a Mac, ', () {
        late List<_Entry> entries;

        setUpAll(() async {
          entries = await _registeredOn(TargetPlatform.macOS);
        });

        test(
          'then each Swift package and pod its locks hold stands at its version.',
          () {
            expect(_missing(tool.applePins('macos'), entries), isEmpty);
          },
        );

        test(
          'then gRPC says where the source of its root certificates is, at the version its lock holds.',
          () {
            final grpc = tool
                .applePins('macos')
                .singleWhere((pin) => pin.name == 'grpc-binary');
            expect(
              _of(entries, 'grpc-binary').join('\n'),
              contains(
                'https://github.com/grpc/grpc/blob/v${grpc.version}/'
                'etc/roots.pem',
              ),
            );
          },
        );

        test('then no other platform\'s SDK stands.', () {
          expect(_sdks(entries), {'firebase-ios-sdk'});
        });
      });

      group('when the app registers its licences on an iPhone, ', () {
        late List<_Entry> entries;

        setUpAll(() async {
          entries = await _registeredOn(TargetPlatform.iOS);
        });

        test(
          'then each Swift package and pod its locks hold stands at its version.',
          () {
            expect(_missing(tool.applePins('ios'), entries), isEmpty);
          },
        );

        test(
          'then gRPC says where the source of its root certificates is, at the version its lock holds.',
          () {
            final grpc = tool
                .applePins('ios')
                .singleWhere((pin) => pin.name == 'grpc-binary');
            expect(
              _of(entries, 'grpc-binary').join('\n'),
              contains(
                'https://github.com/grpc/grpc/blob/v${grpc.version}/'
                'etc/roots.pem',
              ),
            );
          },
        );

        test('then no other platform\'s SDK stands.', () {
          expect(_sdks(entries), {'firebase-ios-sdk', 'swift-sodium'});
        });
      });

      group('when the app registers its licences on Android, ', () {
        late List<_Entry> entries;

        setUpAll(() async {
          entries = await _registeredOn(TargetPlatform.android);
        });

        test(
          'then each library its release was resolved to stands, at that version.',
          () {
            final said = entries.map((entry) => entry.text).join('\n');
            final (from: _, :libraries) = tool.androidRelease('.');

            expect(
              libraries,
              contains('com.google.firebase:firebase-messaging'),
            );
            expect({
              for (final MapEntry(key: name, value: version)
                  in libraries.entries)
                if (!said.contains(
                  RegExp('${RegExp.escape('$name $version')}[;:]'),
                ))
                  '$name $version',
            }, isEmpty);
          },
        );

        test(
          'then the files its web view takes from Flutter have the BSD licence each is headed with.',
          () {
            const view = 'third_party/${tool.androidsWebView}';
            final heads = {
              for (final path in tool.fluttersInAndroidsWebView(view))
                _words(
                  File(path)
                      .readAsLinesSync()
                      .takeWhile((line) => line.startsWith('//'))
                      .map((line) => line.replaceFirst(RegExp('^// ?'), ''))
                      .join('\n'),
                ),
            };

            final said = _of(entries, 'webview_flutter_android').single;

            expect(heads, isNotEmpty);
            expect(
              said,
              startsWith(
                'Of webview_flutter_android in ${tool.androidsWebView} '
                '${_versionOf(Directory(view))}:',
              ),
            );
            expect(
              [for (final head in heads) head.endsWith(_unheaded(said))],
              everyElement(isTrue),
              reason:
                  'gather them again, as tool/gather_notices.dart says under '
                  '`android`',
            );
          },
        );

        test(
          'then its release was resolved from the Flutter, the plugins and the Gradle files it has now.',
          () {
            expect(
              tool.androidRelease('.').from,
              tool.androidInputs('../ruddr_flutter'),
              reason:
                  'resolve it and gather its notices again, as '
                  'tool/gather_notices.dart says under `android`',
            );
          },
        );

        test('then no other platform\'s SDK stands.', () {
          expect(_sdks(entries), {'com.google.mlkit:barcode-scanning'});
        });
      });
    },
  );

  group(
    'Given an app that carries a server, whose NOTICES name serverpod, collection as the app\'s own do, and Wycheproof, with the licence the app lists it with, in a crypto of its own, ',
    () {
      late Directory app;
      late List<tool.Notice> notices;

      setUp(() async {
        app = await Directory.systemTemp.createTemp('carried-notices.');
        addTearDown(() => app.delete(recursive: true));
        notices = [
          tool.Notice(const ['serverpod'], 'The Server Side Public License.'),
          tool.Notice(
            const ['collection'],
            File(
              '${_lockedPackage('collection').path}/LICENSE',
            ).readAsStringSync(),
          ),
          tool.Notice.of(
            'wycheproof',
            'in crypto 0.0.1',
            tool
                .read(File('assets/licenses/packages.txt').readAsStringSync())
                .singleWhere((notice) => notice.names.contains('wycheproof'))
                .body,
          ),
        ];
      });

      test(
        'when it registers its licences on a Mac, '
        'then serverpod\'s stands, collection\'s only in the app\'s own, and Wycheproof\'s once.',
        () async {
          await _writes(
            '${app.path}/Ruddr.app/Contents/Resources/server/NOTICES',
            notices,
          );

          final entries = await _registeredOn(
            TargetPlatform.macOS,
            executable: '${app.path}/Ruddr.app/Contents/MacOS/Ruddr',
          );

          expect(
            [..._of(entries, 'serverpod'), ..._of(entries, 'collection')],
            ['The Server Side Public License.'],
          );
          expect(_of(entries, 'wycheproof'), hasLength(1));
        },
      );

      test(
        'when it registers its licences on Windows, '
        'then serverpod\'s stands, collection\'s only in the app\'s own, and Wycheproof\'s once.',
        () async {
          await _writes('${app.path}/server/NOTICES', notices);

          final entries = await _registeredOn(
            TargetPlatform.windows,
            executable: '${app.path}/ruddr.exe',
          );

          expect(
            [..._of(entries, 'serverpod'), ..._of(entries, 'collection')],
            ['The Server Side Public License.'],
          );
          expect(_of(entries, 'wycheproof'), hasLength(1));
        },
      );

      test(
        'when it registers its licences on Linux, '
        'then serverpod\'s stands, collection\'s only in the app\'s own, and Wycheproof\'s once.',
        () async {
          await _writes('${app.path}/server/NOTICES', notices);

          final entries = await _registeredOn(
            TargetPlatform.linux,
            executable: '${app.path}/ruddr',
          );

          expect(
            [..._of(entries, 'serverpod'), ..._of(entries, 'collection')],
            ['The Server Side Public License.'],
          );
          expect(_of(entries, 'wycheproof'), hasLength(1));
        },
      );
    },
  );

  test('Given an app on Linux that carries a WebKit, '
      'when it registers its licences, '
      "then its WebKit's and its libraries' stand.", () async {
    final app = await Directory.systemTemp.createTemp('carried-webkit.');
    addTearDown(() => app.delete(recursive: true));
    await _writes('${app.path}/webkit-1/NOTICES', [
      tool.Notice(const ['WebKit'], 'Its BSD licence.'),
      tool.Notice(const ['libsoup'], 'The Lesser General Public License.'),
    ]);
    await Link('${app.path}/webkit').create('webkit-1');

    final entries = await _registeredOn(
      TargetPlatform.linux,
      executable: '${app.path}/ruddr',
    );

    expect(
      [..._of(entries, 'WebKit'), ..._of(entries, 'libsoup')],
      ['Its BSD licence.', 'The Lesser General Public License.'],
    );
  });

  group('Given an app that carries no server, ', () {
    late Directory app;

    setUp(() async {
      app = await Directory.systemTemp.createTemp('no-notices.');
      addTearDown(() => app.delete(recursive: true));
    });

    test('when it registers its licences on Linux, '
        'then serverpod\'s doesn\'t stand.', () async {
      final entries = await _registeredOn(
        TargetPlatform.linux,
        executable: '${app.path}/ruddr',
      );

      expect(_of(entries, 'serverpod'), isEmpty);
    });
  });
}

/// An entry of the registry: the names it's under, and its words.
typedef _Entry = ({List<String> names, String text});

/// What the registry holds, elk's aside, once the app run as [executable]
/// has registered its licences on [platform].
Future<List<_Entry>> _registeredOn(
  TargetPlatform platform, {
  String executable = 'none/ruddr',
}) async {
  LicenseRegistry.reset();
  debugDefaultTargetPlatformOverride = platform;
  try {
    registerLicences(executable: executable);
    final entries = await LicenseRegistry.licenses.toList().timeout(
      const Duration(seconds: 30),
    );
    return [
      for (final entry in entries)
        if (entry.packages.toList() case final names
            when !names.contains('elk'))
          (
            names: names,
            text: entry.paragraphs.map((p) => p.text).join('\n\n'),
          ),
    ];
  } finally {
    debugDefaultTargetPlatformOverride = null;
    LicenseRegistry.reset();
  }
}

/// Writes [notices] to [path], as a server's build does.
Future<void> _writes(String path, List<tool.Notice> notices) async {
  final file = await File(path).create(recursive: true);
  await file.writeAsString(tool.written(notices));
}

/// The words of each of [entries] under [name].
List<String> _of(List<_Entry> entries, String name) => [
  for (final (:names, :text) in entries)
    if (names.contains(name)) text,
];

/// The app itself, and the packages whose own notices are gathered in a file
/// of theirs.
const _apart = {
  'ruddr_flutter',
  'shiki_flutter',
  'flutter_inappwebview_windows',
};

/// The family of the icons Flutter puts in an app, by its FontManifest.
const _flutterIcons = 'MaterialIcons';

/// The name each font's licence stands under, where it isn't its family's.
const _fontNames = {
  _flutterIcons: 'Material Icons',
  'Seti': 'Seti UI',
  // Cut from JuliaMono (tool/signs.dart), whose license reserves its name.
  'Ruddr Signs': 'JuliaMono',
};

/// What one platform or another alone holds, that [entries] name: all the
/// Windows web view has of others by name, and one or more of each other
/// platform's SDKs.
Set<String> _sdks(List<_Entry> entries) =>
    {for (final (:names, text: _) in entries) ...names}.intersection(const {
      'Skia',
      'flutter-webview-windows',
      'cpuid',
      'Microsoft WebView2 SDK',
      'Windows Implementation Library',
      'JSON for Modern C++',
      'Firebase C++ SDK',
      'com.google.mlkit:barcode-scanning',
      'firebase-ios-sdk',
      'swift-sodium',
    });

/// Those of [pins] that none of [entries] is of, at its version.
Set<String> _missing(List<tool.ApplePin> pins, List<_Entry> entries) {
  final said = entries.map((entry) => entry.text).join('\n');
  return {
    for (final pin in pins)
      if (!said.contains('${pin.name} ${pin.version}'))
        '${pin.name} ${pin.version}',
  };
}

/// What [entries] say is carried by a package of [locked], at another
/// version than it holds.
Set<String> _behind(List<_Entry> entries, Map<String, String> locked) => {
  for (final (names: _, :text) in entries)
    if (text.startsWith('Of '))
      for (final carried in RegExp(
        r' in ([a-z_0-9]+) ([^;:\s]+)[;:]',
      ).allMatches(text.split('\n').first))
        if (locked[carried[1]] case final version? when version != carried[2])
          '${carried[0]}, locked at $version',
};

/// [text]'s words, however its lines break.
String _words(String text) => text.split(RegExp(r'\s+')).join(' ').trim();

/// The words of an entry's [text], without the line that says what it's of.
String _unheaded(String text) =>
    _words(text.replaceFirst(RegExp('^Of .*:\n+'), ''));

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
