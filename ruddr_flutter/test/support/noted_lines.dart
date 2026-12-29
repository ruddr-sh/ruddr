import 'dart:async' show Completer;
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;

import 'code_read.dart';
import 'fixtures.dart' show Projects;
import 'files_fixtures.dart';
import 'pages.dart' show FakePageWeb;

// A note on a file's lines as its agent writes the file meanwhile (A617): the
// moorings in kestrel ([mooringsOnDisk]), and what the note is on.

/// What an agent writes in the place of mooring 100.
const mooring100Since = '  mooring(100, free: true);';

/// What the server waits for before it tells of a write ([FakeBackend.filesToldAfter]),
/// for one the app isn't told of while the test lasts.
Future<void> get notToldYet => Completer<void>().future;

/// Has an agent write mooring 100 anew on disk.
void mooring100Rewritten(FakeBackend backend) {
  final file = mooringsFile();
  backend.tellFile(
    CodeFiles.dart(
      mooringsPath,
      file.text!.replaceFirst(mooring(100), mooring100Since),
    ),
  );
}

/// The line your one note on a file [saying] so went on, as the server took
/// it, by its number, and what the file on the server reads there.
Future<({int line, String reads})> notedOn(
  FakeBackend backend, {
  required String saying,
}) async {
  final note = backend.filesNotes.singleWhere((note) => note.text == saying);
  final file = await backend.filesFile(
    Projects.kestrel.id,
    note.worktree,
    note.path,
  );
  return (line: note.first, reads: file.lines[note.first - 1]);
}

/// What the cards that stand within [place] say they're on, in their order.
List<String> onIn(WidgetTester tester, Finder place) => [
  for (final on in tester.widgetList<CardOn>(
    find.descendant(of: place, matching: find.byType(CardOn)),
  ))
    on.element,
];

/// How far under the line reading [text], in the code [code] finds, the top
/// of [card] stands.
double underLine(WidgetTester tester, Finder card, {required Finder line}) =>
    tester.getTopLeft(card).dy - topOf(tester, line);

/// Where the blocks on lines 3 and 5 of a short draft's page stand in its
/// window, its First and Second paragraphs.
const firstBlock = Rect.fromLTWH(28, 96, 704, 23);
const secondBlock = Rect.fromLTWH(28, 420, 704, 23);

/// The pages of Files' Markdown files, each with those two blocks.
FakePageWeb draftPages() => FakePageWeb()
  ..linePlaces[(first: 3, last: 3)] = firstBlock
  ..linePlaces[(first: 5, last: 5)] = secondBlock;
