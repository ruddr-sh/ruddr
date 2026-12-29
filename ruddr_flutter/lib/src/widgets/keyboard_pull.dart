import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The system keyboard's inset while UIKit's interactive scroll moves it.
/// Outside that gesture, the view's normal keyboard inset is used.
class KeyboardPull extends StatefulWidget {
  const KeyboardPull({super.key, required this.child});

  final Widget child;

  static ValueNotifier<double?>? insetOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_KeyboardPullScope>()?.state._inset;

  static void arm(BuildContext context, FocusNode focus, Duration longPress) {
    context.getInheritedWidgetOfExactType<_KeyboardPullScope>()?.state._arm(
      focus,
      longPress,
    );
  }

  static void disarm(BuildContext context) {
    context.getInheritedWidgetOfExactType<_KeyboardPullScope>()?.state._send(
      'disarm',
    );
  }

  @override
  State<KeyboardPull> createState() => _KeyboardPullState();
}

class _KeyboardPullState extends State<KeyboardPull> {
  static const _channel = OptionalMethodChannel('ruddr/keyboard_pull');
  // A phone root can be mounted before the previous root is disposed.
  static _KeyboardPullState? _channelOwner;
  final _inset = ValueNotifier<double?>(null);
  late final _ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  FocusNode? _armed;
  FocusNode? _dragged;

  @override
  void initState() {
    super.initState();
    if (!_ios) return;
    _channelOwner = this;
    _channel.setMethodCallHandler(_fromUIKit);
    WidgetsBinding.instance.addPostFrameCallback((_) => _send('prepare'));
  }

  void _arm(FocusNode focus, Duration longPress) {
    _armed = focus;
    _send('arm', longPress.inMicroseconds / Duration.microsecondsPerSecond);
  }

  void _send(String method, [Object? arguments]) {
    if (mounted) unawaited(_channel.invokeMethod<void>(method, arguments));
  }

  Future<void> _fromUIKit(MethodCall call) async {
    switch (call.method) {
      case 'height':
        _dragged ??= _armed;
        _inset.value = (call.arguments as num).toDouble();
      case 'settled':
        final focus = _dragged ?? _armed;
        _dragged = null;
        _inset.value = null;
        if (call.arguments == true && focus?.hasPrimaryFocus == true) {
          focus!.unfocus();
        }
    }
  }

  @override
  void dispose() {
    if (identical(_channelOwner, this)) {
      _channelOwner = null;
      _channel.setMethodCallHandler(null);
    }
    _inset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ios
      ? _KeyboardPullScope(state: this, child: widget.child)
      : widget.child;
}

class _KeyboardPullScope extends InheritedWidget {
  const _KeyboardPullScope({required this.state, required super.child});

  final _KeyboardPullState state;

  @override
  bool updateShouldNotify(_KeyboardPullScope oldWidget) => false;
}
