import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/rail.dart' show Rail;

import 'fixtures.dart';
import 'list_spots_fixtures.dart' show listUnder;

/// More chats than the chats' list shows at once (L641).
abstract final class LongRail {
  /// Task [n] of [project], at rest, its answer for you, not seen yet, [n]
  /// minutes before the shell page's rows were drawn; with [asks], it waits
  /// on your Allow?.
  static Chat task(
    int n, {
    Project project = Projects.larch,
    bool asks = false,
  }) {
    final at = ChatState.drawnAt.subtract(Duration(minutes: n));
    return Chat(
      id: ChatId(200 + n),
      name: 'Task $n',
      project: project.name,
      projectId: project.id,
      palette: project.palette,
      folder: project.folder,
      approvals: [
        if (asks)
          Approval(
            id: 'push-$n',
            summary: 'git push origin task-$n',
            requestedAt: at,
            tool: 'Bash',
          ),
      ],
      latest: 'Task $n is done.',
      latestAt: at,
      newsAt: at,
      forYouAt: at,
      seed: 'aa53',
    );
  }

  /// Tasks [from] to [to], of Larch, the newest first.
  static List<Chat> tasks(int from, int to) => [
    for (var n = from; n <= to; n++) task(n),
  ];

  /// Old 1 to [count], archived, the latest first.
  static List<Chat> archived(int count) => [
    for (var n = 1; n <= count; n++)
      Chat(
        id: ChatId(300 + n),
        name: 'Old $n',
        project: Projects.larch.name,
        projectId: Projects.larch.id,
        palette: Projects.larch.palette,
        folder: Projects.larch.folder,
        archivedAt: ChatState.drawnAt.subtract(Duration(days: n)),
        latest: 'Old $n is done.',
        latestAt: ChatState.drawnAt.subtract(Duration(days: n)),
        seed: 'aae2',
      ),
  ];
}

/// The chats' list's view, in the rail, and on the phone, or in a window as
/// narrow, in Home.
Finder get railList => listUnder(find.byType(Rail));
Finder get homeList => listUnder(find.byType(Home));

/// The first row in sight in [list], by its chat's name, and how far down
/// the view its top stands, in whole pixels.
({String name, int under}) topRowIn(WidgetTester tester, Finder list) {
  final view = tester.getRect(list);
  final rows = [
    for (final row in tester.widgetList<ChatRow>(
      find.descendant(of: list, matching: find.byType(ChatRow)),
    ))
      (name: row.chat.name, at: tester.getRect(find.byWidget(row))),
  ]..sort((a, b) => a.at.top.compareTo(b.at.top));
  final first = rows.firstWhere((row) => row.at.bottom > view.top + 1);
  return (name: first.name, under: (first.at.top - view.top).round());
}
