import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';

import 'fixtures.dart';

// Releases, which people outside get (changelog.md, *Releases*; design page
// 107): what a release's build carries, as `tool/changelog.dart bake
// --release` writes it, and what a device that ran others before it knows
// as it starts.

/// One entry of a bake: a release's line, or a change of its rest.
typedef Baked = Map<String, Object?>;

/// An entry of a release's bake that says [text], of the changelog's
/// [type]: a line that [shows] on the desktop alone or everywhere, or a
/// change that ships on one system [only] or on all, which [landed] before
/// its release went out, when given.
Baked entry(
  String type,
  String text, {
  String? shows,
  String? only,
  DateTime? landed,
}) => {
  'type': type,
  'text': text,
  'shows': shows,
  'only': only,
  'at': landed?.toIso8601String(),
};

/// The release [version] as a release's build carries it: out [on] a day,
/// with its own [lines], which its version alone names, and the [rest]
/// folded under them, each by its own file, in that order.
List<Baked> release(
  String version, {
  required DateTime on,
  required List<Baked> lines,
  List<Baked> rest = const [],
}) => [
  for (final line in lines)
    {
      ...line,
      'file': version,
      'version': version,
      'at': on.toIso8601String(),
      'release': 'line',
    },
  for (final (index, change) in rest.indexed)
    {
      ...change,
      'file': '$version-rest-$index.md',
      'version': version,
      'at': change['at'] ?? on.toIso8601String(),
      'release': 'rest',
    },
];

/// What the app knows as it starts as [build], whose asset carries
/// [carries], on [platform], where it started as each of [ran] before, in
/// that order, each a build by its name with what its asset carried, and
/// where the last of those [heard] its server say what it runs, when given.
///
/// It reads and keeps the device's memory as the app does, so it runs
/// before a widget test, in its group's `setUp`.
Future<KnownChanges> startedAs(
  String build, {
  required List<Baked> carries,
  required Map<String, List<Baked>> ran,
  ServerChanges? heard,
  required TargetPlatform platform,
}) async {
  final folder = await Directory.systemTemp.createTemp('ruddr-releases');
  addTearDown(() => folder.delete(recursive: true));
  final kept = BuildsFile(File('${folder.path}/builds.json'));
  Future<KnownChanges> start(String build, List<Baked> carries) =>
      KnownChanges.load(
        build: build,
        asset: () async => jsonEncode(carries),
        kept: kept,
        now: DateTime(2026, 11, 6, 14),
        platform: platform,
      );
  KnownChanges? last;
  for (final MapEntry(key: build, value: carried) in ran.entries) {
    last = await start(build, carried);
  }
  if (heard != null) await last?.heard(heard).keepIn(kept);
  return start(build, carries);
}

/// A server at rest that runs [version], whose own list names [change].
FakeBackend serverOn(String version, {required String change}) => FakeBackend(
  chats: ChatState.atRest,
  serverRuns: ServerChanges(
    build: 'b${version.replaceAll('.', '')}',
    version: version,
    changes: [
      Change(
        file: '$version-server.md',
        kind: ChangeKind.fixed,
        text: change,
        server: true,
        version: version,
      ),
    ],
  ),
);

/// The releases design page 107 draws, each with its own lines and rest.
abstract final class PageReleases {
  static const tests =
      'A review shows its tests as the sentences they check, the code of '
      'each in place.';
  static const goal =
      'Give an agent a goal or a loop from its box, and follow each step in '
      'its thread.';
  static const answer =
      'Answer a decision on your phone on the option itself, with no sheet '
      'to open.';
  static const keys =
      'Ctrl+Tab goes back through the chats you had open, and Ctrl+Shift+L '
      'turns the theme.';
  static const back = 'Your chats are back within seconds of an update.';

  /// The first of 1.1.0's rest, which are new.
  static const reopens =
      'Keeps a closed decision\'s message box, and reopens the decision for '
      'its agent when you send a note there, its answer and linked commits '
      'kept.';
  static const _new = [
    reopens,
    'Runs Ruddr on iPhone as on Android: it pairs with your PC by its code, '
        'shows your chats and agents\' pages, and sends your messages.',
    'Lets a part of `team.yaml` name its own `guard:`, which its check and '
        'tests run under in place of its project\'s, so only that part takes '
        'a larger cap.',
    'Stops asking an agent back from a restart to set its wakes again, since '
        'Ruddr now sets its loop again itself.',
    'Marks a folder or a file reviewed from the review\'s tree, and a green '
        'check takes the marks back.',
    'Shows each fold in a review\'s code as the line that opens the scope it '
        'hides, its chevron opening it whole.',
    'Underlines the name under the pointer at once in a review\'s code and '
        'in Files, in its own colour on a faint ground.',
    'Lets a coordinator rename a member of its team with `ruddr chat '
        'rename`, its units not yet landed following the new name.',
    'Draws a review\'s note card as the app\'s thread card in its kind\'s '
        'colour, a note pink and a GitHub comment blue.',
    'Gives a review\'s note card Preview and Note and Comment on its head.',
  ];

  static final v110 = release(
    '1.1.0',
    on: DateTime(2026, 11, 3, 9),
    lines: [
      entry('feat', tests),
      entry('feat', goal),
      entry('feat', answer),
      entry('feat', keys, shows: 'desktop'),
      entry('perf', back),
    ],
    rest: [
      for (var n = 0; n < 40; n++) entry('fix', 'Fixes small thing $n.'),
      for (final text in _new) entry('feat', text),
      for (var n = 0; n < 15; n++) entry('feat', 'Adds small thing $n.'),
      for (var n = 0; n < 9; n++) entry('perf', 'Speeds up small thing $n.'),
    ],
  );

  static const place =
      'Keeps a chat\'s place when a long table comes in above '
      'it.';
  static const sharp = 'Draws a page beside its threads sharp.';
  static const avatars = 'Keeps the avatars moving when a page takes a click.';

  static final v101 = release(
    '1.0.1',
    on: DateTime(2026, 10, 20, 9),
    lines: [entry('fix', place)],
    rest: [entry('fix', sharp), entry('fix', avatars)],
  );

  static const first = 'Your agents\' chats, decisions and pages in one app.';

  static final v100 = release(
    '1.0.0',
    on: DateTime(2026, 10, 1, 9),
    lines: [entry('feat', first)],
  );
}

/// Finds What's new's or Changes' sheet.
final releaseSheet = find.byType(WhatsNewSheet);

/// Finds [words] in the sheet.
Finder inSheet(String words) =>
    find.descendant(of: releaseSheet, matching: find.text(words));

/// The sentences of the lines the sheet builds, in view or not, in order.
List<String> linesIn(WidgetTester tester) => [
  for (final line in tester.widgetList<ChangeLine>(
    find.descendant(
      of: releaseSheet,
      matching: find.byType(ChangeLine),
      skipOffstage: false,
    ),
  ))
    line.change.text,
];
