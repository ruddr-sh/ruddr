import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';

/// What you asked of each chat's agent, kept from your ask until the server
/// answers, so that what you asked shows at once (motion.md: motion never
/// delays an action): a pause or a resume (KeptPauses), a model or an
/// effort (KeptPicks). From the answer on, the chat's row says the rest. An
/// earlier ask's answer leaves a later one, and a refusal is reported.
abstract class KeptAsks<T> extends Notifier<Map<ChatId, T>> {
  /// The latest ask of each chat's on its way, by its number.
  final _asks = <ChatId, int>{};
  var _made = 0;

  @override
  Map<ChatId, T> build() {
    _asks.clear();
    return {};
  }

  /// Keeps [value] for [chat] while [call], the ask, is on its way;
  /// [doing] says in a refusal's report what it was asking.
  @protected
  void ask(
    ChatId chat,
    T value,
    Future<void> Function() call, {
    required String doing,
  }) {
    final ask = _asks[chat] = ++_made;
    state = {...state, chat: value};
    void answered() {
      if (!ref.mounted || _asks[chat] != ask) return;
      _asks.remove(chat);
      state = {
        for (final MapEntry(:key, :value) in state.entries)
          if (key != chat) key: value,
      };
    }

    unawaited(
      call().then(
        (_) => answered(),
        onError: (Object error, StackTrace stack) {
          answered();
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'ruddr',
              context: ErrorDescription(doing),
            ),
          );
        },
      ),
    );
  }
}
