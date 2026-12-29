import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../tells_in_order.dart';
import '../transcripts/turn_fill.dart';

/// The devices' largest views of a chat (A170): each kind of device's, as
/// the app tells it opening `chats.watchModels`, for each chat's fill to
/// fill the largest of them (the owner, 2026-11-27: "the connected devices
/// in their largest supported width"). The view a fill fills is made as a
/// device connects, of the views of those connected then and, for each
/// kind ([ChatView.form]) none of them is, of the last that connected
/// (S614): a phone that leaves and comes back finds the chats filled for
/// it, whichever desktop connected meanwhile. Kept across a restart in the
/// file at [path], for the fills the start's warming builds.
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

  /// What the file at [path] holds, as last read or written; null before
  /// either, or once a write failed.
  String? _written;

  /// Whether every app was unpaired since a device last connected
  /// ([unpaired]): no view from before is kept.
  var _unpaired = false;

  /// Each time the view a fill fills moved: one that needs more than it
  /// did, a taller one, longer lines or shorter pieces, or less, as the
  /// devices connected as one connected need less. Told as [heard] takes
  /// the view, so that the model its device opens for is filled for it.
  Stream<void> get moved => _moved.stream;
  final _moved = TellsInOrder<void>();

  /// The view a fill fills: the largest of the views it was made of
  /// ([FillView.largest]); null before any device told its own.
  FillView? get view {
    _load();
    return FillView.largest(_views);
  }

  /// Takes [view], a device's as it connects: the view a fill fills is
  /// made again of the views of the devices connected now and the last of
  /// each kind away, kept, and told when it moved. Gives the handle [left]
  /// takes as the device leaves.
  Object heard(ChatView view) {
    _load();
    final was = this.view;
    final device = Object();
    _connected[device] = view;
    final kinds = {for (final view in _connected.values) view.form};
    _views = List.unmodifiable([
      ..._connected.values,
      if (!_unpaired)
        for (final view in _views)
          if (!kinds.contains(view.form)) view,
    ]);
    _unpaired = false;
    // Kept as they are now, whether the largest moved or not: the next
    // start's is made of them.
    _keep(_views);
    final now = this.view;
    // The view a fill fills, as it was: none moved.
    final same =
        now != null && was != null && now.within(was) && was.within(now);
    if (!same) _moved.add(null);
    return device;
  }

  /// The device whose handle [heard] gave left: the view a fill fills
  /// stays as it is until the next device connects.
  void left(Object device) => _connected.remove(device);

  /// Every app was unpaired (Pairing.unpaired), which ends the stream of
  /// each device connected too: none of their views is kept, across a
  /// restart either. The view a fill fills stays as it is until the next
  /// device connects, once it paired again, and is made of its view and
  /// those that connect after it.
  void unpaired() {
    _load();
    _connected.clear();
    _unpaired = true;
    _keep(const []);
  }

  void _load() {
    if (_loaded) return;
    _loaded = true;
    final path = this.path;
    if (path == null) return;
    try {
      final file = File(path);
      if (!file.existsSync()) return;
      final text = file.readAsStringSync();
      final json = jsonDecode(text);
      if (json is! List<Object?>) return;
      _written = text;
      _views = List.unmodifiable([
        for (final each in json)
          if (each is Map<String, Object?>) ChatView.fromJson(each),
      ]);
    } on Object catch (error) {
      _log('could not read the views kept: $error');
    }
  }

  /// Keeps [views] in the file at [path], written only as they differ from
  /// those it holds.
  void _keep(List<ChatView> views) {
    final path = this.path;
    if (path == null) return;
    final text = jsonEncode([for (final view in views) view.toJson()]);
    if (text == _written) return;
    try {
      File('$path.new')
        ..writeAsStringSync(text, flush: true)
        ..renameSync(path);
      _written = text;
    } on Object catch (error) {
      _written = null;
      DiskWrites.heard(error);
      _log('could not keep the views: $error');
    }
  }

  Future<void> close() => _moved.close();
}
