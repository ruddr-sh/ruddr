import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/form_factor.dart';
import 'keyboard_pull.dart';
import 'over_keyboard.dart';

/// The reading area of a phone thread. A tap that its contents leave alone
/// puts away the keyboard. Message words do the same from their own tap so
/// that their mark and Copy still come up.
class ThreadKeyboard extends ConsumerWidget {
  const ThreadKeyboard({super.key, required this.child});

  final Widget child;

  /// Marks the shared message editor so a reading gesture never takes a
  /// keyboard belonging to another kind of field.
  static Widget composer({required Widget child}) =>
      _ComposerInput(child: child);

  /// Makes the surrounding selection available to a tap that the thread owns.
  static Widget readingSelection({
    required VoidCallback clear,
    required Widget child,
  }) => _ReadingSelection(clear: clear, child: child);

  /// The composer that is using the phone's raised keyboard, if one is up.
  static FocusNode? editing(BuildContext context) {
    final focus = FocusManager.instance.primaryFocus;
    final field = focus?.context;
    if (field == null ||
        field.getInheritedWidgetOfExactType<_ComposerInput>() == null ||
        View.of(context).viewInsets.bottom <= 0) {
      return null;
    }
    return focus;
  }

  /// Lowers the composer keyboard on a tap in the reading area. Returns
  /// whether the tap was used to lower it.
  static bool tappedWords(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ReadingArea>() != null &&
      _lower(context);

  static bool _lower(BuildContext context) {
    final focus = editing(context);
    if (focus == null) return false;
    context.getInheritedWidgetOfExactType<_ReadingSelection>()?.clear();
    focus.unfocus();
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(onPhoneProvider)) return child;
    return _ReadingArea(child: _DismissibleThread(child: child));
  }
}

class _ComposerInput extends InheritedWidget {
  const _ComposerInput({required super.child});

  @override
  bool updateShouldNotify(_ComposerInput oldWidget) => false;
}

class _ReadingArea extends InheritedWidget {
  const _ReadingArea({required super.child});

  @override
  bool updateShouldNotify(_ReadingArea oldWidget) => false;
}

class _ReadingSelection extends InheritedWidget {
  const _ReadingSelection({required this.clear, required super.child});

  final VoidCallback clear;

  @override
  bool updateShouldNotify(_ReadingSelection oldWidget) => false;
}

class _DismissibleThread extends StatefulWidget {
  const _DismissibleThread({required this.child});

  final Widget child;

  @override
  State<_DismissibleThread> createState() => _DismissibleThreadState();
}

class _DismissibleThreadState extends State<_DismissibleThread> {
  ({
    int pointer,
    Offset start,
    Duration at,
    double keyboardTop,
    FocusNode focus,
  })?
  _pull;
  bool? _downward;
  int? _iosPointer;

  void _begin(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch || _pull != null) return;
    final focus = ThreadKeyboard.editing(context);
    if (focus == null) return;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      if (_iosPointer == null) {
        _iosPointer = event.pointer;
        KeyboardPull.arm(context, focus, kLongPressTimeout);
      }
      return;
    }
    final view = View.of(context);
    final keyboardTop =
        (view.physicalSize.height - view.viewInsets.bottom) /
        view.devicePixelRatio;
    _pull = (
      pointer: event.pointer,
      start: event.position,
      at: event.timeStamp,
      keyboardTop: keyboardTop,
      focus: focus,
    );
    _downward = null;
  }

  void _move(PointerMoveEvent event) {
    final pull = _pull;
    if (pull == null || event.pointer != pull.pointer || _downward != null) {
      return;
    }
    final moved = event.position - pull.start;
    final slop = computeHitSlop(
      event.kind,
      MediaQuery.gestureSettingsOf(context),
    );
    if (moved.distance <= slop) return;
    _downward =
        moved.dy > moved.dx.abs() &&
        event.timeStamp - pull.at < kLongPressTimeout;
  }

  void _end(PointerEvent event) {
    if (_iosPointer == event.pointer) {
      _iosPointer = null;
      KeyboardPull.disarm(context);
    }
    final pull = _pull;
    if (pull == null || event.pointer != pull.pointer) return;
    _pull = null;
    if (event is PointerUpEvent &&
        _downward == true &&
        event.position.dy >= pull.keyboardTop &&
        pull.focus.hasPrimaryFocus) {
      pull.focus.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final onAndroid = defaultTargetPlatform == TargetPlatform.android;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _begin,
      onPointerMove: onAndroid ? _move : null,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        supportedDevices: const {PointerDeviceKind.touch},
        excludeFromSemantics: true,
        onTap: KeyboardUp.of(context)
            ? () => ThreadKeyboard._lower(context)
            : null,
        child: widget.child,
      ),
    );
  }
}
