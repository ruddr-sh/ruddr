import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import 'decisions_state.dart' show panelOwnerProvider, passedOnProvider;
import 'rail_state.dart' show ProjectPage;

// The trail (navigation.md, *One history holds where you came from*;
// patches/c2; A520): each decision that's open keeps the place it was
// opened from. ‹, Escape and ‹'s tip read it for where to go back to, and
// your answer for where the next one waits.

/// A place a decision is opened from, by its name alone: how it stood is
/// kept where it always is, as a list's scroll or a page's.
@immutable
sealed class Place {
  const Place();
}

/// What the chat area shows, with nothing beside it: what a panel belongs
/// to ([panelOwnerProvider]), as a chat or a project's view.
final class AreaPlace extends Place {
  const AreaPlace(this.owner);

  final Object? owner;

  @override
  bool operator ==(Object other) => other is AreaPlace && other.owner == owner;

  @override
  int get hashCode => Object.hash(AreaPlace, owner);
}

/// Chat [chat]'s Decisions, listed in the side panel or on the phone's
/// screen.
final class DecisionsPlace extends Place {
  const DecisionsPlace(this.chat);

  final ChatId chat;

  @override
  bool operator ==(Object other) =>
      other is DecisionsPlace && other.chat == chat;

  @override
  int get hashCode => Object.hash(DecisionsPlace, chat);
}

/// The place what's under it stands in, for a press in it to open a
/// decision from ([PlaceHere.of]): a list says itself so, and what says
/// none stands in the chat area.
class PlaceHere extends InheritedWidget {
  const PlaceHere({super.key, required this.place, required super.child});

  final Place place;

  /// The place [context] stands in, as a press there finds it.
  static Place of(BuildContext context, WidgetRef ref) =>
      context.getInheritedWidgetOfExactType<PlaceHere>()?.place ??
      AreaPlace(ref.read(panelOwnerProvider));

  @override
  bool updateShouldNotify(PlaceHere oldWidget) => place != oldWidget.place;
}

/// A decision that's open, by what holds it: the side panel of what
/// [holder] is ([panelOwnerProvider]), or its own screen on the phone
/// ([ownScreen]).
typedef OpenDecision = ({Object? holder, DecisionId id});

/// What holds a decision on its own screen, on the phone.
const ownScreen = #ownScreen;

/// How a decision came to be open: the place it was opened [from], and the
/// one your answers [began] with there, where they passed on to it; null
/// for one you opened yourself (navigation.md, *Your answer passes on where
/// you opened it*).
@immutable
class Opened {
  const Opened(this.from, {this.began});

  final Place from;
  final DecisionId? began;

  /// How the next one is open, as your answer to [answered], open as this
  /// says, passes on to it: it takes its place.
  Opened passedOn(DecisionId answered) =>
      Opened(from, began: began ?? answered);

  @override
  bool operator ==(Object other) =>
      other is Opened && other.from == from && other.began == began;

  @override
  int get hashCode => Object.hash(from, began);
}

/// The trail a window opens with, which `main` sets from what started the
/// app, as Reopen or the last window kept it, or none.
final startTrailProvider = Provider<Map<OpenDecision, Opened>>(
  (ref) => const {},
);

/// Where each decision that's open was opened from, one trail on the
/// device, a decision in each panel its own (A60).
final trailProvider = NotifierProvider<Trail, Map<OpenDecision, Opened>>(
  Trail.new,
);

class Trail extends Notifier<Map<OpenDecision, Opened>> {
  @override
  Map<OpenDecision, Opened> build() => ref.read(startTrailProvider);

  /// How [open] came to be open: from the chat area it stands over, where
  /// the trail doesn't say, as for one an older version handed on.
  Opened of(OpenDecision open) =>
      state[open] ??
      Opened(
        AreaPlace(
          open.holder == ownScreen ? ref.read(panelOwnerProvider) : open.holder,
        ),
      );

  /// [open] opens as [how] says, in place of how it was open before, so
  /// one you open yourself is the one your answers begin with, open already
  /// or not (L151): but while the band of your last answer still stands over
  /// it ([passedOnProvider]), it's as that answer left it.
  void opened(OpenDecision open, Opened how) {
    final banded = ref.read(passedOnProvider)?.to == open.id;
    state = {
      ...state,
      open: Opened(
        how.from,
        began: how.began ?? (banded ? state[open]?.began : null),
      ),
    };
  }

  /// [open] is open no more.
  void left(OpenDecision open) {
    if (!state.containsKey(open)) return;
    state = {...state}..remove(open);
  }
}

/// Where a decision opened from [Place] goes back to by its ‹ and Escape,
/// as ‹'s tip says it (navigation.md, *Doors, menus and keys*, rule 1;
/// L175): Back to Decisions, a chat by its name, as Back to Design pages,
/// or a project's view, as Back to Decisions from the project's.
final backToProvider = Provider.family<String, Place>((ref, place) {
  final name = switch (place) {
    DecisionsPlace() => 'Decisions',
    AreaPlace(owner: final ChatId id) => ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == id).firstOrNull?.name,
      ),
    ),
    AreaPlace(owner: (_, final ProjectPage view)) => view.label,
    AreaPlace() => null,
  };
  return name == null ? 'Back' : 'Back to $name';
});
