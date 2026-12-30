import 'dart:async';

import 'package:ruddr_server/src/chats/chat_finds.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/find_scan.dart'
    show FindPace, FindScan, FindScanStart;
import 'package:ruddr_server/src/transcripts/kept_look.dart'
    show KeptLook, KeptLookStart;
import 'package:ruddr_server/src/transcripts/kept_words.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../threads/support/thread_world.dart';
import '../../transcripts/support/fixtures.dart' show scratchFolder;
import 'chat_world.dart';
import 'compaction_world.dart' show claudeReply;

/// What was said in each chat of a [ChatWorld], kept apart, and the Find
/// through them, as `run` wires them (S836).
final class SaidWorld {
  SaidWorld._(this.chats, this.threads, this.kept, this.finds);

  final ChatWorld chats;
  final ThreadService? threads;
  final KeptWords kept;
  final ChatFinds finds;

  /// One over [chats], with their side [threads], its words kept in [folder],
  /// as a server started again has them, else in one of its own. How far they
  /// are is read once [keepsAll] or [keepsNone] says so. [look] and [scan] are
  /// how a Find starts each of its halves.
  static Future<SaidWorld> over(
    ChatWorld chats, {
    ThreadService? threads,
    String? folder,
    KeptLookStart look = KeptLook.start,
    FindScanStart scan = FindScan.start,
  }) async {
    final kept = KeptWords(
      folder: folder ?? '${(await scratchFolder()).path}/words',
      transcripts: chats.transcripts,
      threads: threads,
      rest: (_) async {},
      // Nothing is kept but as a scenario says ([keepsAll]).
      settles: const Duration(hours: 1),
    );
    addTearDown(kept.close);
    final finds = ChatFinds(
      transcripts: chats.transcripts,
      nameOf: (card) => threads?.nameOf(card),
      kept: kept,
      threads: threads,
      list: chats.list,
      // Each window told, so that how far it has looked is.
      pace: const FindPace(soon: Duration.zero, still: Duration.zero),
      look: look,
      scan: scan,
    );
    addTearDown(finds.close);
    return SaidWorld._(chats, threads, kept, finds);
  }

  /// One over [chats] whose Find hears its kept words last, once it has read
  /// back the one chat that has more than those.
  static Future<SaidWorld> keptLast(ThreadWorld chats) {
    final isRead = Completer<void>();
    return over(
      chats.chats,
      threads: chats.threads,
      scan: (ask, {required told, required failed}) => FindScan.start(
        ask,
        told: (said) {
          told(said);
          if (said.done) isRead.complete();
        },
        failed: failed,
      ),
      look: (ask, {required told, required over}) => KeptLook.start(
        ask,
        told: (found, through) =>
            isRead.future.then((_) => told(found, through)),
        over: (failed) => isRead.future.then((_) => over(failed)),
      ),
    );
  }

  /// One over [chats] whose Find hears what isn't kept yet last, once it's
  /// through its kept words.
  static Future<SaidWorld> keptFirst(ThreadWorld chats) {
    final isLooked = Completer<void>();
    return over(
      chats.chats,
      threads: chats.threads,
      look: (ask, {required told, required over}) => KeptLook.start(
        ask,
        told: told,
        over: (failed) {
          over(failed);
          isLooked.complete();
        },
      ),
      scan: (ask, {required told, required failed}) => FindScan.start(
        ask,
        told: (said) => isLooked.future.then((_) => told(said)),
        failed: (error) => isLooked.future.then((_) => failed(error)),
      ),
    );
  }

  /// Keeps what every chat holds now, as a server that has been up a while
  /// has, and follows them from then on (mechanics only).
  Future<void> keepsAll() async {
    await kept.start([
      for (final row in chats.list.rows) row.chatId,
    ], moves: chats.list.tailEvents.map((told) => told.chatId));
    await untilDone(kept.settled, 'what was said to be kept');
  }

  /// Keeps nothing yet, as the first start with Find, which finds no words
  /// kept (mechanics only).
  Future<void> keepsNone() => kept.start(const [], moves: const Stream.empty());

  /// All that a Find through every chat for [words] tells, until it ends.
  Future<List<ChatsFound>> toldOf(String words, {int? app}) => untilDone(
    finds.findSaid(words, app: app).toList(),
    'the search to end',
  );

  /// The chats a Find for [words] finds, each as it was told last, in the
  /// order they came.
  Future<List<ChatSaid>> found(String words) async =>
      foundIn(await toldOf(words));

  /// Each time [told] names a chat, as it came.
  static List<ChatSaid> namedIn(List<ChatsFound> told) => [
    for (final each in told) ...each.chats,
  ];

  static List<ChatSaid> foundIn(List<ChatsFound> told) {
    final found = <int, ChatSaid>{};
    for (final each in told) {
      for (final chat in each.chats) {
        found[chat.chatId] = chat;
      }
    }
    return [...found.values];
  }
}

/// A Claude chat of [world]'s, its session [name], whose agent said each of
/// [said], at its time, by its id (mechanics only).
Future<ThreadChat> chatSaying(
  ThreadWorld world,
  String name,
  List<(String id, String words, DateTime at)> said,
) async {
  final chat = await world.claudeChat(session: name);
  await world.write(chat, [
    for (final (id, words, at) in said) claudeReply(id, words, at, tokens: 9),
  ], read: () => world.latestIs(chat, said.last.$2));
  return chat;
}
