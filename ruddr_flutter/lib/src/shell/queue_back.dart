import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart';
import '../model/agents.dart' show AgentCan;
import '../model/chat.dart';
import '../model/chat_thread.dart' show ChatThreadId;
import '../model/goals.dart' show GoalLine;
import '../model/picture.dart';
import '../model/thread.dart';
import '../widgets/reported.dart';
import 'composer.dart' show ComposerDrafts, composerDraftsProvider;
import 'composer_images.dart' show keptImagesOf;
import 'goal_box.dart' show BoxAim, GoalAim, LoopAim, boxAimsProvider;
import 'mentions.dart' show mentionMarksProvider;
import 'menu_toast.dart' show menuToastProvider;
import 'new_chat.dart' show chatKeysProvider;
import 'open_chat.dart' show typeInProvider;
import 'thread_state.dart';

// Up takes back what you queued (shell.md, *Up takes the queue back*;
// chat.md, *A queued message comes back into the box*), from the frame you
// press it (A519): your words, which the window holds as its thread shows
// them, go in the box and leave the queue at once, while the server pulls
// them back out of the agent's own box. What it answers then stands: what
// the agent took first goes back to its thread, its words out of the box
// while they stand there as Up put them, and what the window didn't hold, as
// one another device queued just now, comes into the box after all. Edit under
// a message that wasn't sent takes it back the same way ([editNotSent]; S766).
//
// A box takes back what was queued from it alone, and the rest waits on (A703).
// A server from before S934 lacks the call for one box ([ServerLacks]), and
// gives its agent's whole queue: the rest of it comes into that box then, as
// the server answers, for its words are out of the queue.

/// Where you queued words: in [chat]'s composer, or in the box of its thread
/// [thread].
typedef QueuedIn = ({ChatId chat, ChatThreadId? thread});

/// Whether anything you queued in [from] waits in its agent's queue, for Up to
/// take back: with none, Up moves the caret, as it does.
bool waitsIn(WidgetRef ref, QueuedIn from) =>
    messagesOf(ref, from.chat, from.thread).inQueue.isNotEmpty;

/// Takes what you queued in [from] back into the box whose words [box] keys,
/// its own, as Up does in it: ahead of anything written or added since, as a
/// message that didn't go does, its words in the field, and its images as
/// chips again. From the frame of the press, but with an image the window
/// hasn't read, or from an agent known as one whose queue the server can't
/// pull ([AgentCan.queuePull]): then as the server answers.
///
/// Refused, as while a dialog is open, it stands in the queue again, and the
/// chat's toast says why. One whose answer was lost stays in the box until
/// the server, reached again, lists what waits in the queue. It never goes
/// again by itself, which would take what you queued since too. What comes
/// back lands in [box]'s words even once the box is gone, as you left the
/// chat before the server answered: the server has emptied the queue by
/// then.
Future<void> pullBackInto(WidgetRef ref, Object? box, QueuedIn from) =>
    _QueueBack.start(ref, box, from).answered;

/// A tap on the queued line, on the phone (navigation.md, *Doors, menus and
/// keys*, the phone): what you queued in [chat] comes back into its
/// composer to edit, or, from a reply queued in its thread [thread], into
/// that thread's box, as Up brings it into the box it's pressed in on the
/// desktop ([pullBackInto]), and that box takes the keys, the keyboard
/// rising, as the words come into it, there as it shows again if you left it
/// meanwhile.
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
    (chat: chat, thread: thread),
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
      final read = keptImagesOf(backend, InChat(chat), message.images);
      images = read is List<YourImage> ? read : await read;
    } catch (error, stack) {
      // It stays Not sent, its images with it.
      return reportError(error, stack, "while reading a message's images");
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
      return back._against([
        PulledMessage(
          id: message.id,
          text: message.text,
          images: message.images,
        ),
      ]);
    }, images: (ids) => keptImagesOf(backend, InChat(chat), ids));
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

/// A message you queued, or one Not sent that you edit, the thread that
/// shows it, and the images it carries, as the window holds them.
typedef _Queued = ({
  ThreadNotifier thread,
  YourMessage message,
  List<YourImage> images,
});

/// What came back, held against what the box was given at the press: those of
/// it the agent [taken] first; what came that the box doesn't hold yet, as
/// [more], null for none; and [all] that came, as the server orders it, null
/// where the box holds it so.
typedef _Came = ({
  List<_Queued> taken,
  PulledMessages? more,
  PulledMessages? all,
});

/// What Up takes back into one box, or Edit does, from the press until the
/// server says what came back ([pullBackInto], [editNotSent]).
class _QueueBack {
  _QueueBack._(this._drafts, this._box, this._before, {this.undone});

  /// Takes it back: what the window holds of it at once, and the rest as the
  /// server answers.
  factory _QueueBack.start(WidgetRef ref, Object? box, QueuedIn from) {
    // All it reads of [ref], before its widget can go.
    final drafts = ref.read(composerDraftsProvider.notifier);
    final backend = ref.read(backendProvider);
    final toast = ref.read(menuToastProvider.notifier);
    final (:chat, :thread) = from;
    final back = _QueueBack._(drafts, box, drafts.wordsIn(box));
    if (_queuedIn(ref, from) case final queued?) back._leaves(queued);
    back.answered = back._settles(
      () async {
        try {
          return back._against(await backend.pullQueueOf(chat, thread: thread));
        } on ServerLacks {
          return back._againstLines(await backend.pullQueue(chat));
        }
      },
      images: (ids) => keptImagesOf(backend, InChat(chat), ids),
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

  /// What waits in its agent's queue from [from], as the window holds it, the
  /// oldest first; null when it holds none, or not all it takes to put it in a
  /// box: an image it hasn't read, or an agent whose queue the server can't
  /// pull. Until the agents' list is read, as while Ruddr opens, each is taken
  /// for one it can, and what the server refuses queues again.
  static List<_Queued>? _queuedIn(WidgetRef ref, QueuedIn from) {
    final (:chat, :thread) = from;
    final agents = ref.read(agentsProvider).value;
    final kind = ref
        .read(chatsProvider)
        .value
        ?.where((each) => each.id == chat)
        .firstOrNull
        ?.kind;
    final can =
        agents == null ||
        kind != null && agents.of(kind).can.contains(AgentCan.queuePull);
    if (!can ||
        !ref.read(
          thread == null
              ? threadProvider(chat).exists
              : chatThreadItemsProvider((chat, thread)).exists,
        )) {
      return null;
    }
    final backend = ref.read(backendProvider);
    final messages = messagesOf(ref, chat, thread);
    final queued = <_Queued>[];
    for (final message in messages.inQueue) {
      final read = keptImagesOf(backend, InChat(chat), message.images);
      if (read is! List<YourImage>) {
        // The server's answer waits for them, and says what failed.
        read.ignore();
        return null;
      }
      queued.add((thread: messages, message: message, images: read));
    }
    return queued.isEmpty ? null : queued;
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

  /// What [each] stands as in its thread now, which the server may have put
  /// back since the press, as another box's words came out of the queue.
  static String _idOf(_Queued each) => each.thread.nowOf(each.message.id);

  /// Those of [ids] stand in the thread after all: their words leave the box,
  /// unless you wrote in it since.
  void _stands(Set<String> ids) {
    final left = [
      for (final each in _put)
        if (!ids.contains(_idOf(each))) each,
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
    final ids = {for (final one in each) _idOf(one)};
    for (final thread in {for (final one in each) one.thread}) {
      thread.standAgain(ids);
    }
    _stands(ids);
  }

  Future<void> _settles(
    Future<_Came> Function() pull, {
    required FutureOr<List<YourImage>> Function(List<String> ids) images,
    void Function(Refused refusal)? refused,
  }) async {
    try {
      await _came(await pull(), images);
    } on Refused catch (refusal) {
      _goesBack(_put);
      refused?.call(refusal);
    } catch (error, stack) {
      reportError(error, stack, 'while taking back what you sent');
    }
  }

  /// The server answered: what the agent took first goes back to its thread,
  /// and what the box doesn't hold comes into it, its images read with [read].
  Future<void> _came(
    _Came came,
    FutureOr<List<YourImage>> Function(List<String> ids) read,
  ) async {
    final (:taken, :more, :all) = came;
    if (taken.isNotEmpty) _goesBack(taken);
    if (all == null) return;
    final held = {
      for (final each in _put)
        for (final (at, id) in each.message.images.indexed) id: each.images[at],
    };
    final unread = [
      for (final id in all.images)
        if (!held.containsKey(id)) id,
    ];
    final images = Map.fromIterables(unread, await read(unread));
    if (_asPut) {
      // All of it, as the server orders it.
      _write(all.text, [
        for (final id in all.images) ?(held[id] ?? images[id]),
      ]);
    } else if (more != null) {
      _drafts.restore(
        _box,
        more.text,
        images: [for (final id in more.images) ?images[id]],
      );
    }
  }

  /// What stands in the box against [pulled], the messages that came back,
  /// each by its id, or by one it stood under before, where it was put back
  /// since the press and its thread hasn't heard so yet.
  _Came _against(List<PulledMessage> pulled) {
    // Where each the box holds stands among them, under 0 for one that isn't.
    final places = [
      for (final each in _put)
        pulled.indexWhere((came) => came.stoodAs(_idOf(each))),
    ];
    final more = [
      for (final (at, each) in pulled.indexed)
        if (!places.contains(at)) each,
    ];
    final asOrdered = listEquals(
      [
        for (final at in places)
          if (at >= 0) at,
      ],
      [for (var at = 0; at < pulled.length; at++) at],
    );
    return (
      taken: [
        for (final (at, each) in _put.indexed)
          if (places[at] < 0) each,
      ],
      more: more.isEmpty ? null : PulledMessages.of(more),
      all: asOrdered ? null : PulledMessages.of(pulled),
    );
  }

  /// What stands in the box against [pulled], the whole queue from a server
  /// before S934, null for none, which names no message: each is read by its
  /// lines, as that server gives the messages' words a line apart.
  _Came _againstLines(PulledMessages? pulled) {
    if (pulled == null) return (taken: _put, more: null, all: null);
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
    final more = rest.every((line) => line.trim().isEmpty) && images.isEmpty
        ? null
        : PulledMessages(text: rest.join('\n'), images: images);
    // Two sent at one time, in two threads, stand as the server orders them.
    final ordered =
        pulled.text ==
        [
          for (final each in _put)
            if (!waits.contains(each)) each.message.text,
        ].join('\n');
    return (
      taken: waits,
      more: more,
      all: more == null && ordered ? null : pulled,
    );
  }
}
