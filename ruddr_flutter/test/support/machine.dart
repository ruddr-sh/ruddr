import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show TextField;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/bar_panel.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart' show MachineTile;
import 'package:ruddr_flutter/src/shell/providers_panel.dart';
import 'package:ruddr_flutter/src/shell/stacked_bar.dart' show DriveBar;
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show ControlDecoration;
import 'package:ruddr_flutter/src/widgets/chips.dart'
    show HeaderChip, TabMark, Tabs;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/hold_button.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;
import 'package:ruddr_flutter/src/widgets/share_bar.dart';
import 'package:ruddr_flutter/src/widgets/view_swap.dart';

import 'app.dart';
import 'captures.dart';
import 'decision_panel.dart' show wordsIn;
import 'descendant.dart';
import 'machine_fixtures.dart';
import 'motion.dart';
import 'phone.dart';
import 'templates.dart' show iconButtonSaying;
import 'threads.dart' show restOn;

// The status bar, its Providers and Machine panels and the phone's foot, as
// their tests open them and read them.

/// Starts the app on [backend] in a desktop window the size of the shell
/// page's, or [window], at the time its figures were read, its frame
/// [frame] when given, with any other [overrides], and lets the machine's
/// first reading reach the status bar.
Future<void> showDesktop(
  WidgetTester tester,
  FakeBackend backend, {
  Size? window,
  FakeFrame? frame,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  if (window != null) tester.view.physicalSize = window;
  await pumpApp(
    tester,
    backend: backend,
    frame: frame ?? FakeFrame(),
    clock: drawingClock(MachinePage.readAt),
    overrides: overrides,
  );
  await deliver(tester);
}

/// Starts the app on [backend] at the phone drawing's size, at the time
/// the shell page's figures were read, with any other [overrides], and lets
/// the machine's first reading reach Home's foot.
Future<void> showPhone(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(MachinePage.readAt),
    overrides: overrides,
  );
  await deliver(tester);
}

/// Tells [backend]'s watches of the machine its new reading [machine], as
/// the server does at each change, and lets it reach the window.
Future<void> tellMachine(
  WidgetTester tester,
  FakeBackend backend,
  Machine machine,
) async {
  backend.machine = machine;
  await deliver(tester);
}

/// Claude's, Codex's and Antigravity's marks, as the fake's registry
/// describes them ([FakeAgents]): what the status bar, Providers and Home's
/// foot draw of each.
final claudeMark = agentMarkOf(FakeAgents.claude);
final codexMark = agentMarkOf(FakeAgents.codex);
final antigravityMark = agentMarkOf(FakeAgents.antigravity);

/// The status bar at the window's foot.
final statusBar = find.byType(StatusBar);

/// What [finder] finds in the status bar, or in the Machine panel over it.
Finder onBar(Finder finder) => find.descendant(of: statusBar, matching: finder);

/// The Machine panel, over the status bar or in the phone's sheet.
final machinePanel = find.byType(MachinePanel);

/// What [finder] finds in the Machine panel.
Finder inMachinePanel(Finder finder) =>
    descendant(of: machinePanel, matching: finder);

/// The Providers panel, over the status bar or in the phone's sheet.
final providersPanel = find.byType(ProvidersPanel);

/// What [finder] finds in the Providers panel.
Finder inProvidersPanel(Finder finder) =>
    descendant(of: providersPanel, matching: finder);

/// The words the Providers panel reads, in reading order, from its head.
List<String> providersWords(WidgetTester tester) =>
    wordsIn(tester, providersPanel);

/// The bar in the Providers panel nearest [label]'s line, as a window's
/// figure.
Finder barBeside(WidgetTester tester, String label) =>
    barOn(tester, inProvidersPanel(find.text(label)));

/// The words [text] in Providers on the line of the row whose name [name]
/// finds ([windowName]), as its reset where another row says the same.
Finder textOnRow(WidgetTester tester, Finder name, String text) {
  final line = tester.getRect(name);
  final on = [
    for (final element in inProvidersPanel(find.text(text)).evaluate())
      if (tester
              .getCenter(find.byElementPredicate((each) => each == element))
              .dy
          case final y when y >= line.top && y <= line.bottom)
        element,
  ];
  return find.byElementPredicate(on.contains);
}

/// The bar in the Providers panel nearest the line of what [name] finds,
/// as a window's name or its figure.
Finder barOn(WidgetTester tester, Finder name) {
  final line = tester.getRect(name).center.dy;
  double away(Element bar) =>
      (tester
                  .getRect(find.byElementPredicate((each) => each == bar))
                  .center
                  .dy -
              line)
          .abs();
  final nearest = inProvidersPanel(
    find.byType(MachineBar),
  ).evaluate().reduce((a, b) => away(a) <= away(b) ? a : b);
  return find.byElementPredicate((each) => each == nearest);
}

/// The words Providers reads of [vendor], Claude or Codex: from its name
/// to Codex's, where Providers shows Codex after it, or to the panel's end.
List<String> wordsOfVendor(WidgetTester tester, String vendor) {
  final words = providersWords(tester);
  final codex = words.indexOf('Codex');
  return vendor == 'Codex' || codex < 0
      ? words.sublist(words.indexOf(vendor))
      : words.sublist(words.indexOf(vendor), codex);
}

/// The icon button in Providers whose tip, and label, says [label], as
/// Claude's + (Add a subscription) or a model's eye.
Finder iconInProviders(String label) =>
    inProvidersPanel(iconButtonSaying(label));

/// The grounds drawn in Providers whose colour is the raised hover's, in
/// full, each where it's drawn.
List<Rect> raisedGrounds(WidgetTester tester) {
  final raised = Palette.of(tester.element(providersPanel)).hoverRaised;
  return [
    for (final element in inProvidersPanel(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is ControlDecoration &&
            (widget.decoration as ControlDecoration).color == raised,
      ),
    ).evaluate())
      tester.getRect(find.byElementPredicate((each) => each == element)),
  ];
}

/// The ground lit in Providers, or in [panel], under what [words] finds, as
/// a row's or a subscription's under the pointer: the one drawn in the
/// raised hover's colour, in any share of it but none, that holds it.
Finder groundUnder(WidgetTester tester, Finder words, {Finder? panel}) {
  final within = panel ?? providersPanel;
  final raised = Palette.of(tester.element(within)).hoverRaised;
  final at = tester.getRect(words);
  return descendant(
    of: within,
    matching: find.byElementPredicate((element) {
      if (element.widget
          case DecoratedBox(decoration: BoxDecoration(:final color?))
          when color.a > 0 &&
              (color.r, color.g, color.b) == (raised.r, raised.g, raised.b)) {
        final ground = tester.getRect(
          find.byElementPredicate((each) => each == element),
        );
        return ground.left <= at.left &&
            ground.top <= at.top &&
            ground.right >= at.right &&
            ground.bottom >= at.bottom;
      }
      return false;
    }),
  );
}

/// What [painted] shows of [ground], a row's in Providers, within the view
/// its row stands in: over [words], midway up from their top to its own.
Color groundOver(PaintedWindow painted, Rect ground, {required Rect words}) =>
    painted.at(Offset(words.center.dx, (ground.top + words.top) / 2));

/// The view Providers shows: its rows, or Add a subscription in their
/// place.
final providersView = inProvidersPanel(find.byType(ViewSwap));

/// A window's name in Providers, [name], as `Fable · week`; the first of
/// two windows of the same name, as Claude's `5 h` before Codex's, with
/// [first], and the last with [last].
Finder windowName(String name, {bool first = false, bool last = false}) {
  final named = inProvidersPanel(find.text(name));
  return first
      ? named.first
      : last
      ? named.last
      : named;
}

/// The eye in Providers on the row whose name [name] finds ([windowName]):
/// the icon button on its line, whether it shows or waits for the pointer
/// to rest on the row.
Finder eyeOn(WidgetTester tester, Finder name) => _onLine(
  tester.getRect(name),
  inProvidersPanel(
    find.byWidgetPredicate((widget) => widget is IconButtonGhost),
  ),
);

/// Rests the pointer on the row whose name [name] finds in Providers
/// ([windowName]), so that its eye shows, and clicks the eye, letting what
/// it moves end. Returns the pointer, still resting there.
Future<TestGesture> clickEye(WidgetTester tester, Finder name) async {
  final mouse = await restOn(tester, name);
  await tapInProviders(tester, eyeOn(tester, name));
  return mouse;
}

/// The + in Providers' heads, Add a subscription: Claude's where it alone
/// shows one.
final addSubscriptionButton = iconInProviders('Add a subscription');

/// The + on [vendor]'s head in Providers, Add a subscription, where more
/// than one agent takes subscriptions.
Finder addOn(WidgetTester tester, String vendor) => _onLine(
  tester.getRect(inProvidersPanel(find.text(vendor))),
  addSubscriptionButton,
);

/// What [finder] finds in Add a subscription.
Finder inAdding(Finder finder) =>
    descendant(of: find.byType(AddSubscription), matching: finder);

/// What [finder] finds in a plan's menu, over the window.
Finder inPlanMenu(Finder finder) =>
    descendant(of: find.byType(MenuPanel), matching: finder);

/// A token's plan chip in Providers opened per subscription, whatever it
/// reads: Main's plan is its login's, and only Second's row has one.
final planChip = inProvidersPanel(find.byType(HeaderChip));

/// Add a subscription's field labelled [label], as Its name or Its token.
Finder subscriptionField(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextField),
);

/// Types [name] and [token] into Add a subscription's fields, and lets Add
/// take them.
Future<void> typeSubscription(
  WidgetTester tester, {
  required String name,
  required String token,
}) async {
  await tester.enterText(subscriptionField('Its name'), name);
  await tester.enterText(subscriptionField('Its token'), token);
  await tester.pump();
}

/// Where [bar], a window's bar in Providers, has its fill as laid out now,
/// and its track.
({Rect fill, Rect track}) fillOf(WidgetTester tester, Finder bar) {
  final fill = find.descendant(
    of: find.descendant(of: bar, matching: find.byType(FractionallySizedBox)),
    matching: find.byType(DecoratedBox),
  );
  final track = find.descendant(of: bar, matching: find.byType(ShareBar));
  return (fill: tester.getRect(fill), track: tester.getRect(track));
}

/// How much of [bar], a window's bar in Providers, its fill covers as laid
/// out now, in whole percent, rounded.
int filledOf(WidgetTester tester, Finder bar) {
  final (:fill, :track) = fillOf(tester, bar);
  return (fill.width / track.width * 100).round();
}

/// The pace mark on [bar], a window's bar in Providers: the ink's mark
/// standing over and under it.
Finder paceMarkOn(WidgetTester tester, Finder bar) {
  final ink = Palette.of(tester.element(bar)).ink;
  return find.descendant(
    of: bar,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color == ink,
    ),
  );
}

/// How many pace marks stand on Providers' bars, on all of them.
int paceMarksInProviders(WidgetTester tester) => [
  for (final bar in inProvidersPanel(find.byType(MachineBar)).evaluate())
    paceMarkOn(
      tester,
      find.byElementPredicate((each) => each == bar),
    ).evaluate().length,
].fold(0, (sum, count) => sum + count);

/// The marks of the status bar's figures that stand on their ground with
/// the pointer away, as one whose panel shows does, from the bar's left
/// end.
List<GlyphData> litOnBar(WidgetTester tester) {
  final raised = Palette.of(tester.element(statusBar)).hoverRaised;
  return [
    for (final ground
        in find
            .descendant(
              of: statusBar,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).color == raised,
              ),
            )
            .evaluate())
      if (ground.findAncestorWidgetOfExactType<BarPanel>() == null &&
          ground.findAncestorWidgetOfExactType<HoldButton>() == null)
        for (final glyph
            in find
                .descendant(
                  of: find.byElementPredicate((each) => each == ground),
                  matching: find.byType(Glyph),
                )
                .evaluate())
          (glyph.widget as Glyph).data,
  ];
}

/// The machine's line at Home's foot.
final machineFoot = find.byType(MachineFoot);

/// What [finder] finds in Home's foot.
Finder onFoot(Finder finder) =>
    find.descendant(of: machineFoot, matching: finder);

/// The words the status bar reads of the machine, in order from its left
/// end, while the Machine panel is closed: Pause all's, at its end, left
/// out.
List<String> barWords(WidgetTester tester) => _machineWords(tester, statusBar);

/// The words the Machine panel reads, in reading order, from its head.
List<String> panelWords(WidgetTester tester) => wordsIn(tester, machinePanel);

/// The words Home's foot reads of the machine, in order from its left end,
/// while the Machine panel is closed: Pause all's, at its end, left out.
List<String> footWords(WidgetTester tester) =>
    _machineWords(tester, machineFoot);

/// The words drawn in what [finder] finds, as [wordsIn] reads them, but for
/// those of Pause all's or Resume all's hold.
List<String> _machineWords(WidgetTester tester, Finder finder) => [
  for (final element
      in find
          .descendant(of: finder, matching: find.byType(RichText))
          .evaluate())
    if (element.findAncestorWidgetOfExactType<HoldButton>() == null)
      if ((element.widget as RichText).text.toPlainText() case final words
          when words.isNotEmpty)
        words,
];

/// Clicks [finder] in the status bar, and lets the panel it opens, Machine
/// or Providers, grow to its end.
Future<void> openMachinePanel(WidgetTester tester, Finder finder) async {
  await tester.tap(onBar(finder));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks [vendor]'s figure in the status bar, and lets Providers grow to
/// its end.
Future<void> openProvidersPanel(WidgetTester tester, GlyphData vendor) =>
    openMachinePanel(tester, barFigure(vendor));

/// Clicks [vendor]'s figure in the status bar with Shift held, and lets
/// Providers grow to its end with every agent, or, open with every agent
/// already, sink back into the bar (providers-split/p1 A).
Future<void> shiftClickProviders(WidgetTester tester, GlyphData vendor) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.tap(onBar(barFigure(vendor)));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// [text], as a figure's words, in the status bar itself, outside the
/// panels over it, whose rows can read the same.
Finder barText(String text) => find.byElementPredicate(
  (element) =>
      element.widget is Text &&
      (element.widget as Text).data == text &&
      element.findAncestorWidgetOfExactType<StatusBar>() != null &&
      element.findAncestorWidgetOfExactType<BarPanel>() == null,
);

/// [glyph]'s figure in the status bar itself, outside the panels over it,
/// whose tiles and vendors draw the same marks.
Finder barFigure(GlyphData glyph) => find.byElementPredicate(
  (element) =>
      element.widget is Glyph &&
      (element.widget as Glyph).data == glyph &&
      element.findAncestorWidgetOfExactType<StatusBar>() != null &&
      element.findAncestorWidgetOfExactType<BarPanel>() == null,
);

/// Taps the machine's half of Home's foot, at RAM, and lets the Machine
/// panel's sheet it opens rise to its end.
Future<void> openMachineSheet(WidgetTester tester) async {
  await tester.tap(onFoot(findGlyph(Glyphs.ram)));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Taps the vendors' half of Home's foot, at Claude's mark, and lets the
/// Providers panel's sheet it opens rise to its end.
Future<void> openProvidersSheet(WidgetTester tester) async {
  await tester.tap(onFoot(findGlyph(claudeMark)));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The name of the tile Machine shows picked, the one its raised ground
/// lies under, or null with none.
String? pickedTile(WidgetTester tester) {
  final mark = tester.getRect(inMachinePanel(find.byType(TabMark)));
  return [
    for (final name in ['CPU', 'Memory', 'Disk'])
      if (mark.contains(tester.getCenter(inMachinePanel(find.text(name)))))
        name,
  ].firstOrNull;
}

/// Disk's tile in the Machine panel, its words in order: its name, its share,
/// and what stands beside that, where anything does.
List<String> diskTileWords(WidgetTester tester) {
  final words = wordsIn(tester, inMachinePanel(find.byType(Tabs<MachineTile>)));
  return words.sublist(words.indexOf('Disk'));
}

/// The ink of the share, or of the words beside it, that Disk's tile reads as
/// [words].
Color? diskTileInk(WidgetTester tester, String words) => tester
    .widget<Text>(
      inMachinePanel(
        find.descendant(
          of: find.byType(Tabs<MachineTile>),
          matching: find.text(words),
        ),
      ),
    )
    .style
    ?.color;

/// The bar of the drive called [name] in the Machine panel, with what stands
/// over it, where the machine has two.
Finder driveBar(String name) => inMachinePanel(
  find.ancestor(of: find.text(name), matching: find.byType(DriveBar)),
);

/// The ink of the [share] over the bar of the drive called [name].
Color? driveShareInk(WidgetTester tester, String name, String share) => tester
    .widget<Text>(
      find.descendant(of: driveBar(name), matching: find.text(share)),
    )
    .style
    ?.color;

/// Taps what [finder] finds in the Machine panel, a tile, a row or a
/// button, and lets what it opens come to its end.
Future<void> tapInMachine(WidgetTester tester, Finder finder) async {
  await tester.tap(inMachinePanel(finder));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The words the Machine panel reads from [from] up to, not with, [to].
List<String> machineWordsBetween(WidgetTester tester, String from, String to) {
  final words = panelWords(tester);
  return words.sublist(words.indexOf(from), words.indexOf(to));
}

/// The words the Machine panel reads from [from] to its end.
List<String> machineWordsFrom(WidgetTester tester, String from) {
  final words = panelWords(tester);
  return words.sublist(words.indexOf(from));
}

/// The chevrons in the Machine panel on the row of [label]: one where the
/// row opens, none where it doesn't.
Finder chevronsOn(WidgetTester tester, String label) => _onLine(
  tester.getRect(inMachinePanel(find.text(label))),
  inMachinePanel(
    find.byWidgetPredicate(
      (widget) => widget is Glyph && widget.data == Glyphs.chevronRight,
    ),
  ),
);

/// Of what [finder] finds, each whose middle stands within the height of
/// [line], where a row's words stood as this was called. [finder] looks
/// once a lookup, and each it finds is measured where it is: looking the
/// window through again for each took a capture of Providers 28 s (A581).
Finder _onLine(Rect line, Finder finder) => _OnLineFinder(finder, line);

class _OnLineFinder extends ChainedFinder {
  _OnLineFinder(super.parent, this.line);

  final Rect line;

  @override
  String get description => describeMatch(Plurality.many);

  @override
  String describeMatch(Plurality plurality) =>
      '${parent.describeMatch(plurality)} from ${line.top} to ${line.bottom} '
      'down the window';

  @override
  Iterable<Element> filter(Iterable<Element> parentCandidates) =>
      parentCandidates.where((element) {
        final box = element.renderObject! as RenderBox;
        final y = box.localToGlobal(box.size.center(Offset.zero)).dy;
        return y >= line.top && y <= line.bottom;
      });
}

/// Clicks [finder] in the Providers panel, as Reset now, or in what it
/// opened, as its confirm, and lets what it opens or closes come to its
/// end.
Future<void> tapInProviders(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}
