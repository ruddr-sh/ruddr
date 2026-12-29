import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart' show AgentCan;
import '../model/chat.dart';
import '../model/chat_thread.dart' show ChatThreadId;
import '../model/goals.dart' show GoalLine;
import '../model/thread.dart';
import 'chat_threads.dart' show chatThreadsProvider;
import 'composer.dart' show ComposerDrafts, composerDraftsProvider;
import 'composer_images.dart' show keptImagesOf;
import 'goal_box.dart' show BoxAim, GoalAim, LoopAim, boxAimsProvider;
import 'mentions.dart' show mentionMarksProvider;
import 'menu_toast.dart' show menuToastProvider;
import 'message_images.dart' show chatImageBytesProvider;
import 'new_chat.dart' show chatKeysProvider;
import 'open_chat.dart' show typeInProvider;
import 'thread_state.dart';

// Up takes back what you queued (shell.md, *Up takes the queue back*;
// chat.md, *A queued message comes back into the box*), from the frame you
// press it (A519): your words, which the window holds as its threads show
// them, go in the box and leave the queue at once, while the server pulls
// them back out of the agent's own box. What it answers then stands: what
// the agent took first goes back to its thread, its words out of the box
// while they stand there as Up put them, and what the window didn't hold, as
// a reply in a thread not open, comes into the box after all. Edit under a
// message that wasn't sent takes it back the same way ([editNotSent]; S766).

/// Takes what you queued in [chat], its messages and its threads' replies,
/// back into the box whose words [box] keys, as Up does in it: ahead of
/// anything written or added since, as a message that didn't go does, its
/// words in the field, and its images as chips again. From the frame of the
/// press, but with an image the window hasn't read, or from an agent whose
/// queue the server can't pull ([AgentCan.queuePull]): then as the server
/// answers.
///
/// Refused, as while a dialog is open, it stands in the queue again, and the
/// chat's toast says why. One whose answer was lost stays in the box until
/// the server, reached again, lists what waits in the queue. It never goes
/// again by itself, which would take what you queued since too. What comes
/// back lands in [box]'s words even once the box is gone, as you left the
/// chat before the server answered: the server has emptied the queue by
/// then.
Future<void> pullBackInto(WidgetRef ref, Object? box, ChatId chat) =>
    _QueueBack.start(ref, box, chat).answered;

/// A tap on the queued line, on the phone (navigation.md, *Doors, menus and
/// keys*, the phone): what you queued in [chat] comes back into its
/// composer to edit, or, from a reply queued in its thread [thread], into
/// that thread's box, as Up brings it into the box it's pressed in on the
/// desktop ([pullBackInto]), and that box takes the keys, the keyboard
/// rising, as the words come into it, there as it shows again if you left it
/// meanwhile. What comes back is the agent's whole queue, as Up gives it:
/// the chat's messages and its threads' replies, whichever box takes them.
Future<void> editQueued(
  WidgetRef ref,
  ChatId chat, {
  ChatThreadId? thread,
}) async {
  // Read before the answer, which may come after the line went with its
  // chat.
  final typeIn = ref.read(typeInProvider.notifier);
  final back = _QueueBack.start(
    ref,
    boxOf(chat, thread, ref.read(chatKeysProvider)),
    chat,
  );
  if (!back.atOnce) await back.answered;
  typeIn.ask(chat, thread: thread);
}

/// Edit under [message], one of yours in [chat], or in its thread [thread],
/// that wasn't sent (A557): it comes back into the box it was written in,
/// ahead of what's there, its images as chips, what you picked in it your
/// picks again, and a goal or a loop set again, and that box takes the keys.
///
/// One the server keeps ([YourMessage.notSent]; S766) leaves the thread from
/// the frame of the press, once its images are read, while the server takes
/// it out. Its words stay in the box where another device took it back first,
/// into the same box, and where the server's answer is lost, until the
/// server, reached again, lists it in the thread still. Refused, as while it
/// goes again from another device, it stands in the thread as it was, its
/// words out of the box.
Future<void> editNotSent(
  WidgetRef ref,
  ChatId chat,
  YourMessage message, {
  ChatThreadId? thread,
}) async {
  // Read before its images, which may come after the line went with its
  // chat.
  final typeIn = ref.read(typeInProvider.notifier);
  final messages = messagesOf(ref, chat, thread);
  if (message.sending != null) {
    messages.cancelSend(message.id);
    return typeIn.ask(chat, thread: thread);
  }
  final backend = ref.read(backendProvider);
  final drafts = ref.read(composerDraftsProvider.notifier);
  final marks = ref.read(mentionMarksProvider);
  final aims = ref.read(boxAimsProvider.notifier);
  final box = boxOf(chat, thread, ref.read(chatKeysProvider));
  // The thread stays while its images come and the server answers, its view
  // gone or not.
  final letGo = messages.keeps();
  try {
    final List<YourImage> images;
    try {
      images =
          _readImagesOf(ref, chat, message) ??
          await keptImagesOf(backend, chat, message.images);
    } catch (error, stack) {
      // It stays Not sent, its images with it.
      return _failed(error, stack, "while reading a message's images");
    }
    // It may have gone meanwhile, by another device.
    if (messages.notSentOf(message.id) == null) return;
    marks.picked(message.chips);
    final aimed = aims.of(box);
    final aim = _aimOf(message.goal);
    if (aim != null) aims.set(box, aim);
    final back = _QueueBack._(
      drafts,
      box,
      drafts.wordsIn(box),
      undone: () => switch (aimed) {
        _ when aim == null => null,
        final before? => aims.set(box, before),
        null => aims.clear(box),
      },
    ).._leaves([(thread: messages, message: message, images: images)]);
    back.answered = back._settles(() async {
      try {
        await backend.cancel(chat, message.id);
      } on NoMessage {
        // Another device took it back first.
      }
      return PulledMessages(text: message.text, images: message.images);
    }, images: (ids) => keptImagesOf(backend, chat, ids));
    typeIn.ask(chat, thread: thread);
    await back.answered;
  } finally {
    letGo();
  }
}

/// What the box that wrote a message under [goal]'s line set as it sent it;
/// null for a message.
BoxAim? _aimOf(GoalLine? goal) => switch (goal) {
  GoalLine(loop: true, :final everySeconds) => LoopAim(everySeconds),
  GoalLine() => const GoalAim(),
  null => null,
};

/// The images [message], one of [chat]'s, carries, where the window has read
/// each; null where it hasn't.
List<YourImage>? _readImagesOf(
  WidgetRef ref,
  ChatId chat,
  YourMessage message,
) {
  final images = <YourImage>[];
  for (final id in message.images) {
    final read = chatImageBytesProvider((chat, id));
    final bytes = ref.read(read.exists) ? ref.read(read).value : null;
    if (bytes == null) return null;
    images.add(YourImage(name: imageNameOf(id), bytes: bytes));
  }
  return images;
}

void _failed(Object error, StackTrace stack, String doing) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );

/// A message you queued, or one Not sent that you edit, the thread that
/// shows it, and the images it carries, as the window holds them.
typedef _Queued = ({
  ThreadNotifier thread,
  YourMessage message,
  List<YourImage> images,
});

/// What Up takes back into one box, or Edit does, from the press until the
/// server says what came back ([pullBackInto], [editNotSent]).
class _QueueBack {
  _QueueBack._(this._drafts, this._box, this._before, {this.undone});

  /// Takes it back: what the window holds of it at once, and the rest as the
  /// server answers.
  factory _QueueBack.start(WidgetRef ref, Object? box, ChatId chat) {
    // All it reads of [ref], before its widget can go.
    final drafts = ref.read(composerDraftsProvider.notifier);
    final backend = ref.read(backendProvider);
    final toast = ref.read(menuToastProvider.notifier);
    final back = _QueueBack._(drafts, box, drafts.wordsIn(box));
    if (_queuedIn(ref, chat) case final queued?) back._leaves(queued);
    back.answered = back._settles(
      () => backend.pullQueue(chat),
      images: (ids) => keptImagesOf(backend, chat, ids),
      refused: (refusal) => toast.showRefused(chat, refusal),
    );
    return back;
  }

  final ComposerDrafts _drafts;
  final Object? _box;

  /// Undoes what the box took beside the words, once they all leave it.
  final VoidCallback? undone;

  /// What the box held as you pressed Up.
  final String _before;

  /// What the box held once Up's words stood in it, null while none do.
  String? _stood;

  /// What of the queue stands in the box, the oldest first.
  var _put = const <_Queued>[];

  /// Whether what you queued came back from the frame of the press.
  bool get atOnce => _stood != null;

  /// Ends once the server answered, or its answer was lost.
  late final Future<void> answered;

  /// What waits in [chat]'s agent's queue as the window holds it, the oldest
  /// first, its messages and the replies in its threads that show; null when
  /// it holds none, or not all it takes to put it in a box: an image it
  /// hasn't read, or an agent whose queue the server can't pull.
  static List<_Queued>? _queuedIn(WidgetRef ref, ChatId chat) {
    final kind = ref
        .read(chatsProvider)
        .value
        ?.where((each) => each.id == chat)
        .firstOrNull
        ?.kind;
    if (kind == null ||
        !ref.read(agentProvider(kind)).can.contains(AgentCan.queuePull)) {
      return null;
    }
    final threads = [
      if (ref.read(threadProvider(chat).exists))
        ref.read(threadProvider(chat).notifier),
      for (final thread in ref.read(chatThreadsProvider(chat)))
        if (ref.read(chatThreadItemsProvider((chat, thread.id)).exists))
          ref.read(chatThreadItemsProvider((chat, thread.id)).notifier),
    ];
    final queued = <_Queued>[];
    for (final thread in threads) {
      for (final message in thread.inQueue) {
        final images = _readImagesOf(ref, chat, message);
        if (images == null) return null;
        queued.add((thread: thread, message: message, images: images));
      }
    }
    if (queued.isEmpty) return null;
    // As they were sent, those of one time as their threads hold them.
    final order = [for (final (at, each) in queued.indexed) (at, each)]
      ..sort(
        (a, b) => switch (a.$2.message.at.compareTo(b.$2.message.at)) {
          0 => a.$1 - b.$1,
          final by => by,
        },
      );
    return [for (final (_, each) in order) each];
  }

  /// [queued] leaves the queue for the box.
  void _leaves(List<_Queued> queued) {
    for (final thread in {for (final each in queued) each.thread}) {
      thread.takesOut([
        for (final each in queued)
          if (each.thread == thread) each.message,
      ], stands: _stands);
    }
    _put = queued;
    _write([for (final each in queued) each.message.text].join('\n'), [
      for (final each in queued) ...each.images,
    ]);
  }

  /// Puts [text] and its [images] in the box as Up brings them, ahead of
  /// what it held as you pressed it.
  void _write(String text, List<YourImage> images) {
    _drafts
      ..write(_box, _before)
      ..restore(_box, text, images: images);
    _stood = _drafts.wordsIn(_box);
  }

  /// Whether the box holds what Up put in it, as it put it: nothing you
  /// wrote since, and not sent.
  bool get _asPut => _stood != null && _drafts.wordsIn(_box) == _stood;

  /// Those of [ids] stand in the thread after all: their words leave the box,
  /// unless you wrote in it since.
  void _stands(Set<String> ids) {
    final left = [
      for (final each in _put)
        if (!ids.contains(each.message.id)) each,
    ];
    if (left.length == _put.length) return;
    final asPut = _asPut;
    _put = left;
    if (!asPut) return;
    if (left.isEmpty) undone?.call();
    _write([for (final each in left) each.message.text].join('\n'), [
      for (final each in left) ...each.images,
    ]);
  }

  /// [each] of what the box holds goes back to its thread's queue.
  void _goesBack(List<_Queued> each) {
    final ids = {for (final one in each) one.message.id};
    for (final thread in {for (final one in each) one.thread}) {
      thread.standAgain(ids);
    }
    _stands(ids);
  }

  Future<void> _settles(
    Future<PulledMessages?> Function() pull, {
    required Future<List<YourImage>> Function(List<String> ids) images,
    void Function(Refused refusal)? refused,
  }) async {
    try {
      await _came(await pull(), images);
    } on Refused catch (refusal) {
      _goesBack(_put);
      refused?.call(refusal);
    } catch (error, stack) {
      _failed(error, stack, 'while taking back what you sent');
    }
  }

  /// The server says [pulled] came back, none for null: what of the box
  /// isn't in it the agent took first, and what of it isn't in the box comes
  /// into it, its images read with [read].
  Future<void> _came(
    PulledMessages? pulled,
    Future<List<YourImage>> Function(List<String> ids) read,
  ) async {
    final (:taken, :more) = _against(pulled);
    if (taken.isNotEmpty) _goesBack(taken);
    if (pulled == null) return;
    // Two sent at one time, in two threads, stand as the server orders them.
    final ordered =
        pulled.text == [for (final each in _put) each.message.text].join('\n');
    if (more == null && ordered) return;
    final held = {
      for (final each in _put)
        for (final (at, id) in each.message.images.indexed) id: each.images[at],
    };
    final unread = [
      for (final id in pulled.images)
        if (!held.containsKey(id)) id,
    ];
    final came = Map.fromIterables(unread, await read(unread));
    if (_asPut) {
      // All of it, as the server orders it.
      _write(pulled.text, [
        for (final id in pulled.images) ?(held[id] ?? came[id]),
      ]);
    } else if (more != null) {
      _drafts.restore(
        _box,
        more.text,
        images: [for (final id in more.images) ?came[id]],
      );
    }
  }

  /// What stands in the box against [pulled], what came back: those of it the
  /// agent [taken] first, which aren't in it, each read by its lines, as a
  /// pull gives the messages' words a line apart; and what of it is [more]
  /// than the box holds, null for none.
  ({List<_Queued> taken, PulledMessages? more}) _against(
    PulledMessages? pulled,
  ) {
    if (pulled == null) return (taken: _put, more: null);
    final waits = [..._put];
    final lines = pulled.text.split('\n');
    final rest = <String>[];
    for (var at = 0; at < lines.length;) {
      List<String> linesOf(_Queued each) => each.message.text.split('\n');
      final found = waits
          .where(
            (each) => listEquals(
              linesOf(each),
              lines.skip(at).take(linesOf(each).length).toList(),
            ),
          )
          .fold<_Queued?>(
            null,
            (longest, each) =>
                longest == null ||
                    linesOf(each).length > linesOf(longest).length
                ? each
                : longest,
          );
      if (found == null) {
        rest.add(lines[at++]);
        continue;
      }
      waits.remove(found);
      at += linesOf(found).length;
    }
    final known = {
      for (final each in _put)
        if (!waits.contains(each)) ...each.message.images,
    };
    final images = [
      for (final id in pulled.images)
        if (!known.contains(id)) id,
    ];
    return (
      taken: waits,
      more: rest.every((line) => line.trim().isEmpty) && images.isEmpty
          ? null
          : PulledMessages(text: rest.join('\n'), images: images),
    );
  }
}
