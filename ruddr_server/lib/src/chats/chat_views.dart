import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../transcripts/turn_fill.dart';

/// The devices' largest views of a chat (A170): each connected device's,
/// as the app tells it opening `chats.watchModels`, for each chat's fill
/// to fill the largest of them (the owner, 2026-11-27: "the connected
/// devices in their largest supported width"). The view a fill fills is
/// made as a device connects, of the views of those connected then; one
/// that leaves changes nothing until the next connects, so that a device
/// whose stream drops and comes back fills nothing again. Kept across a
/// restart in the file at [path], for the fills the start's warming
/// builds.
final class ChatViews {
  ChatViews({this.path, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// Where the views are kept; in memory alone without one.
  final String? path;
  final void Function(String message) _log;

  /// The views of the devices connected now, by their stream's handle.
  final _connected = <Object, ChatView>{};

  /// The views the view a fill fills was made of, as the last device
  /// connected.
  var _views = const <ChatView>[];
  var _loaded = false;

  /// Each time the view a fill fills moved: one that needs more than it
  /// did, a taller one, longer lines or shorter pieces, or less, as the
  /// devices connected as one connected need less. Told as [heard] takes
  /// the view, so that the model its device opens for is filled for it.
  Stream<void> get moved => _moved.stream;
  final _moved = StreamController<void>.broadcast(sync: true);

  /// The view a fill fills: the largest of the views it was made of
  /// ([FillView.largest]); null before any device told its own.
  FillView? get view {
    _load();
    return FillView.largest(_views);
  }

  /// Takes [view], a device's as it connects: the view a fill fills is
  /// made again of the views of the devices connected now, kept, and told
  /// when it moved. Gives the handle [left] takes as the device leaves.
  Object heard(ChatView view) {
    _load();
    final was = this.view;
    final device = Object();
    _connected[device] = view;
    _views = List.unmodifiable(_connected.values);
    final now = this.view;
    // The view a fill fills, as it was: none moved.
    final kept =
        now != null && was != null && now.within(was) && was.within(now);
    if (!kept) {
      _keep();
      _moved.add(null);
    }
    return device;
  }

  /// The device whose handle [heard] gave left: the view a fill fills
  /// stays as it is until the next device connects.
  void left(Object device) => _connected.remove(device);

  void _load() {
    if (_loaded) return;
    _loaded = true;
    final path = this.path;
    if (path == null) return;
    try {
      final file = File(path);
      if (!file.existsSync()) return;
      final json = jsonDecode(file.readAsStringSync());
      if (json is! List<Object?>) return;
      _views = List.unmodifiable([
        for (final each in json)
          if (each is Map<String, Object?>) ChatView.fromJson(each),
      ]);
    } on Object catch (error) {
      _log('could not read the views kept: $error');
    }
  }

  void _keep() {
    final path = this.path;
    if (path == null) return;
    try {
      final written = File('$path.new')
        ..writeAsStringSync(
          jsonEncode([for (final view in _views) view.toJson()]),
          flush: true,
        );
      written.renameSync(path);
    } on Object catch (error) {
      _log('could not keep the views: $error');
    }
  }

  Future<void> close() => _moved.close();
}
