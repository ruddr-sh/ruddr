import 'package:flutter/foundation.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/project.dart';
import '../widgets/glide_list.dart';
import '../widgets/wheel_glide.dart';
import 'margin.dart' show ThreadsFilter;

/// Where each chat's lists stand as you left them (A344): its Pages, its
/// Decisions, its Threads and its Code's Work and Files, each by the chat
/// and the list, on the desktop and the phone, with the folds you opened in
/// them and the threads you chose to see, which are part of where a list
/// stands; and a project's, as each tab of its Issues (A400), each lane of
/// its PRs and the lists of its other views (L713). A list built again, as
/// its chat shows again, as its screen comes back on the phone, or as you
/// come back to it from what it opened, stands where you left it. It lives
/// while the app runs.
final listSpotsProvider = Provider<ListSpots>((ref) => ListSpots());

/// Where a list scrolls to, and how tall its rows stood.
typedef _ListSpot = ({ScrollSpot spot, GlideRows rows});

class ListSpots {
  final _lists = <(ChatId, Object), _ListSpot>{};
  final _projectLists = <(ProjectId, Object), _ListSpot>{};
  final _folds = <ChatId, ListFolds>{};

  /// Where [chat]'s [list], one of its panel's kinds or of its Code's
  /// views, scrolls to ([GlideScrollView.spot]).
  ScrollSpot scrollOf(ChatId chat, Object list) => _of(chat, list).spot;

  /// How tall the rows of [chat]'s [list] stood, for one that builds only
  /// those in sight ([GlideList.rows]): built again, it stands where it
  /// scrolls to by the rows it hasn't built yet too.
  GlideRows rowsOf(ChatId chat, Object list) => _of(chat, list).rows;

  _ListSpot _of(ChatId chat, Object list) =>
      _lists.putIfAbsent((chat, list), _newSpot);

  /// Where [project]'s [list], one of its views' parts, as a tab of its
  /// Issues in one repository, scrolls to.
  ScrollSpot projectScrollOf(ProjectId project, Object list) =>
      _ofProject(project, list).spot;

  /// How tall the rows of [project]'s [list] stood, as [rowsOf] a chat's.
  GlideRows projectRowsOf(ProjectId project, Object list) =>
      _ofProject(project, list).rows;

  _ListSpot _ofProject(ProjectId project, Object list) =>
      _projectLists.putIfAbsent((project, list), _newSpot);

  static _ListSpot _newSpot() => (spot: ScrollSpot(), rows: GlideRows());

  /// What [chat]'s lists keep open of their folds, and the threads it shows.
  ListFolds foldsOf(ChatId chat) => _folds.putIfAbsent(chat, ListFolds.new);
}

/// Where the chats' list stood as the last window left it, which `main` sets
/// from what started the app; null for its top.
final startChatsStandProvider = Provider<ChatsStand?>((ref) => null);

/// Where the chats' list stands, one for the rail's and Home's, so that a
/// window made narrower than a desktop's, or wide again, moves none of it.
final chatsSpotProvider = Provider<ChatsSpot>((ref) {
  final spot = ChatsSpot(ref.read(startChatsStandProvider));
  ref.onDispose(spot.dispose);
  return spot;
});

/// The row at the top of the chats' list's view, by its chat, and how far
/// down the view its top stands: above it, under 0, for one cut there.
typedef ChatsStand = ({ChatId chat, double under});

/// Where the chats' list stands, by the row at its view's top, so that it
/// opens there however tall its rows and the window are by then (shell.md,
/// *Ruddr opens where you left it*). It says as that changes.
///
/// A list opens on that row once it lists it, and stays on it until the
/// window [lists] what orders the rows; from then on it stands still as they
/// move, as it does while it runs.
class ChatsSpot extends ScrollSpot with ChangeNotifier {
  ChatsSpot([this._stands]);

  /// Where the list stands, or stood as it was last shown; null for its top.
  ChatsStand? get stands => _stands;
  ChatsStand? _stands;

  GlideRows? _rows;
  Map<Key, ChatId> _chats = const {};

  /// Whether the rows came in their order, and just did, and whether they've
  /// moved since, when a list still on its way to its row goes no further.
  var _ordered = false;
  var _orderedNow = false;
  var _moved = false;

  /// Where the list opened, by how far down and the row there: as near
  /// [stands] as it could, which stays what it was until either changes.
  ({double at, ChatId? top})? _opened;

  /// The list has [chats] by their rows' keys, in their order, laid out as
  /// [rows] tells, [ordered] once the window heard what orders them.
  void lists(GlideRows rows, Map<Key, ChatId> chats, {required bool ordered}) {
    if (rows != _rows) {
      _rows = rows;
      _ordered = false;
      _moved = false;
      _opened = null;
    }
    _moved =
        _moved ||
        _ordered && !listEquals([..._chats.values], [...chats.values]);
    _orderedNow = ordered && !_ordered;
    _ordered = ordered;
    _chats = chats;
  }

  /// The key of the row the list stays on as its rows come in their order;
  /// null once they have.
  Key? get holding => _ordered && !_orderedNow
      ? null
      : _chats.entries
            .where((row) => row.value == _stands?.chat)
            .firstOrNull
            ?.key;

  @override
  bool get opens => _stands != null;

  @override
  bool get holds => !_ordered;

  @override
  double? get opensAt {
    final stands = _stands;
    if (stands == null) return 0;
    if (_moved) return null;
    for (final MapEntry(:key, value: chat) in _chats.entries) {
      if (chat != stands.chat) continue;
      final top = _rows?.offsetOf(key);
      return top == null ? null : top - stands.under;
    }
    return null;
  }

  @override
  void opened(double at) => _opened = (at: at, top: _topAt(at)?.chat);

  @override
  void keep(double at) {
    final top = _topAt(at);
    if (_opened == (at: at, top: top?.chat)) return;
    _opened = null;
    if (top == _stands) return;
    _stands = top;
    notifyListeners();
  }

  /// The first row in sight with the list [at] down, or its last where all
  /// are above, as among the archived; null at its top.
  ChatsStand? _topAt(double at) {
    final rows = _rows;
    final startsAt = rows?.startsAt;
    if (rows == null || startsAt == null || at <= 0) return null;
    for (final row in rows.laidOut) {
      final top = startsAt + row.top - at;
      if (top + row.height <= 0) continue;
      if (_chats[row.id] case final chat?) return (chat: chat, under: top);
    }
    final last = _chats.entries.lastOrNull;
    final top = last == null ? null : rows.offsetOf(last.key);
    return top == null ? null : (chat: last!.value, under: top - at);
  }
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
