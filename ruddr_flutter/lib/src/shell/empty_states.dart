import 'package:flutter/widgets.dart';

import '../app.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'on_its_way.dart' show OnItsWayFace, ViewNone;
import 'open_chat.dart' show NoneOpen;
import 'pairing_state.dart' show lockedDetail, lockedWords;

/// What each part of the window shows with nothing to show, kept here so one
/// file changes when they do.
///
/// The shell page draws no empty state. These are the coordinator's
/// defaults until the owner settles them, after *Calm is the point* and
/// *Only what the app can do*: an empty part shows nothing, and no copy is
/// added, as Focus with nothing in it; but the list of chats, which design
/// page 17 draws, and the chat's place with none open, which says so as a
/// project's empty views do (L620).
abstract final class EmptyStates {
  /// No chats yet: where they will show, under the rail's header (design
  /// page 17, A first start's `.rail .empty`).
  static Widget chats(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
    child: Text(
      'No chats yet. The agents you bring in show here, each with the name '
      'and face you gave it.',
      style: TextStyle(
        fontSize: FontSizes.s,
        height: 1.5,
        color: Palette.of(context).ink3,
      ),
    ),
  );

  /// No chat open: Ruddr's face at rest over one line, what [none] leaves
  /// you to do (L620; github.md, *A view that holds nothing says so with
  /// its face at rest*); and the bare page ground while a chat may still
  /// come in by itself. While the keyring's question stands, what the window
  /// waits for (A542).
  static Widget chat(BuildContext context, NoneOpen none) => switch (none) {
    NoneOpen.comes => const SizedBox.expand(),
    NoneOpen.locked => const OnItsWayFace(
      wait: ViewNone(lockedWords, where: lockedDetail),
    ),
    NoneOpen.choose => const OnItsWayFace(
      wait: ViewNone('Choose a chat, or start a new one.'),
    ),
    NoneOpen.start => const OnItsWayFace(wait: ViewNone('Start a new chat.')),
  };

  /// The title bar with no chat open: the app's name alone.
  static Widget title(BuildContext context) => const Text(appName);
}
