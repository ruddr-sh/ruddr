import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/background_opened.dart' show RunOf;
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import 'decisions_state.dart'
    show PanelKind, panelOwnerProvider, passedOnProvider;
import 'files_state.dart' show FilesOf, filesFrontProvider, filesPlaceProvider;
import 'pages_state.dart' show agentPageProvider;
import 'rail_state.dart' show ProjectPage;
import 'thread_state.dart' show runsKeptProvider;

// The trail (navigation.md, *One history holds where you came from*;
// patches/c2; A520, A522): each thing that's open keeps the place it was
// opened from. ‹, Escape and ‹'s tip read it for where to go back to, and
// your answer for where the next one waits. On the phone, whose screens are
// a line of such places, Back takes the last off ([PhoneLine]).

/// The kinds of place, one thing in each: what the phone stacks a screen of
/// each, but for a chat's terminals and routines, which its sheet shows.
enum PlaceKind {
  home,

  /// A new chat, by its key, until its agent starts.
  newChat,

  /// A chat's thread, by its id.
  chat,

  /// A chat's agent's screen, by the chat.
  agentScreen,

  /// A project's view, by its project and the view.
  view,

  /// A project's issue, by its project and its number.
  issue,

  /// The file a Files has open, by whose it is ([FilesOf]): each file a name
  /// in words opened is its own (A529).
  file,

  /// A chat's lists, by the chat: its pages, decisions, threads, code,
  /// terminals, routines and what its agent runs in the background.
  pages,
  decisions,
  threads,
  code,
  terminals,
  routines,
  background,

  /// What a chat's Find found, by the chat (A550).
  find,

  /// A page of Ruddr's, by its id; for the trail, a review too.
  page,

  /// The site a chat's panel shows, by the chat.
  site,

  /// A new page asked for alone, by its chat.
  newPage,

  /// A decision, by its id; its history; and a version of it, by its id and
  /// the version.
  decision,
  history,
  version,

  /// A review, by its page, and one on its way, by what asked for it.
  review,
  reviewAsked,

  /// A chat's routine, by its name.
  routine,

  /// A subagent's run, and a command a chat's agent left running, by the chat and
  /// its id ([RunOf]; A766).
  subagent,
  command,
}

/// A place a thing is opened from, or a thing that's open, by its name alone,
/// which is what it's known by: how it stood is kept where it always is, as
/// a list's scroll or a page's.
typedef Place = (PlaceKind, Object?);

/// Home, on the phone; on the desktop, nothing open.
const Place homePlace = (PlaceKind.home, null);

/// What the chat area shows with nothing beside it, by what a panel belongs
/// to there, [owner] ([panelOwnerProvider]): a chat, a new one or a
/// project's view.
Place areaOf(Object? owner) => switch (owner) {
  null => homePlace,
  (ProjectId _, ProjectPage _) => (PlaceKind.view, owner),
  final ChatId chat => (PlaceKind.chat, chat),
  _ => (PlaceKind.newChat, owner),
};

/// The place [screen] of the phone's is, as the trail knows it: a decision's
/// history and versions are steps inside it, an agent's screen its chat's,
/// and a review its page's.
Place placeOfScreen(Place screen) => switch (screen) {
  (PlaceKind.history, final id) ||
  (PlaceKind.version, (final id, _)) => (PlaceKind.decision, id),
  (PlaceKind.agentScreen, final chat) => (PlaceKind.chat, chat),
  (PlaceKind.review, final id) => (PlaceKind.page, id),
  _ => screen,
};

/// The place what's under it stands in, for a press in it to open a thing
/// from ([PlaceHere.of]), which each kind of the side panel says of what it
/// shows, and on the phone each screen; what says none stands in the chat
/// area.
class PlaceHere extends InheritedWidget {
  const PlaceHere({super.key, required this.place, required super.child});

  final Place place;

  /// The place [context] stands in, as a press there finds it.
  static Place of(BuildContext context, WidgetRef ref) =>
      context.getInheritedWidgetOfExactType<PlaceHere>()?.place ??
      areaOf(ref.read(panelOwnerProvider));

  @override
  bool updateShouldNotify(PlaceHere oldWidget) => place != oldWidget.place;
}

/// How a thing came to be open: the place it was opened [from], whether that
/// stood [expanded] there, as it does again when you go back to it from a
/// file its words named, which opens docked (A529); and, for a decision, the
/// one your answers [began] with there, where they passed on to it; null for
/// one you opened yourself (navigation.md, *Your answer passes on where you
/// opened it*).
@immutable
class Opened {
  const Opened(this.from, {this.expanded = false, this.began});

  final Place from;
  final bool expanded;
  final DecisionId? began;

  /// How the next one is open, as your answer to [answered], open as this
  /// says, passes on to it: it takes its place.
  Opened passedOn(DecisionId answered) =>
      Opened(from, expanded: expanded, began: began ?? answered);

  /// How it is open once what it was opened from, open as [under] says, is no
  /// more under it: it goes back past that.
  Opened past(Opened under) =>
      Opened(under.from, expanded: under.expanded, began: began);

  @override
  bool operator ==(Object other) =>
      other is Opened &&
      other.from == from &&
      other.expanded == expanded &&
      other.began == began;

  @override
  int get hashCode => Object.hash(from, expanded, began);
}

/// How each thing a side panel holds came to be open, by the thing: a
/// decision, a page, a site, a review by its page, a routine, a file a name
/// in words opened ([SidePanel.things]).
typedef PanelTrail = Map<Place, Opened>;

/// The trail a window opens with, which `main` sets from what started the
/// app, as Reopen or the last window kept it, or none.
final startTrailProvider = Provider<Map<Object?, PanelTrail>>(
  (ref) => const {},
);

/// Where each thing that's open was opened from, one trail on the device,
/// by what each side panel belongs to ([panelOwnerProvider]), as each has
/// its own (A60).
final trailProvider = NotifierProvider<Trail, Map<Object?, PanelTrail>>(
  Trail.new,
);

class Trail extends Notifier<Map<Object?, PanelTrail>> {
  @override
  Map<Object?, PanelTrail> build() => ref.read(startTrailProvider);

  /// How [thing] came to be open in [holder]'s panel: from the chat area it
  /// stands over, where the trail doesn't say, as for one an older version
  /// handed on.
  Opened of(Object? holder, Place thing) =>
      state[holder]?[thing] ?? Opened(areaOf(holder));

  /// [thing] opens in [holder]'s panel as [how] says, in place of how it was
  /// open before, so a decision you open yourself is the one your answers
  /// begin with, open already or not (L151): but while the band of your last
  /// answer still stands over it ([passedOnProvider]), it's as that answer
  /// left it.
  void opened(Object? holder, Place thing, Opened how) {
    final banded = switch (ref.read(passedOnProvider)?.to) {
      final to? => thing == (PlaceKind.decision, to),
      null => false,
    };
    final began = banded ? of(holder, thing).began : null;
    giveBack(holder, {
      ...?state[holder],
      thing: Opened(
        how.from,
        expanded: how.expanded,
        began: how.began ?? began,
      ),
    });
  }

  /// [next] takes [thing]'s place in [holder]'s panel, as a review does the
  /// place of its own opening: it goes back where that would.
  void took(Object? holder, Place thing, {required Place next}) {
    if (state[holder]?[thing] case final how?) opened(holder, next, how);
  }

  /// [file] opens in [holder]'s panel as [how] says, open there already or
  /// not (A529): one that stands under others moves to the front, so what was
  /// opened from it goes back to where it did.
  void fronts(Object? holder, Place file, Opened how) {
    final trail = state[holder] ?? const <Place, Opened>{};
    final was = of(holder, file);
    giveBack(holder, {
      for (final MapEntry(key: thing, value: over) in trail.entries)
        if (thing != file) thing: over.from == file ? over.past(was) : over,
      file: how,
    });
  }

  /// [holder]'s panel holds [things] alone: what else was open there is no
  /// more, and what was opened from it goes back past it, to where that was
  /// opened from.
  void holds(Object? holder, Set<Place> things) {
    final was = state[holder] ?? const {};
    if (was.keys.every(things.contains)) return;
    Opened past(Opened how) {
      final gone = {...was}..removeWhere((thing, _) => things.contains(thing));
      var past = how;
      for (
        var left = gone.remove(past.from);
        left != null;
        left = gone.remove(past.from)
      ) {
        past = past.past(left);
      }
      return past;
    }

    giveBack(holder, {
      for (final MapEntry(key: thing, value: how) in was.entries)
        if (things.contains(thing)) thing: past(how),
    });
  }

  /// Keeps [trail] as [holder]'s.
  void giveBack(Object? holder, PanelTrail trail) => state = {
    for (final MapEntry(:key, :value) in state.entries)
      if (key != holder) key: value,
    if (trail.isNotEmpty) holder: trail,
  };
}

/// How a thing that [holder]'s panel holds goes back by its ‹ and Escape: to
/// where it was opened from ([trailProvider]). A file a name opened goes past
/// those under it that show the one it shows, as a pick in its tree can take
/// it to one: a place stands once (navigation.md, *One history holds where you
/// came from*; A529).
final wayBackProvider = Provider.autoDispose
    .family<Opened, ({Object? holder, Place thing})>((ref, open) {
      final trail =
          ref.watch(trailProvider.select((trail) => trail[open.holder])) ??
          const <Place, Opened>{};
      Object shows(FilesOf files) => ref.watch(
        filesPlaceProvider(
          ref.watch(filesFrontProvider(files)),
        ).select((place) => (files.project, place.worktree, place.file)),
      );
      Opened of(Place thing) => trail[thing] ?? Opened(areaOf(open.holder));
      var back = of(open.thing);
      if (open.thing case (PlaceKind.file, final FilesOf files)) {
        for (
          final past = {open.thing};
          past.add(back.from);
          back = back.past(of(back.from))
        ) {
          final same = switch (back.from) {
            (PlaceKind.file, final FilesOf under) =>
              shows(under) == shows(files),
            _ => false,
          };
          if (!same) break;
        }
      }
      // The list of what a chat's agent runs goes with the last of it (A765).
      if (back.from case (PlaceKind.background, final ChatId chat)) {
        final lists = ref.watch(
          chatsProvider.select(
            (chats) =>
                chats.value
                    ?.where((each) => each.id == chat)
                    .firstOrNull
                    ?.background
                    ?.isNotEmpty ??
                false,
          ),
        );
        if (!lists) return Opened(areaOf(open.holder));
      }
      return back;
    });

/// Where a thing opened from [Place] goes back to by its ‹ and Escape, as
/// ‹'s tip says it (navigation.md, *Doors, menus and keys*, rule 1; L175): a
/// chat's list, as Back to Decisions, a chat by its name, as Back to Design
/// pages, a project's view, as Back to PRs, or the thing whose words led to
/// it, as Back to P8, or the file named before it, as Back to
/// socket_path.dart (A529).
final backToProvider = Provider.autoDispose.family<String, Place>((ref, place) {
  final name = switch (place) {
    (PlaceKind.chat, final ChatId id) => ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == id).firstOrNull?.name,
      ),
    ),
    (PlaceKind.view, (_, final ProjectPage view)) => view.label,
    (PlaceKind.issue, (_, final int number)) => '#$number',
    (PlaceKind.pages, _) => PanelKind.pages.label,
    (PlaceKind.decisions, _) => PanelKind.decisions.label,
    (PlaceKind.threads, _) => PanelKind.threads.label,
    (PlaceKind.code, _) => PanelKind.code.label,
    (PlaceKind.terminals, _) => PanelKind.terminals.label,
    (PlaceKind.routines, _) => PanelKind.routines.label,
    (PlaceKind.background, _) => PanelKind.background.label,
    (PlaceKind.find, _) => PanelKind.find.label,
    // What the subagent that started the one you go back from was asked.
    (PlaceKind.subagent, final RunOf run) =>
      ref.read(runsKeptProvider)[run]?.thread.run?.subagent.words,
    (PlaceKind.decision, final DecisionId id) => ref.watch(
      decisionsProvider.select(
        (decisions) => decisions.value
            ?.where((each) => each.id == id)
            .firstOrNull
            ?.codeLabel,
      ),
    ),
    (PlaceKind.page, final PageId id) => ref.watch(
      agentPageProvider(id).select((page) => page?.titleLabel),
    ),
    (PlaceKind.file, final FilesOf files) => ref.watch(
      filesPlaceProvider(
        files,
      ).select((place) => (place.file ?? files.name?.path)?.split('/').last),
    ),
    _ => null,
  };
  return name == null ? 'Back' : 'Back to $name';
});

extension BackTip on WidgetRef {
  /// What the ‹ of [thing], which [holder]'s panel holds, says: where it goes
  /// back to ([wayBackProvider], [backToProvider]).
  String backTipOf(Object? holder, Place thing) {
    final from = watch(wayBackProvider((holder: holder, thing: thing))).from;
    return watch(
      backToProvider(switch (from) {
        // The file a link opened in its place, if one did (A731).
        (PlaceKind.file, final FilesOf files) => (
          PlaceKind.file,
          watch(filesFrontProvider(files)),
        ),
        _ => from,
      }),
    );
  }
}
