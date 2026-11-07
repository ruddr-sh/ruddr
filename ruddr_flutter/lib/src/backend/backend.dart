import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';

/// What the window reads from the server (SPEC §12.3), behind one interface.
abstract interface class Backend {
  /// Every chat: the list now, then the list again after each change.
  Stream<List<Chat>> watchChats();
}

/// The backend the app runs on, which `main` sets.
final backendProvider = Provider<Backend>(
  (ref) => throw UnimplementedError('The app sets its backend at startup.'),
);

/// Every chat. Until the first list arrives, and while the backend fails,
/// there are none to show.
final chatsProvider = StreamProvider<List<Chat>>(
  (ref) => ref.watch(backendProvider).watchChats(),
);
