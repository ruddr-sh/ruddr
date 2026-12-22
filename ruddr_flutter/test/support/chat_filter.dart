import 'dart:io' show File;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_filter.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';

import 'app.dart';
import 'captures.dart' show setDesktopDrawingSize;
import 'decision_panel.dart' show wordsIn;
import 'fixtures.dart';
import 'motion.dart';
import 'phone.dart' show setPhoneDrawingSize;
import 'threads.dart' show iconNamed;

// The list's filter and its groups (design page 1, *Filter and group*), and
// the rail's other choices this device keeps, as their tests start the app
// on them, open them and read them.

/// The filter's button, in the rail's header or the phone's app bar.
Finder get filterButton => iconNamed(ChatFilter.label);

/// The filter's popover, or its sheet on the phone.
Finder get filterPanel => find.ancestor(
  of: find.text('Group by project'),
  matching: find.byType(PopPanel),
);

/// The words the filter reads, in reading order, from its title.
List<String> filterWords(WidgetTester tester) => wordsIn(tester, filterPanel);

/// Taps the filter's button, and lets its popover, or its sheet, open to
/// its end.
Future<void> openFilter(WidgetTester tester) async {
  await tester.tap(filterButton);
  await settle(tester);
}

/// [project]'s tick in the open filter.
Finder filterTick(String project) =>
    find.descendant(of: filterPanel, matching: find.text(project));

/// Taps [project]'s tick in the open filter, and lets the list take it.
Future<void> tickInFilter(WidgetTester tester, String project) async {
  await tester.tap(filterTick(project));
  await settle(tester);
}

/// Turns Group by project in the open filter, and lets the list take it.
Future<void> turnGrouping(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: filterPanel, matching: find.byType(ToggleSwitch)),
  );
  await settle(tester);
}

/// What the list of chats reads, from its top: each group's name, and each
/// row's first line, its chat's name, with its project after a dot while
/// the row shows it.
List<String> listLines(WidgetTester tester) {
  final list = find.byType(ChatList);
  final lines = [
    for (final element
        in find
            .descendant(of: list, matching: find.byType(ProjectGroupName))
            .evaluate())
      (
        tester.getTopLeft(find.byWidget(element.widget)).dy,
        tester
            .widget<Text>(
              find.descendant(
                of: find.byWidget(element.widget),
                matching: find.byType(Text),
              ),
            )
            .data!,
      ),
    for (final element
        in find.descendant(of: list, matching: find.byType(ChatRow)).evaluate())
      (
        tester.getTopLeft(find.byWidget(element.widget)).dy,
        _firstLine(tester, element.widget as ChatRow),
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, line) in lines) line];
}

/// [row]'s first line as it reads: its chat's name, and its project after
/// a dot while it shows it.
String _firstLine(WidgetTester tester, ChatRow row) {
  final name = row.chat.name;
  final drawn = find.descendant(
    of: find.byWidget(row),
    matching: find.textContaining(name),
  );
  return (tester.widget<Text>(drawn.first).textSpan?.toPlainText() ??
          tester.widget<Text>(drawn.first).data!)
      .trim();
}

/// A device's keeping of the rail's choices, held in memory in place of its
/// file, as it writes and reads them ([RailChoicesFile.encode] and
/// [RailChoicesFile.decode]), so that a test starts the window again on
/// what the last one kept.
class KeptRailChoices extends RailChoicesFile {
  KeptRailChoices() : super(File('kept-in-memory'));

  String? _kept;

  @override
  Future<RailChoices> read() async => switch (_kept) {
    final kept? => RailChoicesFile.decode(kept),
    null => const RailChoices(),
  };

  @override
  Future<void> write(RailChoices choices) async =>
      _kept = RailChoicesFile.encode(choices);

  /// Whether anything was written to it.
  bool get wroteAny => _kept != null;

  /// What it keeps now, as the next window reads it.
  RailChoices get now => switch (_kept) {
    final kept? => RailChoicesFile.decode(kept),
    null => const RailChoices(),
  };
}

/// The shell page's chats, at rest, in their five projects, an Allow? from
/// Retry fix's agent waiting in Needs you.
FakeBackend shellChats() =>
    FakeBackend(chats: ChatState.atRest, projects: Projects.all);

/// Starts the app on [backend] in a desktop window the size of the shell
/// page's, its rail's choices as [kept] keeps them on this device.
Future<void> showDesktopKept(
  WidgetTester tester,
  FakeBackend backend,
  KeptRailChoices kept,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    overrides: [
      railChoicesFileProvider.overrideWithValue(kept),
      railChoicesAtStartProvider.overrideWithValue(kept.now),
    ],
  );
  await deliver(tester);
}

/// Starts the app on [backend] at the phone drawing's size, its Home's
/// choices as [kept] keeps them on this device.
Future<void> showPhoneKept(
  WidgetTester tester,
  FakeBackend backend,
  KeptRailChoices kept,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    overrides: [
      railChoicesFileProvider.overrideWithValue(kept),
      railChoicesAtStartProvider.overrideWithValue(kept.now),
    ],
  );
  await deliver(tester);
}
