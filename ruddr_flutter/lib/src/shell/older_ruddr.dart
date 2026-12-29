import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../model/phone_platform.dart' show isPhone;

// What the app says where its server lacks what a view reads, or what you
// asked of it ([ServerLacks]), and nothing stands in for it (A642): a store
// updates a phone by itself, days before its PC's Ruddr moves.

/// That the server is older than the app: your PC's, on a phone.
String get olderRuddr => isPhone(defaultTargetPlatform)
    ? "Your PC's Ruddr is older than this phone's"
    : "Ruddr's server is older than this app";

/// What the server's update brings, [toDo], as `see Issues`: said under
/// [olderRuddr].
String updateItTo(String toDo) => 'Update it to $toDo';
