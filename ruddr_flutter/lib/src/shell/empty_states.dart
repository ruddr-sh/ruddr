import 'package:flutter/widgets.dart';

import '../app.dart';

/// What each part of the window shows with nothing to show, kept here so one
/// file changes when they do.
///
/// The page draws no empty state. These are the coordinator's defaults until
/// the owner settles them, after *Calm is the point* and *Only what the app
/// can do*: an empty part shows nothing, and no copy is added.
abstract final class EmptyStates {
  /// Nothing in Needs you: no heading and no rows, so the chat list starts
  /// under the rail's header. Null folds Needs you away.
  static Widget? needsYou(BuildContext context) => null;

  /// No chats yet: the rail holds its header alone, over an empty list.
  static Widget chats(BuildContext context) => const SizedBox.shrink();

  /// No chat open, as at launch: the bare page ground.
  static Widget chat(BuildContext context) => const SizedBox.expand();

  /// The title bar with no chat open: the app's name alone.
  static Widget title(BuildContext context) => const Text(appName);
}
