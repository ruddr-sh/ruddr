import 'package:flutter/foundation.dart';

/// Whether [platform] is a phone's, Android's or iOS's: the one check for a
/// phone (S548). An iPhone has the phone's layout and behaviour wherever
/// Android has them, and calls nothing that only a desktop has, such as its
/// window and its screens' work areas. What only Android has, as its Back
/// and its emulator's way to the PC, asks for Android itself.
bool isPhone(TargetPlatform platform) => switch (platform) {
  TargetPlatform.android || TargetPlatform.iOS => true,
  _ => false,
};
