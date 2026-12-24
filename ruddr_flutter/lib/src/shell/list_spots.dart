import 'package:flutter/foundation.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/project.dart';
import '../widgets/wheel_glide.dart';
import 'margin.dart' show ThreadsFilter;

/// Where each chat's lists stand as you left them (A344): its Pages, its
/// Decisions, its Threads and its Code's Work and Files, each by the chat
/// and the list, on the desktop and the phone, with the folds you opened in
/// them and the threads you chose to see, which are part of where a list
/// stands; and a project's, as each tab of its Issues (A400). A list built again, as its chat shows again, as its screen comes
/// back on the phone, or as you come back to it from what it opened, stands
/// where you left it. It lives while the app runs.
final listSpotsProvider = Provider<ListSpots>((ref) => ListSpots());

class ListSpots {
  final _scrolls = <(ChatId, Object), ScrollSpot>{};
  final _projectScrolls = <(ProjectId, Object), ScrollSpot>{};
  final _folds = <ChatId, ListFolds>{};

  /// Where [chat]'s [list], one of its panel's kinds or of its Code's
  /// views, scrolls to ([GlideScrollView.spot]).
  ScrollSpot scrollOf(ChatId chat, Object list) =>
      _scrolls.putIfAbsent((chat, list), ScrollSpot.new);

  /// Where [project]'s [list], one of its views' parts, as a tab of its
  /// Issues in one repository, scrolls to.
  ScrollSpot projectScrollOf(ProjectId project, Object list) =>
      _projectScrolls.putIfAbsent((project, list), ScrollSpot.new);

  /// What [chat]'s lists keep open of their folds, and the threads it shows.
  ListFolds foldsOf(ChatId chat) => _folds.putIfAbsent(chat, ListFolds.new);
}

/// What a chat's lists keep open of their folds as you left them, and which
/// of its threads its Threads shows (A344). Find's words aren't among them:
/// a list you come back to doesn't look for them.
class ListFolds {
  /// Pages' groups opened past their first five, by their keys.
  final pagesGroups = ValueNotifier<Set<Object>>(const {});

  /// Whether Pages' fold of its project's other chats' pages is open.
  final pagesOthers = ValueNotifier(false);

  /// Which of its threads Threads shows: open ones, resolved ones or all.
  final threadsFilter = ValueNotifier(ThreadsFilter.open);

  /// Decisions' topics of Settled you opened.
  final decisionTopics = ValueNotifier<Set<String>>(const {});

  /// Decisions' topics of Settled that show every row.
  final wholeTopics = ValueNotifier<Set<String>>(const {});

  /// Whether Code's Work has its Reviewed group open.
  final workReviewed = ValueNotifier(false);
}

/// [kept], one of what a chat's list keeps ([ListFolds]), as a hook's state
/// that builds again as it changes; one of the widget's own from [start] for
/// a list no chat keeps, a project's.
ValueNotifier<T> useKept<T>(ValueNotifier<T>? kept, T start) {
  final own = useState(start);
  final shown = kept ?? own;
  useListenable(shown);
  return shown;
}
