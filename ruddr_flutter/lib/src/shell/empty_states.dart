import 'package:flutter/widgets.dart';

import '../app.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';

/// What each part of the window shows with nothing to show, kept here so one
/// file changes when they do.
///
/// The shell page draws no empty state. These are the coordinator's
/// defaults until the owner settles them, after *Calm is the point* and
/// *Only what the app can do*: an empty part shows nothing, and no copy is
/// added; but the list of chats, which design page 17 draws.
abstract final class EmptyStates {
  /// Nothing in Needs you: no heading and no rows, so the chat list starts
  /// under the rail's header. Null folds Needs you away.
  static Widget? needsYou(BuildContext context) => null;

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

  /// No chat open, as at launch: the bare page ground.
  static Widget chat(BuildContext context) => const SizedBox.expand();

  /// The title bar with no chat open: the app's name alone.
  static Widget title(BuildContext context) => const Text(appName);
}
