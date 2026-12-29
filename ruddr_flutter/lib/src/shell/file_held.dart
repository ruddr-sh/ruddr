import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'files_state.dart';

/// The code of the file at [at], [child], whose text stays as it is while you
/// press on it (A625): the lines you select, drag over or hold are those you
/// see, and none goes from under your finger. What its agent wrote meanwhile
/// shows as you let go, once what the press asked for has its lines.
class FileHeld extends ConsumerStatefulWidget {
  const FileHeld({super.key, required this.at, required this.child});

  final FilesAt at;
  final Widget child;

  @override
  ConsumerState<FileHeld> createState() => _FileHeldState();
}

class _FileHeldState extends ConsumerState<FileHeld> {
  /// The pointers down on it, and the file they hold.
  final _pressing = <int>{};
  FilesShowing? _holding;

  void _press(PointerDownEvent event) {
    if (!_pressing.add(event.pointer) || _holding != null) return;
    final shows = ref.read(filesShownProvider(widget.at).notifier)..holds();
    _holding = shows;
  }

  void _lift(PointerEvent event) {
    if (_pressing.remove(event.pointer) && _pressing.isEmpty) _letGo();
  }

  void _letGo() {
    final holding = _holding;
    _holding = null;
    if (holding != null) scheduleMicrotask(holding.letsGo);
  }

  @override
  void dispose() {
    _letGo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _press,
    onPointerUp: _lift,
    onPointerCancel: _lift,
    child: widget.child,
  );
}
