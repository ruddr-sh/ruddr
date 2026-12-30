import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';

/// A backend whose draft writes reach it once the test lets them through,
/// as a slow connection's do, and which keeps what reached it, drafts and
/// messages alike, in order.
class HeldDrafts extends FakeBackend {
  HeldDrafts({super.chats});

  final _gate = Completer<void>();

  /// What reached the server, in order: `draft` and the text written, or
  /// `send` and the message.
  final reached = <(String, String)>[];

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    await _gate.future;
    reached.add(('draft', text));
    return super.setDraft(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
  }

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) {
    reached.add(('send', text));
    return super.send(
      chat,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
  }

  /// Lets the draft writes through.
  void letThrough() => _gate.complete();
}

/// A backend the next draft write to which hangs, as one that went into a
/// connection that then drops can, until the test lets it land or loses it,
/// though the app hears no more of it once the server is back; those after it go
/// through.
class HangingDraft extends FakeBackend {
  HangingDraft({super.chats, super.drafts});

  /// Whether the write that hangs lands, once it's known.
  final _hangs = Completer<bool>();
  var _hung = false;

  /// Whether the write that hung landed.
  var landed = false;

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    Future<ChatDraft> lands() => super.setDraft(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
    if (_hung) return lands();
    _hung = true;
    return connections.apart(() async {
      if (!await _hangs.future) throw TimeoutException('no answer in 20 s');
      landed = true;
      return lands();
    });
  }

  /// The connection goes, and is back: the app hears the server, then its
  /// chats as they stand.
  Future<void> dropAndComeBack() async {
    loseServer(after: const Duration(seconds: 4));
    reachServer();
    await dropModels();
  }

  /// The write that hangs reaches it after all.
  void lands() => _hangs.complete(true);

  /// The write that hangs never reaches it.
  void isLost() => _hangs.complete(false);
}

/// A backend a picture reaches once the test lets it through, as one on a
/// slow connection does; the words beside it go at once.
class HeldPictures extends FakeBackend {
  HeldPictures({super.chats});

  final _gate = Completer<void>();

  @override
  Future<String?> putUpImage(YourImage image) async {
    await _gate.future;
    return super.putUpImage(image);
  }

  /// Lets the pictures through.
  void letThrough() => _gate.complete();
}

/// A backend whose draft writes fail while it is out of reach, as a
/// server's do while it restarts, and go through again once it is back.
class UnreachableDrafts extends FakeBackend {
  UnreachableDrafts({super.chats, super.drafts});

  /// Whether a draft write reaches it.
  var reachable = false;

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    if (!reachable) throw StateError('The server is out of reach.');
    return super.setDraft(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
  }
}

/// A backend whose messages reach it once the test lets them through, as a
/// slow connection's do, and which keeps what reached it, drafts and
/// messages alike, in order.
class HeldSends extends FakeBackend {
  HeldSends({super.chats, super.threads});

  final _gate = Completer<void>();

  /// What reached the server, in order: `draft` and the text written, or
  /// `send` and the message.
  final reached = <(String, String)>[];

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) {
    reached.add(('draft', text));
    return super.setDraft(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
  }

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async {
    await _gate.future;
    reached.add(('send', text));
    return super.send(
      chat,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
  }

  /// Lets the messages through.
  void letThrough() => _gate.complete();
}

/// A backend whose word of each draft it stores, to whoever watches the
/// chat's thread, stays on its way until the test brings it, as a slow
/// connection can hold it past the write's answer.
class LateDrafts extends FakeBackend {
  LateDrafts({super.chats});

  final _late = StreamController<(ChatId, ChatDraft)>.broadcast();

  @override
  Stream<ThreadChange> watchThread(ChatId chat) => Stream.multi((listener) {
    final early = super
        .watchThread(chat)
        .where((change) => change.draft == null)
        .listen(listener.add, onError: listener.addError);
    final late = _late.stream
        .where((brought) => brought.$1 == chat)
        .listen((brought) => listener.add(ThreadChange(draft: brought.$2)));
    listener.onCancel = () async {
      await early.cancel();
      await late.cancel();
    };
  });

  /// Brings [draft], word of a draft of [chat]'s that stayed on its way.
  void bring(ChatId chat, ChatDraft draft) => _late.add((chat, draft));
}
