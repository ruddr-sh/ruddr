import 'dart:async' show scheduleMicrotask;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import 'decisions_state.dart';
import 'files_state.dart';
import 'issue_view.dart' show IssueOpened, issueOpenedProvider;
import 'new_chat.dart' show newChatProvider;
import 'open_chat.dart';
import 'pages_state.dart' show pageSpotsProvider;
import 'project_work.dart' show CodeShows, codeShowsProvider;
import 'rail_state.dart';
import 'trail.dart';
import 'web_page_pane.dart' show liveNewPageProvider;

// The phone's line (navigation.md, *One history holds where you came from*;
// A521): the screens you came through, from Home to the one under the one
// that shows. Opening anything adds the screen you leave, and Back takes the
// last off and shows it as you left it, whatever kind it is.

/// The kinds of screen the phone stacks, one thing on each.
enum PhoneKind {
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

  /// The file a Files has open, by whose it is ([FilesOf]).
  file,

  /// A chat's lists, by the chat: its pages, decisions, threads and code.
  pages,
  decisions,
  threads,
  code,

  /// A page of Ruddr's, by its id.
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
}

/// What a screen of the phone's shows, which is what it's known by: a place
/// stands once in the line.
typedef PhonePlace = (PhoneKind, Object?);

/// Home, the line's first.
const PhonePlace homePlace = (PhoneKind.home, null);

/// A screen of the phone's as it stands, or as you left it: the open chat,
/// the rail and the side panel, which between them say what shows, as one
/// value, for Back to put back.
@immutable
class PhoneStep {
  const PhoneStep({
    required this.place,
    this.owner,
    this.chat,
    this.rail = const RailState(),
    this.panel = const SidePanel(),
    this.issue,
    this.file,
    this.opened,
  });

  final PhonePlace place;

  /// What [panel] belongs to ([panelOwnerProvider]).
  final Object? owner;

  final ChatId? chat;
  final RailState rail;
  final SidePanel panel;

  /// The issue open in the project's view.
  final IssueOpened? issue;

  /// The file open in the Files that shows, by its path.
  final String? file;

  /// How the decision [panel] holds came to be open ([trailProvider]).
  final Opened? opened;

  /// It showing [place], with [panel] in the side panel, and no issue nor
  /// file open.
  PhoneStep _at(PhonePlace place, [SidePanel panel = const SidePanel()]) =>
      PhoneStep(
        place: place,
        owner: owner,
        chat: chat,
        rail: rail,
        panel: panel,
      );

  @override
  bool operator ==(Object other) =>
      other is PhoneStep &&
      other.place == place &&
      other.owner == owner &&
      other.chat == chat &&
      other.rail == rail &&
      other.panel == panel &&
      other.issue == issue &&
      other.file == file &&
      other.opened == opened;

  @override
  int get hashCode =>
      Object.hash(place, owner, chat, rail, panel, issue, file, opened);
}

typedef _Read = T Function<T>(ProviderListenable<T> provider);

/// The project's Files or the chat's that shows, [owner]'s or its [panel]'s;
/// null while none does.
FilesOf? _filesShown(_Read read, Object? owner, SidePanel panel) {
  if (panel.codeFilesShown case final chat?) {
    final project = read(
      chatsProvider.select(
        (chats) => chats.value
            ?.where((each) => each.id == chat)
            .firstOrNull
            ?.projectId,
      ),
    );
    return project == null ? null : (project: project, chat: chat);
  }
  return switch (owner) {
    (final ProjectId project, ProjectPage.code)
        when read(codeShowsProvider(project)) == CodeShows.files =>
      (project: project, chat: null),
    _ => null,
  };
}

/// What [panel] shows as a screen of its own on the phone; null while it's
/// closed, or holds what a sheet shows, a chat's terminals or its routines.
PhonePlace? _panelPlace(SidePanel panel, Object? owner) {
  if (!panel.open) return null;
  switch (panel.shows) {
    case PanelKind.pages:
      if (panel.pageShown case final page?) return (PhoneKind.page, page);
      if (panel.webShown != null) return (PhoneKind.site, panel.webFrom);
      if (panel.newPageOf case final chat?) return (PhoneKind.newPage, chat);
      return (PhoneKind.pages, panel.pagesOf);
    case PanelKind.decisions:
      if (panel.decision case final id?) {
        return switch (panel.page) {
          PanelPage.decision => (PhoneKind.decision, id),
          PanelPage.history => (PhoneKind.history, id),
          PanelPage.version => (PhoneKind.version, (id, panel.version)),
        };
      }
      return (PhoneKind.decisions, panel.decisionsOf);
    case PanelKind.threads:
      return (PhoneKind.threads, panel.threadsOf);
    case PanelKind.code:
      if (panel.reviewAsked != null) return (PhoneKind.reviewAsked, owner);
      if (panel.reviewPageShown case final review?) {
        return (PhoneKind.review, review);
      }
      return (PhoneKind.code, panel.code.of);
    case PanelKind.terminals || PanelKind.routines:
      return null;
  }
}

/// The screen that shows on the phone, as the open chat, the rail and the
/// side panel say it: the line's top, which isn't in it.
final phoneTopProvider = Provider<PhoneStep>((ref) {
  final draft = ref.watch(newChatProvider.select((draft) => draft?.key));
  final chat = ref.watch(openChatIdProvider);
  final rail = ref.watch(railProvider);
  final owner = ref.watch(panelOwnerProvider);
  final panel = ref.watch(sidePanelProvider);
  final files = _filesShown(ref.watch, owner, panel);
  final file = files == null
      ? null
      : ref.watch(filesPlaceProvider(files).select((place) => place.file));
  final issue = switch (owner) {
    (final ProjectId project, final ProjectPage page) => ref.watch(
      issueOpenedProvider(
        project,
      ).select((opened) => opened?.from == page ? opened : null),
    ),
    _ => null,
  };
  final over = _panelPlace(panel, owner);
  final PhonePlace place = switch (owner) {
    _ when over != null && (over.$1 != PhoneKind.code || file == null) => over,
    _ when file != null => (PhoneKind.file, files),
    (final ProjectId project, ProjectPage _) when issue != null => (
      PhoneKind.issue,
      (project, issue.number),
    ),
    (ProjectId _, ProjectPage _) => (PhoneKind.view, owner),
    _ when draft != null => (PhoneKind.newChat, draft),
    final ChatId id when ref.watch(openScreenProvider) == id => (
      PhoneKind.agentScreen,
      id,
    ),
    final ChatId id => (PhoneKind.chat, id),
    _ => homePlace,
  };
  return PhoneStep(
    place: place,
    owner: owner,
    chat: chat,
    rail: rail,
    panel: panel,
    issue: issue,
    file: file,
    opened: switch (panel.decision) {
      final id? => ref.watch(
        trailProvider.select((trail) => trail[(holder: owner, id: id)]),
      ),
      null => null,
    },
  );
});

/// The screen [step]'s panel, its issue or its file stands over: its chat's
/// thread, or its project's view.
PhoneStep _areaOf(PhoneStep step) => switch (step.owner) {
  (ProjectId _, ProjectPage _) => step._at((PhoneKind.view, step.owner)),
  final ChatId chat => step._at((PhoneKind.chat, chat)),
  _ => step._at(homePlace),
};

/// The screens that stand between [_areaOf] what shows, [top], and it, where
/// nothing else says how you came to it: a decision's own under its history,
/// the tree under a file; and, until each goes back where you opened it, a
/// chat's pages under a page or a site, and its work under a review (A79,
/// L370).
List<PhoneStep> _between(PhoneStep top) {
  final chat = switch (top.owner) {
    final ChatId chat => chat,
    _ => null,
  };
  SidePanel decision(PanelPage page) => SidePanel(
    decision: top.panel.decision,
    seenAtOpen: top.panel.seenAtOpen,
    page: page,
  );
  final id = top.panel.decision;
  return switch (top.place.$1) {
    PhoneKind.history => [
      top._at((PhoneKind.decision, id), decision(PanelPage.decision)),
    ],
    PhoneKind.version => [
      top._at((PhoneKind.decision, id), decision(PanelPage.decision)),
      top._at((PhoneKind.history, id), decision(PanelPage.history)),
    ],
    PhoneKind.file when top.panel.codeShown != null => [
      top._at((PhoneKind.code, top.panel.code.of), top.panel),
    ],
    PhoneKind.page || PhoneKind.site when chat != null => [
      top._at((
        PhoneKind.pages,
        top.panel.pagesOf ?? chat,
      ), SidePanel(kind: PanelKind.pages, pagesOf: top.panel.pagesOf ?? chat)),
    ],
    PhoneKind.review || PhoneKind.reviewAsked when chat != null => [
      top._at(
        (PhoneKind.code, chat),
        SidePanel(
          kind: PanelKind.code,
          code: CodeHeld(of: chat),
        ),
      ),
    ],
    _ => const [],
  };
}

/// The line under [top] where nothing says how you came to it, as in a
/// window just narrowed to the phone's frame, and after a notification:
/// Home, a member's coordinator's chat, the chat a project's view stands
/// over, what [top] stands over, then what's between.
List<PhoneStep> _standing(_Read read, PhoneStep top) {
  final chats = read(chatsProvider).value ?? const <Chat>[];
  final area = _areaOf(top);
  final coordinator = switch (area.place) {
    (PhoneKind.chat, final ChatId id) =>
      chats.where((each) => each.id == id).firstOrNull?.coordinator,
    _ => null,
  };
  PhoneStep thread(ChatId chat) => PhoneStep(
    place: (PhoneKind.chat, chat),
    owner: chat,
    chat: chat,
    rail: RailState(view: top.rail.view, project: top.rail.project),
  );
  return _once([
    PhoneStep(
      place: homePlace,
      rail: RailState(view: top.rail.view, project: top.rail.project),
    ),
    if (coordinator != null && chats.any((each) => each.id == coordinator))
      thread(coordinator),
    if (area.place.$1 == PhoneKind.view)
      if (top.chat case final chat?) thread(chat),
    area,
    ..._between(top),
  ], top.place);
}

/// [steps] with each place once, as it last stood, and none at [top], Home
/// first: a place opened again moves to the top.
List<PhoneStep> _once(List<PhoneStep> steps, PhonePlace top) {
  final last = {for (final (at, step) in steps.indexed) step.place: at};
  return [
    steps.first,
    for (final (at, step) in steps.indexed)
      if (at > 0 &&
          step.place != homePlace &&
          step.place != top &&
          last[step.place] == at)
        step,
  ];
}

/// Whether what [step] shows has gone for good, so that Back goes past it: a
/// chat deleted, a page dropped, a decision or a project no longer there.
/// What hasn't come yet, as after the app starts or while the server is out
/// of reach, hasn't gone.
bool _gone(_Read read, PhoneStep step) {
  bool missing<T>(
    ProviderListenable<AsyncValue<List<T>>> list,
    bool Function(T each) isIt,
  ) => switch (read(list)) {
    AsyncValue(:final value?) => !value.any(isIt),
    _ => false,
  };
  bool noPage(PageId id) =>
      missing(agentPagesProvider, (each) => each.id == id && !each.dropped);
  bool noDecision(DecisionId id) =>
      missing(decisionsProvider, (each) => each.id == id);
  final gone = switch (step.owner) {
    final ChatId chat => missing(chatsProvider, (each) => each.id == chat),
    (final ProjectId project, ProjectPage _) => missing(
      projectsProvider,
      (each) => each.id == project,
    ),
    _ => false,
  };
  if (gone) return true;
  return switch (step.place) {
    (PhoneKind.newChat, final key) => read(newChatProvider)?.key != key,
    (PhoneKind.page || PhoneKind.review, final PageId id) => noPage(id),
    (PhoneKind.decision || PhoneKind.history, final DecisionId id) ||
    (PhoneKind.version, (final DecisionId id, _)) => noDecision(id),
    _ => false,
  };
}

/// The screens under the one that shows, Home first: what [phoneLineProvider]
/// holds, or, where nothing says how you came here, how it stands
/// ([_standing]); what's gone passed over. None while Home shows.
final phoneUnderProvider = Provider.autoDispose<PhoneSteps>((ref) {
  return PhoneSteps(
    _under(
      ref.watch,
      ref.watch(phoneLineProvider),
      ref.watch(phoneTopProvider),
    ),
  );
});

/// The screens under [top], of [line] ([phoneUnderProvider]).
List<PhoneStep> _under(_Read read, List<PhoneStep> line, PhoneStep top) {
  if (top.place == homePlace) return const [];
  final steps = line.isEmpty ? _standing(read, top) : _once(line, top.place);
  return [
    for (final (at, step) in steps.indexed)
      if (at == 0 || !_gone(read, step)) step,
  ];
}

/// Some steps, equal to others that are the same.
@immutable
class PhoneSteps {
  const PhoneSteps(this.all);

  final List<PhoneStep> all;

  @override
  bool operator ==(Object other) =>
      other is PhoneSteps && listEquals(other.all, all);

  @override
  int get hashCode => Object.hashAll(all);
}

/// Whether the window has the phone's frame, as the phone's shell tells it
/// from when it stands to when it goes.
final phoneFrameProvider = Provider<PhoneFrame>((ref) => PhoneFrame());

class PhoneFrame {
  var _shells = 0;

  bool get stands => _shells > 0;

  /// The phone's shell comes.
  void comes() => _shells++;

  /// It goes, as the window takes the desktop's frame.
  void goes() => _shells--;
}

/// The line, while the window has the phone's frame: the screens you left,
/// Home first, as each stood; empty while Home shows, or while nothing you
/// opened says how you came to what shows. It goes as the window takes the
/// desktop's frame, and never as the phone turns or its keyboard comes.
final phoneLineProvider =
    NotifierProvider.autoDispose<PhoneLine, List<PhoneStep>>(PhoneLine.new);

class PhoneLine extends Notifier<List<PhoneStep>> {
  /// Whether something opens, or Back goes back: what opens within it is part
  /// of it.
  var _moving = false;

  /// The place that showed as something last opened, or Back last went back;
  /// null before either.
  PhonePlace? _at;

  @override
  List<PhoneStep> build() => const [];

  PhoneStep get _top => ref.read(phoneTopProvider);

  List<PhoneStep> get _steps => _under(ref.read, state, _top);

  void _move(void Function() move) {
    _moving = true;
    try {
      move();
    } finally {
      _moving = false;
      _at = _top.place;
    }
  }

  /// Does [open], which opens something: the screen that showed goes on the
  /// line, as it stood, unless what opened takes its place, as a new chat's
  /// chat does. Opening [thread], a chat's own, closes what stands over it
  /// while that chat shows. A chat or a view that comes showing what it held
  /// stands under that, unless it goes [straight] there, as to an issue your
  /// agent links or a thread's lines, which stands right over what led to it.
  void opening(void Function() open, {ChatId? thread, bool straight = false}) {
    void opens() {
      if (ref.read(panelOwnerProvider) case final ChatId shows
          when shows == thread && ref.read(newChatProvider) == null) {
        ref.read(sidePanelProvider.notifier).close();
      }
      open();
    }

    if (_moving) return opens();
    final left = _leaving(_top);
    final under = _steps;
    _move(opens);
    final now = _top;
    if (now.place == left.place) return;
    if (now.place == homePlace) {
      state = const [];
      return;
    }
    final area = _areaOf(now);
    final steps = [...under, if (_stays(left)) left];
    if (now.owner != left.owner && now.place != area.place && !straight) {
      steps.add(area);
    }
    if (steps.last.place == area.place) steps.addAll(_between(now));
    state = _once(steps, now.place);
  }

  /// Does [open], as a notification does, which starts the line afresh: what
  /// it opens, over Home, a member's chat over its coordinator's.
  void afresh(void Function() open) {
    final left = _top;
    final home = left.place == homePlace ? left : _steps.first;
    _move(open);
    final now = _top;
    state = now.place == homePlace
        ? const []
        : [home, ..._standing(ref.read, now).skip(1)];
  }

  /// Goes back to the screen under the one that shows, as you left it.
  void back() {
    final top = _top;
    final under = _steps;
    if (under.isEmpty) return;
    final to = under.last;
    state = [...under]..removeLast();
    _move(() => _show(to, over: top));
  }

  /// [chat], which what shows is of, is deleted: Back takes it off, once what
  /// told of it has been heard.
  void deleted(ChatId chat) => scheduleMicrotask(() {
    if (!ref.mounted) return;
    if (_top case PhoneStep(owner: final ChatId owner) when owner == chat) {
      back();
    }
  });

  /// What showed at [was] went by itself, as an issue does once its project
  /// reads another repository: Back takes it off, unless you left it, once
  /// what told of it has been heard. What it was opened from may show by
  /// itself already, as the project's issues do.
  void went(PhonePlace was) {
    bool byItself() => !_moving && _at == was && _top.place != was;
    if (!byItself()) return;
    scheduleMicrotask(() {
      if (!ref.mounted || !byItself()) return;
      final shows = _top.place;
      if (state.lastOrNull?.place != shows) return back();
      state = [...state]..removeLast();
      _at = shows;
    });
  }

  /// Forgets it, Home showing.
  void forget() => state = const [];

  /// Whether [left] stays under what opened from it: not a new page asked
  /// for or a review on its way, whose place what comes takes, nor a new
  /// chat left.
  bool _stays(PhoneStep left) => switch (left.place.$1) {
    PhoneKind.newPage || PhoneKind.reviewAsked => false,
    PhoneKind.newChat => ref.read(newChatProvider)?.key == left.place.$2,
    _ => true,
  };

  /// [step], a page in it keeping where it stands ([SidePanel.at]).
  PhoneStep _leaving(PhoneStep step) => switch (step.place) {
    (PhoneKind.page, final PageId page) => PhoneStep(
      place: step.place,
      owner: step.owner,
      chat: step.chat,
      rail: step.rail,
      panel: step.panel.at(
        ref.read(pageSpotsProvider).here(page) ?? step.panel.spot,
      ),
      issue: step.issue,
      file: step.file,
      opened: step.opened,
    ),
    _ => step,
  };

  /// Shows [step] again, as it stood, in place of [over].
  void _show(PhoneStep step, {required PhoneStep over}) {
    final panel = ref.read(sidePanelProvider.notifier);
    if (over.place.$1 == PhoneKind.newPage) {
      ref.read(liveNewPageProvider.notifier).leave();
    }
    if (over.file != null && step.file == null) _file(over)?.closeFile();
    if ((over.owner, over.issue) case (
      (final ProjectId project, ProjectPage _),
      != null,
    ) when step.issue == null) {
      ref.read(issueOpenedProvider(project).notifier).back();
    }
    if (over.owner != step.owner) {
      panel.giveBack(over.owner, const SidePanel());
    }
    if (step.place.$1 != PhoneKind.newChat) {
      ref.read(newChatProvider.notifier).leave();
    }
    ref.read(openChatIdProvider.notifier).backTo(step.chat);
    ref
        .read(openScreenProvider.notifier)
        .backTo(step.place.$1 == PhoneKind.agentScreen ? step.chat : null);
    ref.read(railProvider.notifier).backTo(step.rail);
    if ((step.owner, step.issue) case (
      (final ProjectId project, ProjectPage _),
      final issue?,
    )) {
      ref.read(issueOpenedProvider(project).notifier).backTo(issue);
    }
    panel.giveBack(step.owner, step.panel);
    if ((step.panel.decision, step.opened) case (final id?, final how?)) {
      ref.read(trailProvider.notifier).opened((
        holder: step.owner,
        id: id,
      ), how);
    }
    if (step.file case final file?) {
      final places = _file(step);
      if (places != null && places.state.file != file) places.openFile(file);
    }
  }

  /// What moves the Files [step] shows.
  FilesPlaces? _file(PhoneStep step) => switch (step.place) {
    (PhoneKind.file, final FilesOf files) => ref.read(
      filesPlaceProvider(files).notifier,
    ),
    _ => switch (_filesShown(ref.read, step.owner, step.panel)) {
      final files? => ref.read(filesPlaceProvider(files).notifier),
      null => null,
    },
  };
}

/// What opens on the phone, and its Back, for what opens things on both
/// devices to say once.
extension PhoneLineOf on Ref {
  /// Does [open], which opens something: on the phone, over the screen that
  /// shows, for Back to go back to ([PhoneLine.opening]).
  void opening(void Function() open, {ChatId? thread, bool straight = false}) =>
      read(phoneFrameProvider).stands
      ? read(
          phoneLineProvider.notifier,
        ).opening(open, thread: thread, straight: straight)
      : open();

  /// Goes back on the phone ([PhoneLine.back]), and says whether it's the
  /// phone's to: never in the desktop's frame.
  bool backOnPhone() {
    if (!read(phoneFrameProvider).stands) return false;
    read(phoneLineProvider.notifier).back();
    return true;
  }
}

/// The side panel the screen under it was left with, for what draws there
/// to read in place of the one that shows, which may be another chat's
/// ([panelHere]); none over the screen that shows, and on the desktop.
class PanelHere extends InheritedWidget {
  const PanelHere({super.key, required this.left, required super.child});

  /// The screen as it was left; null while it's the one that shows.
  final PhoneStep? left;

  static PhoneStep? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PanelHere>()?.left;

  /// Whether [context] stands in the screen that shows on the phone, or on
  /// the desktop.
  static bool showsIn(BuildContext context) => _of(context) == null;

  @override
  bool updateShouldNotify(PanelHere oldWidget) => left != oldWidget.left;
}

extension PanelHereOf on WidgetRef {
  /// What [select] reads of the side panel this stands in: the one that
  /// shows, or, on a screen under another on the phone, the one it was left
  /// with ([PanelHere]).
  T panelHere<T>(T Function(SidePanel panel) select) =>
      switch (PanelHere._of(context)) {
        final left? => select(left.panel),
        null => watch(sidePanelProvider.select(select)),
      };

  /// What the side panel this stands in belongs to ([panelOwnerProvider]),
  /// as [panelHere] reads it.
  Object? ownerHere() => switch (PanelHere._of(context)) {
    final left? => left.owner,
    null => watch(panelOwnerProvider),
  };
}

/// The screen at [place] in the phone's stack, [child], which reads the side
/// panel it was left with from the moment another shows ([PanelHere]): under
/// it, and as it slides out.
class StandsAt extends ConsumerStatefulWidget {
  const StandsAt({super.key, required this.place, required this.child});

  final PhonePlace place;
  final Widget child;

  @override
  ConsumerState<StandsAt> createState() => _StandsAtState();
}

class _StandsAtState extends ConsumerState<StandsAt> {
  /// It as it last showed.
  PhoneStep? _last;

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final shows = ref.watch(
      phoneTopProvider.select((top) => top.place == place ? top : null),
    );
    final left = ref.watch(
      phoneUnderProvider.select(
        (under) => under.all.where((step) => step.place == place).firstOrNull,
      ),
    );
    if (shows != null) _last = shows;
    return PanelHere(
      left: shows != null ? null : left ?? _last,
      child: widget.child,
    );
  }
}
