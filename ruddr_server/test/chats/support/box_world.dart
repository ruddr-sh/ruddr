import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/chats/place_drafts.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:serverpod/serverpod.dart' show Constant;
import 'package:test/test.dart';

import '../../decisions/support/decision_world.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'chat_world.dart';

/// What you're writing in your boxes, as `run` wires it (S748), on a
/// [DecisionWorld] with its chats' threads, served to the app's calls.
/// Stopped after the test or group that started it.
final class BoxWorld {
  BoxWorld._(this.world, this.threads, this._now);

  /// Starts the services, their clock [now].
  static Future<BoxWorld> start(
    TestSessionBuilder sessionBuilder, {
    DateTime Function()? now,
  }) async {
    final world = await DecisionWorld.start(
      sessionBuilder,
      now: now,
      chatsNow: now,
      typesNotes: true,
    );
    final threads = ThreadService(
      directory: world.directory,
      withSession: world.chats.withSession,
      agents: world.chats.agents,
      transcripts: world.chats.transcripts,
      team: world.chats.team,
      list: world.chats.list,
      now: now,
    );
    await threads.start();
    addTearDown(threads.close);
    final boxes = BoxWorld._(world, threads, now);
    addTearDown(() => boxes.drafts.close());
    await boxes._begin();
    RuddrServices.agents = world.chats.agents;
    RuddrServices.threads = threads;
    RuddrServices.decisions = world.decisions;
    addTearDown(() {
      RuddrServices.agents = null;
      RuddrServices.threads = null;
      RuddrServices.decisions = null;
      RuddrServices.drafts = null;
    });
    return boxes;
  }

  final DecisionWorld world;
  final ThreadService threads;
  final DateTime Function()? _now;

  /// The drafts now: the latest [restart]'s.
  late PlaceDrafts drafts;

  Future<void> _begin() async {
    drafts = RuddrServices.drafts = PlaceDrafts(
      withSession: world.chats.withSession,
      agents: world.chats.agents,
      chatOfThread: threads.chatOf,
      issuePictures: world.reviews.issuePictures,
      images: world.images,
      now: _now,
    );
    await drafts.start();
  }

  /// Stops the drafts and starts them again on the same rows and pictures,
  /// as a restart of the server does.
  Future<void> restart() async {
    await drafts.close();
    await _begin();
  }

  /// Delete of a chat, as `run` wires it.
  ChatDeletes get deletes => ChatDeletes(
    agents: world.chats.agents,
    list: world.chats.list,
    threads: threads,
    decisions: world.decisions,
    drafts: drafts,
  );

  /// A device that watches your drafts, once its first event came.
  Future<BoxDevice> device() async {
    final device = BoxDevice._();
    final watching = drafts.watch().listen(device.told.add);
    addTearDown(watching.cancel);
    await until(() => device.told.isNotEmpty, what: 'your drafts');
    return device;
  }
}

/// Takes out every box's words, those a test before left among them: the
/// tests of a file share its rows, and another's question can have the number
/// of one of theirs.
Future<void> clearBoxes(TestSessionBuilder sessionBuilder) =>
    BoxDraft.db.deleteWhere(
      sessionBuilder.build(),
      where: (_) => Constant.bool(true),
    );

/// What a device was [told] of your drafts, in order.
final class BoxDevice {
  BoxDevice._();

  final told = <DraftsEvent>[];

  /// The boxes that held something as it began to watch.
  List<PlaceDraft> get first => told.first.drafts!;

  /// The box at [place] as it was last told: as it stood first, or since;
  /// null for one it was told nothing of.
  ChatDraft? boxAt(DraftPlace place) => [
    ...first,
    for (final event in told.skip(1)) event.draft!,
  ].where((box) => _sameBox(box.place, place)).lastOrNull?.draft;

  /// Waits for the box at [place] to be told as [reads] says it.
  Future<ChatDraft> tells(
    DraftPlace place,
    bool Function(ChatDraft draft) reads,
  ) async {
    await until(
      () => switch (boxAt(place)) {
        final draft? => reads(draft),
        null => false,
      },
      what: 'the ${place.kind.name}\'s box told',
    );
    return boxAt(place)!;
  }
}

bool _sameBox(DraftPlace a, DraftPlace b) =>
    a.kind == b.kind && a.id == b.id && a.key == b.key;

/// Your drafts over [chats], a world with no boxes of its own, served to the
/// app's calls (mechanics only). Stopped after the test or group that
/// started it.
Future<PlaceDrafts> boxesOver(ChatWorld chats) async {
  final drafts = PlaceDrafts(
    withSession: chats.withSession,
    agents: chats.agents,
    chatOfThread: (_) => null,
    issuePictures: () async => const {},
  );
  RuddrServices.drafts = drafts;
  addTearDown(() async {
    RuddrServices.drafts = null;
    await drafts.close();
  });
  await drafts.start();
  return drafts;
}

/// The words the box at [place] holds once every write asked of [drafts] is
/// stored, as a device that opens then is told them; null for none.
Future<String?> wordsIn(PlaceDrafts drafts, DraftPlace place) async {
  // The boxes' writes are stored one at a time: this one after them all.
  await drafts.set(
    appBox('the last write'),
    'Last.',
  );
  final told = await drafts.watch().first;
  return told.drafts!
      .where((box) => _sameBox(box.place, place))
      .firstOrNull
      ?.draft
      .text;
}

/// A decision's note, a page's, one of its replies, and the others, as the
/// app names their boxes.
DraftPlace decisionBox(int decisionId) =>
    DraftPlace(kind: DraftPlaceKind.decision, id: decisionId, key: '');

DraftPlace pageBox(int pageId, {String reply = ''}) =>
    DraftPlace(kind: DraftPlaceKind.page, id: pageId, key: reply);

DraftPlace threadBox(int threadId) =>
    DraftPlace(kind: DraftPlaceKind.thread, id: threadId, key: '');

DraftPlace newThreadBox(int chatId) =>
    DraftPlace(kind: DraftPlaceKind.chat, id: chatId, key: 'thread');

/// Any other of the app's boxes, by the [key] it gives it.
DraftPlace appBox(String key) =>
    DraftPlace(kind: DraftPlaceKind.app, id: 0, key: key);

DraftPlace newChatBox(String sendId) =>
    DraftPlace(kind: DraftPlaceKind.newChat, id: 0, key: sendId);

/// Your drafts' picture [id], named [name], as a message takes it: with no
/// bytes.
ChatImage heldImage(String id, String name) =>
    ChatImage(name: name, bytes: ByteData(0), id: id);
