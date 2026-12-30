import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/as_told.dart';
import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/backend/phone_copy.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import 'android_notifications.dart';
import 'fake_api.dart';
import 'pair_with_pc.dart' show StillScanner;
import 'paired_runtime.dart';

// Your chats as a phone kept them (A619), for tests: a phone paired with its
// PC, what an earlier Ruddr left on it, and Ruddr opened there.

/// A phone paired with its PC by token-1, with a folder of its own for your
/// chats, gone after the test.
final class KeptPhone {
  KeptPhone() {
    addTearDown(() {
      for (final each in [folder, Directory('${folder.path}-pictures')]) {
        if (each.existsSync()) each.deleteSync(recursive: true);
      }
    });
  }

  final keep = MemoryTokens('token-1');

  /// The pictures it has, in a folder of their own.
  late final pictures = sealedPictures(
    Directory('${folder.path}-pictures')..createSync(),
  );

  /// Its notifications, once Ruddr opened on it.
  late FakeAndroidNotifications notifications;

  final folder = Directory.systemTemp.createTempSync('chats');

  /// Its copy, as the app of [build] reads and writes it.
  PhoneCopy copyBy(String build) =>
      PhoneCopy(folder: folder, build: build, keep: keep);

  /// Has it hold [lists] and [models], as Ruddr of [build] left them, the PC
  /// it was paired with by [token] having told them.
  Future<void> left({
    ListsAsTold lists = const ListsAsTold(),
    List<wire.ChatModelEvent> models = const [],
    String build = 'build-1',
    String token = 'token-1',
  }) async {
    final told = AsTold()..tells(lists);
    models.forEach(told.heard);
    final copy = copyBy(build)..keep(told, token: token, rows: lists.rows);
    await copy.written;
  }

  /// The names of the files it holds.
  Set<String> get files => {
    for (final file in folder.listSync()) file.uri.pathSegments.last,
  };
}

/// The chats' stream listing [chats], then each one's model, whole or as the
/// events it takes, as a PC tells them.
List<wire.ChatModelEvent> toldModels(List<wire.ChatModelEvent> chats) => [
  wire.ChatModelEvent(
    kind: wire.ChatModelEventKind.listed,
    chatIds: {
      for (final event in chats)
        if (event.model case final model?) model.chatId,
    }.toList(),
  ),
  ...chats,
];

/// Chat [chat]'s model as its PC tells it, holding its agent's messages
/// [says], marked [mark].
wire.ChatModelEvent modelSaying(
  int chat,
  List<String> says, {
  String? mark,
  wire.ChatDraft? draft,
}) => modelOf(
  chat,
  [
    for (final (index, words) in says.indexed)
      saidItem('$chat:$index', words, minute: index),
  ],
  mark: mark,
  draft: draft,
);

/// Chat [chat]'s model as its PC tells it, its turn [items], marked [mark].
wire.ChatModelEvent modelOf(
  int chat,
  List<wire.ChatItem> items, {
  String? mark,
  wire.ChatDraft? draft,
}) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.model,
  chatId: chat,
  mark: mark,
  model: wireModelOf(
    chat,
    turn: wire.ChatTurn(items: items),
  ).copyWith(draft: draft),
);

/// Your message [words] with [images], [minute] minutes past 15:00 UTC.
wire.ChatItem yourItem(
  String id,
  String words, {
  required List<String> images,
  required int minute,
}) => wire.ChatItem(
  id: id,
  kind: wire.ChatItemKind.userText,
  text: words,
  images: images,
  truncated: false,
  running: false,
  queued: false,
  at: DateTime.utc(2026, 11, 6, 15, minute),
);

/// An agent's message [words], [minute] minutes past 15:00 UTC.
wire.ChatItem saidItem(String id, String words, {required int minute}) =>
    wire.ChatItem(
      id: id,
      kind: wire.ChatItemKind.assistantText,
      text: words,
      truncated: false,
      running: false,
      queued: false,
      at: DateTime.utc(2026, 11, 6, 15, minute),
    );

/// Opens Ruddr of [build] on [phone], over the PC [api], through its own
/// launch, by a tap on the notification of [startedBy] where given, its root
/// starting from [kept] too: what its window has drawn with no time passed.
Future<PhoneRuntimes> openKept(
  WidgetTester tester,
  KeptPhone phone,
  FakeApi api, {
  String build = 'build-1',
  List<Override> kept = const [],
  CallItem? startedBy,
}) async {
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  phone.notifications = FakeAndroidNotifications(
    tester.binding.defaultBinaryMessenger,
    startedBy: startedBy == null
        ? null
        : payloadOf(startedBy, DateTime(2026, 11, 6, 14, 30)),
  );
  final runtimes = (await tester.runAsync(
    () => launchRoots(
      phone.keep,
      startsOn(api),
      kept: () async => kept,
      copy: phone.copyBy(build),
      pictures: phone.pictures,
    ),
  ))!;
  await showRoots(tester, runtimes, scanner: StillScanner());
  return runtimes;
}

/// A phone's pictures in [folder], sealed there under one key.
DevicePictures sealedPictures(Directory folder) =>
    DevicePictures(folder: folder, seal: () async => Seal(Uint8List(32)));
