import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/option_picture.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import 'app.dart';
import 'decision_fixtures.dart';
import 'decision_panel.dart' show inPanel;
import 'fixtures.dart';
import 'motion.dart';
import 'page_fixtures.dart';
import 'phone.dart' show setWindowSize;
import 'pngs.dart';

// A decision whose options have pictures of the shapes agents make, as its
// tests open it and find how each stands (decisions.md, *You see an option's
// picture whole*).

/// The shapes, in pixels.
const square = Size(1080, 1080);
const wide = Size(1080, 490);
const strip = Size(1600, 300);
const phoneScreen = Size(390, 988);
const small = Size(320, 200);

/// Words of an option, some lines long at any width.
const optionWords =
    'What Ruddr costs comes first, then what you can add to it. The month '
    "stands beside the year, so it's the smaller price in view, and the switch "
    'between them goes.\n\n'
    'Someone who opens the page reads the title, looks at the picture, and '
    'finds the price under both.';

/// An option of [pictured]: its title, its words, and its picture's shape,
/// null for one its agent didn't make.
typedef PicturedOption = ({String title, String words, Size? picture});

PicturedOption optionWith(
  Size? picture, {
  required String title,
  String words = optionWords,
}) => (title: title, words: words, picture: picture);

/// The decision, waiting on you, of [kind].
Decision pictured({DecisionKind kind = DecisionKind.one}) => Decision(
  id: const DecisionId(301),
  project: Projects.kestrel.id,
  topic: 'pricing',
  code: 'p4',
  chat: DecisionsPage.designPages.id,
  state: DecisionState.waiting,
  kind: kind,
  latestVersion: 1,
  question: picturedQuestion,
  openedAt: DateTime(2026, 11, 6, 14, 30),
);

const picturedQuestion = 'Which picture stands at the head of Pricing?';

/// Its view at [version], with [options], A onwards, or 1 onwards where any
/// of them can be chosen, each picture's size told with it, or by a server
/// that doesn't, not [sized].
DecisionView picturedView(
  List<PicturedOption> options, {
  bool numbered = false,
  int version = 1,
  bool sized = true,
}) => DecisionView(
  version: version,
  blocks: [
    const DecisionBlock(id: 'q', text: picturedQuestion),
    for (final (at, option) in options.indexed)
      DecisionBlock(
        id: _idOf(at, numbered: numbered),
        title: option.title,
        text: option.words,
      ),
  ],
  captures: [
    for (final (at, option) in options.indexed)
      if (option.picture != null) _nameOf(_idOf(at, numbered: numbered)),
  ],
  captureSizes: {
    if (sized)
      for (final (at, option) in options.indexed)
        _nameOf(_idOf(at, numbered: numbered)): ?option.picture,
  },
);

String _idOf(int at, {required bool numbered}) =>
    numbered ? '${at + 1}' : String.fromCharCode(0x41 + at);

String _nameOf(String option) =>
    '${option.toLowerCase()}.pricing.1080.light.png';

/// The pictures of [options], by their names.
Map<(DecisionId, String), Uint8List> picturesOf(
  List<PicturedOption> options, {
  bool numbered = false,
}) => {
  for (final (at, option) in options.indexed)
    if (option.picture case final size?)
      (pictured().id, _nameOf(_idOf(at, numbered: numbered))): pictureOf(size),
};

/// A picture [size] large, a page's sketch: its ground, its title and its
/// lines, painted once in the test file.
Uint8List pictureOf(Size size) => paintedOnce(('pictureOf', size), () {
  final Size(:width, :height) = size;
  final pixels = Pixels(width.toInt(), height.toInt())
    ..fill(Offset.zero & size, const Color(0xFFF1F1F4))
    ..fill(
      Rect.fromLTWH(width * .08, height * .1, width * .5, height * .08),
      const Color(0xFF191A1E),
    );
  for (var line = 0; line < 4; line++) {
    pixels.fill(
      Rect.fromLTWH(
        width * .08,
        height * (.3 + line * .14),
        width * (line.isEven ? .84 : .6),
        height * .05,
      ),
      const Color(0xFFC3C5CD),
    );
  }
  return pixels.png;
});

/// A backend that has the decision, of [options], as [picturedView] has it.
FakeBackend picturedBackend(
  List<PicturedOption> options, {
  DecisionKind kind = DecisionKind.one,
  bool sized = true,
}) {
  final numbered = kind == DecisionKind.several;
  final decision = pictured(kind: kind);
  return FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    decisions: [...DecisionsPage.decisions, decision],
    decisionViews: {
      ...DecisionsPage.views,
      decision.id: picturedView(options, numbered: numbered, sized: sized),
    },
    captures: picturesOf(options, numbered: numbered),
  );
}

/// The page's P9 with [options], and what its margin shows it from.
FakeBackend picturedOnPage(List<PicturedOption> options) => FakeBackend(
  chats: DecisionsPage.chats,
  projects: Projects.all,
  threads: {
    PagesPage.chat.id: [PagesPage.card],
  },
  decisions: [...DecisionsPage.decisions, PagesPage.p9],
  decisionViews: {
    ...DecisionsPage.views,
    PagesPage.p9.id: picturedView(options),
  },
  pages: [PagesPage.page],
  pageViews: {PagesPage.id: PagesPage.v1Bare},
  pageFiles: PagesPage.files,
  captures: {
    for (final MapEntry(key: (_, name), :value) in picturesOf(options).entries)
      (PagesPage.p9.id, name): value,
  },
);

/// Opens the decision on [backend] in a window [size] large, in a panel
/// [panel] wide, else in one too wide to stand beside the chat, which so
/// takes the chat's place, or given the whole window when [expanded].
Future<void> showPictured(
  WidgetTester tester,
  FakeBackend backend, {
  required Size size,
  double? panel,
  bool expanded = false,
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(sideWidths: SideWidths(panel: panel ?? size.width)),
  );
  await readDecisions(tester);
  openDecision(tester, pictured().id, expanded: expanded);
  await tester.pump();
  await settle(tester);
}

/// How the option at [at] stands, from the first, 0: its words, its picture
/// or its picture's well, and the room both share; and the decision you see.
({Rect words, Rect picture, Rect room, Rect seen}) standOf(
  WidgetTester tester,
  int at,
) {
  final option = find.byType(WordsAndPicture).at(at);
  Rect rectOf(Type type) =>
      tester.getRect(find.descendant(of: option, matching: find.byType(type)));
  return (
    words: rectOf(DecisionText),
    picture: rectOf(CaptureWell),
    room: tester.getRect(option),
    seen: tester.getRect(find.byType(DecisionSight)),
  );
}

/// The picture's well of the option [id], wherever its decision shows.
Finder captureOf(String id) => find.byWidgetPredicate(
  (widget) => widget is CaptureWell && widget.label.startsWith('$id, '),
);

/// The picture's well of the option [id] in the side panel.
Finder wellOf(String id) => inPanel(captureOf(id));

/// The picture opened over the window, as it's drawn.
final openedPicture = find.descendant(
  of: find.byType(WholeImage),
  matching: find.byType(Image),
);

/// The names over it: one, or two while one gives way to the next.
Finder openedAs(String name) =>
    find.descendant(of: find.byType(WholeImage), matching: find.text(name));
