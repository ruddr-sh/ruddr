import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/cut_off.dart' hide closeWindow;
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart' show settle;
import 'composer_test.dart' show notSentUnderBox;
import 'notes_test.dart' show reportedWhile;
import 'staged_test.dart' show codex, openSearch, pressCtrlS, tab;

// A message you stage goes with every picture its box held: one that isn't up
// yet is waited for, and one that can't get there keeps the words with it in
// the box (A589; chat.md, *Stage a message, send another, bring it back*).

final _search = ChatState.search.id;

YourImage _picture(String name) => YourImage(name: name, bytes: searchScreen());

/// Search's staged messages on the server, the newest first, each its words
/// and its pictures' names.
List<String> _stagedOn(FakeBackend backend) => [
  for (final staged in backend.draftOf(_search)?.staged ?? const [])
    [
      staged.text.trim(),
      for (final image in staged.images) image.name,
    ].join(' + '),
];

/// What the box holds: its words and its pictures' places, as it draws them.
String _box(WidgetTester tester) => drawnInComposer(tester).trim();

/// Search with its connection to come and go, [staged] on its staged list.
CutOffBoxes _searchWith([List<String> staged = const []]) {
  final backend = CutOffBoxes(
    chats: ChatState.atRest,
    threads: {_search: ChatState.searchThread},
    clock: drawingClock(),
  );
  for (final words in staged.reversed) {
    backend.stageElsewhere(_search, words);
  }
  return backend;
}

Future<void> _open(WidgetTester tester, CutOff backend) => openSearch(
  tester,
  backend,
  overrides: cutOffStart(backend, sends: SendsOnDevice()),
);

/// Writes [words] in the box, [pictures] after them, and lets the server take
/// what it can of them.
Future<void> _hold(
  WidgetTester tester,
  String words,
  List<YourImage> pictures,
) async {
  await type(tester, composerField, words);
  for (final picture in pictures) {
    waitInComposer(tester, _search, picture);
  }
  await tester.pump(draftPause);
  await deliver(tester);
}

/// Lets what waited for the server go, and what comes of it be drawn.
Future<void> _allGoes(WidgetTester tester) async {
  await tester.pump(draftPause);
  await deliver(tester);
  await settle(tester);
}

void main() {
  testWidgets(
    'Given "Look at the footer." and gauge.png put in Search\'s box with the connection gone, '
    'when you stage them and the connection is back, '
    'then the server stages the words with the picture.',
    (tester) async {
      final backend = _searchWith();
      await _open(tester, backend);
      backend.goAway();
      await deliver(tester);
      await _hold(tester, 'Look at the footer. ', [_picture('gauge.png')]);

      await pressCtrlS(tester);
      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(_stagedOn(backend), ['Look at the footer. + gauge.png']);
    },
  );

  testWidgets(
    'Given "Look at both. ", gauge.png and belt.png put in Search\'s box with the connection gone, on a server that takes no belt.png, '
    'when you stage them and the connection is back, '
    'then the server stages nothing, and the words are in the box with both pictures, saying why.',
    (tester) async {
      final backend = _searchWith();
      backend.boxDrafts.putUpsRefused['belt.png'] = 'belt.png is over 20 MB';
      await _open(tester, backend);
      backend.goAway();
      await deliver(tester);
      await _hold(tester, 'Look at both. ', [
        _picture('gauge.png'),
        _picture('belt.png'),
      ]);

      await reportedWhile(() async {
        await pressCtrlS(tester);
        await comeBack(tester, backend);
        await _allGoes(tester);
      });

      expect(
        (
          server: _stagedOn(backend).length,
          box: _box(tester),
          why: notSentUnderBox('belt.png is over 20 MB').evaluate().length,
        ),
        (server: 0, box: 'Look at both. <1> <2>', why: 1),
      );
    },
  );

  testWidgets(
    "Given Check that a Codex chat's card shows terra's efforts. staged in Search, and \"Look at the footer. \" and gauge.png in its box, the picture lost on its way, "
    'when you bring the staged one back, '
    'then the server stages the words that were in the box with the picture.',
    (tester) async {
      final backend = _searchWith([codex]);
      backend.boxDrafts.putUpsLost.add('gauge.png');
      await _open(tester, backend);
      await reportedWhile(
        () => _hold(tester, 'Look at the footer. ', [_picture('gauge.png')]),
      );

      await tester.tap(tab);
      await _allGoes(tester);

      expect(_stagedOn(backend), ['Look at the footer. + gauge.png']);
    },
  );

  testWidgets(
    "Given Check that a Codex chat's card shows terra's efforts. staged in Search, and \"Look at the footer. \" and belt.png in its box, on a server that takes no belt.png, "
    'when you bring the staged one back, '
    'then it stays staged, and the box keeps the words with the picture, saying why.',
    (tester) async {
      final backend = _searchWith([codex]);
      backend.boxDrafts.putUpsRefused['belt.png'] = 'belt.png is over 20 MB';
      await _open(tester, backend);

      final reported = await reportedWhile(() async {
        await _hold(tester, 'Look at the footer. ', [_picture('belt.png')]);
        await tester.tap(tab);
        await _allGoes(tester);
      });

      expect(
        (
          refused: reported.whereType<Refused>().isNotEmpty,
          server: _stagedOn(backend).join(' / '),
          box: _box(tester),
          why: notSentUnderBox('belt.png is over 20 MB').evaluate().length,
        ),
        (refused: true, server: codex, box: 'Look at the footer. <1>', why: 1),
      );
    },
  );
}
