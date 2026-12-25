import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'kept_sends.dart';
import 'sent_once.dart' show sendsAgainProvider;
import 'thread_state.dart';

/// Sends what waited for the server as the window last closed on (A515;
/// chat.md, *Your message shows as you send it*), in the order you wrote
/// it, once this app is paired and its server is one that takes each send's
/// id once ([sendsAgainProvider]), as the app's root listens to it.
final sendsGoOnProvider = Provider<void>((ref) {
  final pairing = ref.watch(pairingNameProvider);
  if (pairing == null || !ref.watch(sendsAgainProvider)) return;
  // A provider changes no other while it's built.
  scheduleMicrotask(() {
    if (!ref.mounted) return;
    for (final kept in ref.read(keptSendsProvider).left(pairing)) {
      switch (kept.to) {
        case final ToChat to:
          final ThreadNotifier notifier = switch (to.thread) {
            null => ref.read(threadProvider(to.chat).notifier),
            final thread => ref.read(
              chatThreadItemsProvider((to.chat, thread)).notifier,
            ),
          };
          unawaited(notifier.goOn(kept, to));
      }
    }
  });
});
