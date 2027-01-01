import 'dart:async' show scheduleMicrotask;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import 'chat_find_state.dart' show chatFindProvider;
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
    this.opened = const {},
  });

  /// What it shows, which is what it's known by: a place stands once in the
  /// line.
  final Place place;

  /// What [panel] belongs to ([panelOwnerProvider]).
  final Object? owner;

  final ChatId? chat;
  final RailState rail;
  final SidePanel panel;

  /// The issue open in the project's view.
  final IssueOpened? issue;

  /// The file open in the Files that shows, by its path.
  final String? file;

  /// How each thing [panel] holds came to be open ([trailProvider]).
  final PanelTrail opened;

  /// It showing [place], with [panel] in the side panel, open as it was, and
  /// no issue nor file open.
  PhoneStep _at(Place place, [SidePanel panel = const SidePanel()]) {
    final things = panel.things;
    return PhoneStep(
      place: place,
      owner: owner,
      chat: chat,
      rail: rail,
      panel: panel,
      opened: {
        for (final MapEntry(key: thing, value: how) in opened.entries)
          if (things.contains(thing)) thing: how,
      },
    );
  }

  /// Whether it's the place [other] is: the same one, or the same file, which
  /// two links of the same Files opened (A731).
  bool stands(PhoneStep other) =>
      place == other.place ||
      switch ((place, other.place)) {
        (
          (PlaceKind.file, final FilesOf files),
          (PlaceKind.file, final FilesOf others),
        ) =>
          files.first == others.first && file == other.file,
        _ => false,
      };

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
      mapEquals(other.opened, opened);

  @override
  int get hashCode => Object.hash(place, owner, chat, rail, panel, issue, file);
}

typedef _Read = T Function<T>(ProviderListenable<T> provider);

/// The project's Files or the chat's that shows, [owner]'s or its [panel]'s,
/// or the file a name opened there (A529), and what a link opened in the place
/// of any of them (A731); null while none does.
FilesOf? _filesShown(_Read read, Object? owner, SidePanel panel) {
  final files = _filesIn(read, owner, panel);
  return files == null ? null : read(filesFrontProvider(files));
}

FilesOf? _filesIn(_Read read, Object? owner, SidePanel panel) {
  if (panel.namedShown case final named?) return named;
  if (panel.codeFilesShown case final chat?) {
    final project = read(
      chatsProvider.select(
        (chats) => chats.value
            ?.where((each) => each.id == chat)
            .firstOrNull
            ?.projectId,
      ),
    );
    return project == null ? null : FilesOf(project, chat: chat);
  }
  return switch (owner) {
    (final ProjectId project, ProjectPage.code)
        when read(codeShowsProvider(project)) == CodeShows.files =>
      FilesOf(project),
    _ => null,
  };
}

/// What [panel] shows as a screen of its own on the phone; null while it's
/// closed, or holds what a sheet shows, a chat's terminals, its routines or
/// what its agent runs in the background, or its chat's Find with the chat
/// itself at one it found.
Place? _panelPlace(SidePanel panel, Object? owner) =>
    switch (panel.placeShown) {
      (PlaceKind.decision, final DecisionId id) => switch (panel.page) {
        PanelPage.decision => (PlaceKind.decision, id),
        PanelPage.history => (PlaceKind.history, id),
        PanelPage.version => (PlaceKind.version, (id, panel.version)),
      },
      (PlaceKind.page, final id) when panel.shows == PanelKind.code => (
        PlaceKind.review,
        id,
      ),
      (PlaceKind.reviewAsked, _) => (PlaceKind.reviewAsked, owner),
      (
        PlaceKind.terminals ||
            PlaceKind.routines ||
            PlaceKind.routine ||
            PlaceKind.background,
        _,
      ) =>
        null,
      (PlaceKind.find, _) when panel.find!.inChat => null,
      final place => place,
    };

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
  final over = switch (_panelPlace(panel, owner)) {
    // The file a link opened in its place, if one did (A731).
    (PlaceKind.file, _) => (PlaceKind.file, files),
    final place => place,
  };
  final Place place = switch (owner) {
    _ when over != null && (over.$1 != PlaceKind.code || file == null) => over,
    _ when file != null => (PlaceKind.file, files),
    (final ProjectId project, ProjectPage _) when issue != null => (
      PlaceKind.issue,
      (project, issue.number),
    ),
    (ProjectId _, ProjectPage _) => (PlaceKind.view, owner),
    _ when draft != null => (PlaceKind.newChat, draft),
    final ChatId id when ref.watch(openScreenProvider) == id => (
      PlaceKind.agentScreen,
      id,
    ),
    final ChatId id => (PlaceKind.chat, id),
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
    opened:
        ref.watch(trailProvider.select((trail) => trail[owner])) ?? const {},
  );
});

/// The screen [step]'s panel, its issue or its file stands over: its chat's
/// thread, or its project's view.
PhoneStep _areaOf(PhoneStep step) => switch (step.owner) {
  (ProjectId _, ProjectPage _) => step._at((PlaceKind.view, step.owner)),
  final ChatId chat => step._at((PlaceKind.chat, chat)),
  _ => step._at(homePlace),
};

/// The screens that stand between [_areaOf] what shows, [top], and it, where
/// nothing else says how you came to it: where the trail says each thing in
/// its panel was opened from, a decision's own under its history, and the
/// tree under a file.
List<PhoneStep> _between(PhoneStep top) => switch (_before(top)) {
  final before? => [..._between(before), before],
  null => const [],
};

/// The screen of its own panel's that stands right under [top] ([_between]);
/// none where that's its area.
PhoneStep? _before(PhoneStep top) {
  SidePanel decision(PanelPage page) => SidePanel(
    decision: top.panel.decision,
    seenAtOpen: top.panel.seenAtOpen,
    page: page,
  );
  final panel = switch (top.place.$1) {
    PlaceKind.history => decision(PanelPage.decision),
    PlaceKind.version => decision(PanelPage.history),
    // The tree of its Files, but for a file a name opened (A529).
    PlaceKind.file when top.panel.codeFilesShown != null => top.panel,
    PlaceKind.file when top.panel.namedShown == null => null,
    _ => switch (top.opened[top.panel.thingShown]?.from) {
      final from? => top.panel.backTo(from),
      null => null,
    },
  };
  final place = panel == null ? null : _panelPlace(panel, top.owner);
  return place == null ? null : top._at(place, panel!);
}

/// The line under [top] where nothing says how you came to it, as in a
/// window just narrowed to the phone's frame: Home, the chat a project's view
/// stands over, what [top] stands over, then what's between. It begins with
/// [top]'s chat ([PhoneSteps.began]).
PhoneSteps _standing(PhoneStep top) {
  final area = _areaOf(top);
  return PhoneSteps(
    [
      PhoneStep(
        place: homePlace,
        rail: RailState(view: top.rail.view, project: top.rail.project),
      ),
      if (area.place.$1 == PlaceKind.view)
        if (top.chat case final chat?) _thread(chat, top.rail),
      area,
      ..._between(top),
    ],
    began: switch (area.place) {
      (PlaceKind.chat, final ChatId chat) => chat,
      _ => null,
    },
  );
}

/// [chat]'s thread, over Home as [rail] has it.
PhoneStep _thread(ChatId chat, RailState rail) => PhoneStep(
  place: (PlaceKind.chat, chat),
  owner: chat,
  chat: chat,
  rail: RailState(view: rail.view, project: rail.project),
);

/// Chat [ChatId]'s coordinator's, as the list has it; as it last had it, once
/// the chat is deleted; null until the list comes, and for no member's.
final _coordinatorProvider = NotifierProvider.autoDispose
    .family<_Coordinator, ChatId?, ChatId>(_Coordinator.new);

class _Coordinator extends Notifier<ChatId?> {
  _Coordinator(this.chat);

  final ChatId chat;

  @override
  ChatId? build() {
    final listed = ref.watch(
      chatsProvider.select(
        (chats) =>
            switch (chats.value?.where((each) => each.id == chat).firstOrNull) {
              final row? => (coordinator: row.coordinator),
              null => null,
            },
      ),
    );
    return listed == null ? stateOrNull : listed.coordinator;
  }
}

/// [steps] with each place once, as it last stood, and none at [top], Home
/// first: a place opened again moves to the top.
List<PhoneStep> _once(List<PhoneStep> steps, PhoneStep top) => [
  steps.first,
  for (final (at, step) in steps.indexed)
    if (at > 0 &&
        step.place != homePlace &&
        !step.stands(top) &&
        !steps.skip(at + 1).any(step.stands))
      step,
];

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
    (PlaceKind.newChat, final key) => read(newChatProvider)?.key != key,
    (PlaceKind.page || PlaceKind.review, final PageId id) => noPage(id),
    (PlaceKind.decision || PlaceKind.history, final DecisionId id) ||
    (PlaceKind.version, (final DecisionId id, _)) => noDecision(id),
    _ => false,
  };
}

/// The screens under the one that shows, Home first: what [phoneLineProvider]
/// holds, or, where nothing says how you came here, how it stands
/// ([_standing]), the coordinator's chat a member's began over
/// ([PhoneSteps.began]); what's gone passed over. None while Home shows.
final phoneUnderProvider = Provider.autoDispose<PhoneSteps>((ref) {
  final top = ref.watch(phoneTopProvider);
  return PhoneSteps(
    _under(ref.watch, _held(ref.watch, ref.watch(phoneLineProvider), top), top),
  );
});

/// The screens under [top] that [line] holds, or how it stands where that
/// holds none ([_standing]): each once, what's gone passed over.
PhoneSteps _held(_Read read, PhoneSteps line, PhoneStep top) {
  if (top.place == homePlace) return PhoneSteps.none;
  final PhoneSteps(:all, :began) = line.all.isEmpty ? _standing(top) : line;
  final steps = _once(all, top);
  return PhoneSteps([
    for (final (at, step) in steps.indexed)
      if (at == 0 || !_gone(read, step)) step,
    // A chat's Find stands over its chat, which stood over it while you were
    // at one it found (A550).
    if (top.place case (
      PlaceKind.find,
      final ChatId chat,
    ) when !steps.any((step) => step.place == (PlaceKind.chat, chat)))
      _areaOf(top),
  ], began: began);
}

/// The screens under [top], [held] of them, with the one they began over
/// ([_beganOver]) over Home.
List<PhoneStep> _under(_Read read, PhoneSteps held, PhoneStep top) => [
  for (final (at, step) in held.all.indexed) ...[
    step,
    if (at == 0)
      if (_beganOver(read, held, top) case final over?
          when !held.all.any((step) => step.place == over.place))
        over,
  ],
];

/// The chat of the coordinator of the one [held] began with, a member's
/// ([PhoneSteps.began]), as the list has it now; null where the list hasn't
/// come, has no such chat, or [top] is it.
PhoneStep? _beganOver(_Read read, PhoneSteps held, PhoneStep top) {
  final PhoneSteps(:all, :began) = held;
  if (began == null) return null;
  final coordinator = read(_coordinatorProvider(began));
  if (coordinator == null || top.place == (PlaceKind.chat, coordinator)) {
    return null;
  }
  final listed = read(
    chatsProvider.select(
      (chats) => chats.value?.any((each) => each.id == coordinator) ?? false,
    ),
  );
  if (!listed) return null;
  return _thread(coordinator, (all.skip(1).firstOrNull ?? top).rail);
}

/// Some steps, equal to others that are the same.
@immutable
class PhoneSteps {
  const PhoneSteps(this.all, {this.began});

  static const none = PhoneSteps([]);

  final List<PhoneStep> all;

  /// The chat they began with over Home, where a notification opened it, or
  /// nothing says how you came to it. A member's stands over its
  /// coordinator's, which isn't among them: the list says which that is, and
  /// may come only later, as when the notification started Ruddr, and may
  /// have changed by the time you go back there ([_beganOver]).
  final ChatId? began;

  @override
  bool operator ==(Object other) =>
      other is PhoneSteps && other.began == began && listEquals(other.all, all);

  @override
  int get hashCode => Object.hash(began, Object.hashAll(all));
}

/// Whether the window has the phone's frame, as the phone's shell tells it
/// from when it stands to when it goes.
final phoneFrameProvider = Provider<PhoneFrame>((ref) => PhoneFrame());

class PhoneFrame {
  final _shells = <PhoneFrameShell>[];

  bool get stands => _shells.isNotEmpty;

  /// The phone's shell comes.
  void comes(PhoneFrameShell shell) => _shells.add(shell);

  /// It goes, as the window takes the desktop's frame.
  void goes(PhoneFrameShell shell) => _shells.remove(shell);

  /// Closes each sheet, question and picture open over the phone's screens,
  /// under another screen or not, and Scan or Type it; none in the desktop's
  /// frame.
  void closeOver() {
    for (final shell in [..._shells]) {
      shell.closesOver();
    }
  }

  /// Goes back as the phone's Back does, but from Home, which it never leaves
  /// Ruddr by (A660); nothing in the desktop's frame.
  void back() => _shells.lastOrNull?.goesBack();
}

/// What the phone's shell does for what stands outside it ([PhoneFrame]).
abstract interface class PhoneFrameShell {
  /// Closes each sheet, question and picture open over its screens, and Scan
  /// or Type it.
  void closesOver();

  /// Goes back as the system's Back does, but from Home.
  void goesBack();
}

/// The line, while the window has the phone's frame: the screens you left,
/// Home first, as each stood; empty while Home shows, or while nothing you
/// opened says how you came to what shows. It goes as the window takes the
/// desktop's frame, and never as the phone turns or its keyboard comes.
final phoneLineProvider = NotifierProvider.autoDispose<PhoneLine, PhoneSteps>(
  PhoneLine.new,
);

class PhoneLine extends Notifier<PhoneSteps> {
  /// Whether something opens, or Back goes back: what opens within it is part
  /// of it.
  var _moving = false;

  /// The place that showed as something last opened, or Back last went back;
  /// null before either.
  Place? _at;

  @override
  PhoneSteps build() => PhoneSteps.none;

  PhoneStep get _top => ref.read(phoneTopProvider);

  /// The line as it stands under the screen that shows.
  PhoneSteps get _line => _held(ref.read, state, _top);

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
    final line = _line;
    _move(opens);
    final now = _top;
    if (now.place == left.place) return;
    if (now.place == homePlace) return forget();
    final area = _areaOf(now);
    final steps = [...line.all, if (_stays(left)) left];
    if (now.owner != left.owner && now.place != area.place && !straight) {
      steps.add(area);
    }
    if (steps.last.place == area.place) steps.addAll(_between(now));
    // Opened again, the coordinator's chat it began over goes to the top, as
    // any place does.
    final again = _beganOver(ref.read, line, left)?.place == now.place;
    state = PhoneSteps(_once(steps, now), began: again ? null : line.began);
  }

  /// Does [open], as a notification does, which starts the line afresh: what
  /// it opens, over Home, a member's chat over its coordinator's.
  void afresh(void Function() open) {
    final left = _top;
    final home = left.place == homePlace ? left : _line.all.first;
    _move(open);
    final now = _top;
    if (now.place == homePlace) return forget();
    final PhoneSteps(:all, :began) = _standing(now);
    state = PhoneSteps(_once([home, ...all.skip(1)], now), began: began);
  }

  /// Whether Back goes to [place] from the screen that shows.
  bool leadsTo(Place place) =>
      _under(ref.read, _line, _top).lastOrNull?.place == place;

  /// Goes back to the screen under the one that shows, as you left it.
  void back() {
    final top = _top;
    final line = _line;
    final to = _under(ref.read, line, top).lastOrNull;
    if (to == null) return;
    state = switch (line.all) {
      // To Home, or off the line's first chat to the one it began over.
      [_] => to.place == homePlace ? PhoneSteps.none : PhoneSteps(line.all),
      final all => PhoneSteps([...all]..removeLast(), began: line.began),
    };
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
  /// reads another repository, and a project's view once it's deleted: Back
  /// takes it off, unless you left it, once what told of it has been heard.
  /// What it was opened from may show by itself already, as the project's
  /// issues do.
  void went(Place was) {
    // Where Ruddr opened again on it, nothing has moved yet.
    bool byItself() => !_moving && (_at ?? was) == was && _top.place != was;
    if (!byItself()) return;
    scheduleMicrotask(() {
      if (!ref.mounted || !byItself()) return;
      final shows = _top.place;
      final PhoneSteps(:all, :began) = state;
      if (all.lastOrNull?.place != shows) return back();
      state = PhoneSteps([...all]..removeLast(), began: began);
      _at = shows;
    });
  }

  /// Forgets it, Home showing.
  void forget() => state = PhoneSteps.none;

  /// Whether [left] stays under what opened from it: not a new page asked
  /// for or a review on its way, whose place what comes takes, nor a new
  /// chat left.
  bool _stays(PhoneStep left) => switch (left.place.$1) {
    PlaceKind.newPage || PlaceKind.reviewAsked => false,
    PlaceKind.newChat => ref.read(newChatProvider)?.key == left.place.$2,
    _ => true,
  };

  /// [step], a page in it keeping where it stands ([SidePanel.at]).
  PhoneStep _leaving(PhoneStep step) => switch (step.place) {
    (PlaceKind.page, final PageId page) => PhoneStep(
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
    if (over.place.$1 == PlaceKind.newPage) {
      ref.read(liveNewPageProvider.notifier).leave();
    }
    // Off a chat's Find, the chat is where you were reading.
    if (over.place case (PlaceKind.find, final ChatId chat)) {
      ref.read(chatFindProvider(chat).notifier).goBack();
    }
    if (over.file != null && step.file == null) _file(over)?.closeFile();
    if ((over.owner, over.issue) case (
      (final ProjectId project, ProjectPage _),
      != null,
    ) when step.issue == null || !_inProject(step.owner, project)) {
      ref.read(issueOpenedProvider(project).notifier).gone();
    }
    if (over.owner != step.owner) {
      panel.giveBack(over.owner, const SidePanel());
    }
    if (step.place.$1 != PlaceKind.newChat) {
      ref.read(newChatProvider.notifier).leave();
    }
    ref.read(openChatIdProvider.notifier).backTo(step.chat);
    ref
        .read(openScreenProvider.notifier)
        .backTo(step.place.$1 == PlaceKind.agentScreen ? step.chat : null);
    ref.read(railProvider.notifier).backTo(step.rail);
    if ((step.owner, step.issue) case (
      (final ProjectId project, ProjectPage _),
      final issue?,
    )) {
      ref.read(issueOpenedProvider(project).notifier).backTo(issue);
    }
    panel.giveBack(step.owner, step.panel);
    ref.read(trailProvider.notifier).giveBack(step.owner, step.opened);
    // The file with the link that led on from it stands in front again (A731).
    if (step.place case (PlaceKind.file, final FilesOf files)) {
      ref.read(filesOverProvider(files.first).notifier).backTo(files);
    }
    if (step.file case final file?) {
      final places = _file(step);
      if (places != null && places.state.file != file) places.openFile(file);
    }
  }

  /// Whether [owner] is a view of project [project].
  static bool _inProject(Object? owner, ProjectId project) => switch (owner) {
    (final ProjectId id, ProjectPage _) => id == project,
    _ => false,
  };

  /// What moves the Files [step] shows.
  FilesPlaces? _file(PhoneStep step) => switch (step.place) {
    (PlaceKind.file, final FilesOf files) => ref.read(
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
  /// phone's to: never in the desktop's frame, nor, given [to], where Back
  /// goes elsewhere.
  bool backOnPhone({Place? to}) {
    if (!read(phoneFrameProvider).stands) return false;
    final line = read(phoneLineProvider.notifier);
    if (to != null && !line.leadsTo(to)) return false;
    line.back();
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

  /// The PR whose review the side panel this stands in shows, or is reading,
  /// for its row in the list beside it to be marked (A659).
  /// One of another project's than [project], the list's, marks none.
  int? pullBeside(ProjectId project) {
    final owner = ownerHere();
    return panelHere(
      (panel) => switch (panel.pullShown) {
        final number? when panel.showsPull(project, number, owner: owner) =>
          number,
        _ => null,
      },
    );
  }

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

  final Place place;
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
    return PlaceHere(
      place: placeOfScreen(place),
      child: PanelHere(
        left: shows != null ? null : left ?? _last,
        child: widget.child,
      ),
    );
  }
}
