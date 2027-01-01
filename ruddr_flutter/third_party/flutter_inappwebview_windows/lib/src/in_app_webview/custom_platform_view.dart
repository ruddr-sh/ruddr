// Ruddr (S444): part of this file is lib/src/webview.dart and
// lib/src/cursor.dart of flutter-webview-windows, by Niklas Schulze
// (github.com/jnschulze/flutter-webview-windows at 288d1dc), carried by
// 0.6.0 without its notice. Its notice:
//
// BSD 3-Clause License
//
// Copyright (c) 2021 Niklas Schulze
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice, this
//    list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice,
//    this list of conditions and the following disclaimer in the documentation
//    and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its
//    contributors may be used to endorse or promote products derived from
//    this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import '_static_channel.dart';
import 'frames.dart';
import 'send_key.dart';
import 'wheel.dart';
import 'whole_pixels.dart';

const Map<String, SystemMouseCursor> _cursors = {
  'none': SystemMouseCursors.none,
  'basic': SystemMouseCursors.basic,
  'click': SystemMouseCursors.click,
  'forbidden': SystemMouseCursors.forbidden,
  'wait': SystemMouseCursors.wait,
  'progress': SystemMouseCursors.progress,
  'contextMenu': SystemMouseCursors.contextMenu,
  'help': SystemMouseCursors.help,
  'text': SystemMouseCursors.text,
  'verticalText': SystemMouseCursors.verticalText,
  'cell': SystemMouseCursors.cell,
  'precise': SystemMouseCursors.precise,
  'move': SystemMouseCursors.move,
  'grab': SystemMouseCursors.grab,
  'grabbing': SystemMouseCursors.grabbing,
  'noDrop': SystemMouseCursors.noDrop,
  'alias': SystemMouseCursors.alias,
  'copy': SystemMouseCursors.copy,
  'disappearing': SystemMouseCursors.disappearing,
  'allScroll': SystemMouseCursors.allScroll,
  'resizeLeftRight': SystemMouseCursors.resizeLeftRight,
  'resizeUpDown': SystemMouseCursors.resizeUpDown,
  'resizeUpLeftDownRight': SystemMouseCursors.resizeUpLeftDownRight,
  'resizeUpRightDownLeft': SystemMouseCursors.resizeUpRightDownLeft,
  'resizeUp': SystemMouseCursors.resizeUp,
  'resizeDown': SystemMouseCursors.resizeDown,
  'resizeLeft': SystemMouseCursors.resizeLeft,
  'resizeRight': SystemMouseCursors.resizeRight,
  'resizeUpLeft': SystemMouseCursors.resizeUpLeft,
  'resizeUpRight': SystemMouseCursors.resizeUpRight,
  'resizeDownLeft': SystemMouseCursors.resizeDownLeft,
  'resizeDownRight': SystemMouseCursors.resizeDownRight,
  'resizeColumn': SystemMouseCursors.resizeColumn,
  'resizeRow': SystemMouseCursors.resizeRow,
  'zoomIn': SystemMouseCursors.zoomIn,
  'zoomOut': SystemMouseCursors.zoomOut,
};

SystemMouseCursor _getCursorByName(String name) =>
    _cursors[name] ?? SystemMouseCursors.basic;

/// Pointer button type
// Order must match InAppWebViewPointerEventKind (see in_app_webview.h)
enum PointerButton { none, primary, secondary, tertiary }

/// Pointer Event kind
// Order must match InAppWebViewPointerEventKind (see in_app_webview.h)
enum InAppWebViewPointerEventKind { activate, down, enter, leave, up, update }

/// Attempts to translate a button constant such as [kPrimaryMouseButton]
/// to a [PointerButton]
PointerButton _getButton(int value) {
  switch (value) {
    case kPrimaryMouseButton:
      return PointerButton.primary;
    case kSecondaryMouseButton:
      return PointerButton.secondary;
    case kTertiaryButton:
      return PointerButton.tertiary;
    default:
      return PointerButton.none;
  }
}

const MethodChannel _pluginChannel = IN_APP_WEBVIEW_STATIC_CHANNEL;

class CustomFlutterViewControllerValue {
  const CustomFlutterViewControllerValue({
    required this.isInitialized,
  });

  final bool isInitialized;

  CustomFlutterViewControllerValue copyWith({
    bool? isInitialized,
  }) {
    return CustomFlutterViewControllerValue(
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }

  CustomFlutterViewControllerValue.uninitialized()
      : this(
          isInitialized: false,
        );
}

/// Controls a WebView and provides streams for various change events.
class CustomPlatformViewController
    extends ValueNotifier<CustomFlutterViewControllerValue> {
  Completer<void> _creatingCompleter = Completer<void>();
  int _textureId = 0;
  bool _isDisposed = false;

  Future<void> get ready => _creatingCompleter.future;

  late MethodChannel _methodChannel;
  late EventChannel _eventChannel;
  StreamSubscription? _eventStreamSubscription;

  /// Ruddr (A812): the platform view of each view kept alive between its
  /// builds, by its keeping's id: each build of one shows the texture as the
  /// last left it, and speaks to it at once.
  static final _kept = <String, CustomPlatformViewController>{};

  /// Ruddr (A812): its making, once a build of its view asked for it; null
  /// before, and again once it's refused.
  Future<void>? _making;

  /// Ruddr (A812): the texture's size, in pixels, once set, and where the
  /// view's own cursor stands.
  Size? _canvas;
  Offset? _cursorAt;

  final StreamController<SystemMouseCursor> _cursorStreamController =
      StreamController<SystemMouseCursor>.broadcast();

  /// A stream reflecting the current cursor style.
  Stream<SystemMouseCursor> get _cursor => _cursorStreamController.stream;

  CustomPlatformViewController()
      : super(CustomFlutterViewControllerValue.uninitialized());

  /// Ruddr (A812): the one of the view kept alive as [keepAliveId], for each of
  /// its builds, until the view is let go ([internalLetGo]); one of its own for
  /// a view that isn't kept, null.
  factory CustomPlatformViewController.of(String? keepAliveId) =>
      keepAliveId == null
          ? CustomPlatformViewController()
          : _kept[keepAliveId] ??= CustomPlatformViewController();

  /// Ruddr (A812): the view kept alive as [keepAliveId] is let go.
  static void internalLetGo(String keepAliveId) {
    final kept = _kept.remove(keepAliveId);
    if (kept != null) unawaited(kept.dispose());
  }

  /// Initializes the underlying platform view.
  Future<void> initialize(
      {Function(int id)? onPlatformViewCreated, dynamic arguments}) async {
    if (_isDisposed) {
      return;
    }
    // Ruddr (A812): built again, a kept view has all it needs, or what the
    // build before it asked for; refused to that one, it asks for itself.
    final before = _making;
    final making = before ?? (_making = _make(arguments));
    try {
      await making;
    } catch (_) {
      if (identical(_making, making)) _making = null;
      if (before == null) rethrow;
      return initialize(
          onPlatformViewCreated: onPlatformViewCreated, arguments: arguments);
    }
    onPlatformViewCreated?.call(_textureId);
  }

  Future<void> _make(dynamic arguments) async {
    _textureId = (await _pluginChannel.invokeMethod<int>(
        'createInAppWebView', arguments))!;

    _methodChannel =
        MethodChannel('com.pichillilorenzo/custom_platform_view_$_textureId');
    _eventChannel = EventChannel(
        'com.pichillilorenzo/custom_platform_view_${_textureId}_events');
    _eventStreamSubscription =
        _eventChannel.receiveBroadcastStream().listen((event) {
      final map = event as Map<dynamic, dynamic>;
      switch (map['type']) {
        case 'cursorChanged':
          _cursorStreamController.add(_getCursorByName(map['value']));
          break;
        // Ruddr (L177): a frame of the page landed.
        case 'frame':
          WebViewFrames.internalShown(_textureId);
          break;
        // Ruddr (L355): Ctrl+Enter, read from WebView2's own key event, in
        // a view that takes it.
        case 'sendKey':
          WebViewSendKey.internalPressed(_textureId);
          break;
      }
    });

    _methodChannel.setMethodCallHandler((call) {
      throw MissingPluginException('Unknown method ${call.method}');
    });

    value = value.copyWith(isInitialized: true);

    _creatingCompleter.complete();
  }

  @override
  Future<void> dispose() async {
    await _creatingCompleter.future;
    if (!_isDisposed) {
      _isDisposed = true;
      await _eventStreamSubscription?.cancel();
      // Ruddr (L177).
      WebViewFrames.internalForget(_textureId);
      await _pluginChannel.invokeMethod('dispose', {"id": _textureId});
    }
    super.dispose();
  }

  /// Limits the number of frames per second to the given value.
  Future<void> setFpsLimit([int? maxFps = 0]) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel.invokeMethod('setFpsLimit', maxFps);
  }

  /// Sends a Pointer (Touch) update
  Future<void> _setPointerUpdate(InAppWebViewPointerEventKind kind, int pointer,
      Offset position, double size, double pressure) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel.invokeMethod('setPointerUpdate',
        [pointer, kind.index, position.dx, position.dy, size, pressure]);
  }

  /// Moves the virtual cursor to [position].
  Future<void> _setCursorPos(Offset position) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    _cursorAt = position;
    return _methodChannel
        .invokeMethod('setCursorPos', [position.dx, position.dy]);
  }

  /// Ruddr (A812): has the virtual cursor stand at [position], where the
  /// pointer is as it presses or turns the wheel: a view that comes under a
  /// pointer at rest heard no move of it.
  void _cursorTo(Offset position) {
    if (position != _cursorAt) unawaited(_setCursorPos(position));
  }

  /// Indicates whether the specified [button] is currently down.
  Future<void> _setPointerButtonState(PointerButton button, bool isDown) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel.invokeMethod('setPointerButton',
        <String, dynamic>{'button': button.index, 'isDown': isDown});
  }

  /// Windows' lines a wheel's notch (Ruddr, L45).
  Future<int> _wheelScrollLines() async {
    await ready;
    if (_isDisposed) return 3;
    return await _methodChannel.invokeMethod<int>('getWheelScrollLines') ?? 3;
  }

  /// Sets the size of the texture each frame is copied into, 1:1 at its top
  /// left, in pixels (Ruddr, L45).
  Future<void> _setCanvasSize(int width, int height) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel.invokeMethod('setCanvasSize', [width, height]);
  }

  /// Scrolls by [delta] of the wheel's units, 120 a notch, what's [at], where
  /// the pointer was as it turned (Ruddr, L45: 0.6.0 took points, and sent six
  /// times as many units; A812: and turned what was under the pointer by then).
  Future<void> _setScrollDelta(Offset delta, {required Offset at}) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel
        .invokeMethod('setScrollDeltaAt', [delta.dx, delta.dy, at.dx, at.dy]);
  }

  /// Sets the surface size to the provided [size].
  Future<void> _setSize(Size size, double scaleFactor) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel
        .invokeMethod('setSize', [size.width, size.height, scaleFactor]);
  }

  /// Sets the surface size to the provided [size].
  Future<void> _setPosition(Offset position, double scaleFactor) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel
        .invokeMethod('setPosition', [position.dx, position.dy, scaleFactor]);
  }
}

class CustomPlatformView extends StatefulWidget {
  /// An optional scale factor. Defaults to the pixels a point where the view
  /// is ([MediaQuery.devicePixelRatioOf], so under a zoom too: Ruddr, L45),
  /// for rendering in native resolution.
  /// Setting this to 1.0 will disable high-DPI support.
  /// This should only be needed to mimic old behavior before high-DPI support
  /// was available.
  final double? scaleFactor;

  /// The [FilterQuality] used for scaling the texture's contents.
  /// Defaults to [FilterQuality.none] as this renders in native resolution
  /// unless specifying a [scaleFactor].
  final FilterQuality filterQuality;

  final dynamic creationParams;

  final Function(int id)? onPlatformViewCreated;

  const CustomPlatformView(
      {this.creationParams,
      this.onPlatformViewCreated,
      this.scaleFactor,
      this.filterQuality = FilterQuality.none});

  @override
  _CustomPlatformViewState createState() => _CustomPlatformViewState();
}

class _CustomPlatformViewState extends State<CustomPlatformView> {
  final GlobalKey _key = GlobalKey();
  final _downButtons = <int, PointerButton>{};

  PointerDeviceKind _pointerKind = PointerDeviceKind.unknown;

  MouseCursor _cursor = SystemMouseCursors.basic;

  // Ruddr (A812): the kept view's own, or this build's.
  late final _controller = CustomPlatformViewController.of(_keepAliveId);
  String? get _keepAliveId =>
      (widget.creationParams as Map?)?['keepAliveId'] as String?;
  final _focusNode = FocusNode();

  StreamSubscription? _cursorSubscription;

  /// Ruddr (L45): Windows' lines a notch, once asked, and the wheel's units not
  /// sent yet.
  Future<int>? _lines;
  Offset _wheelRest = Offset.zero;

  @override
  void initState() {
    super.initState();

    _controller.initialize(
        onPlatformViewCreated: (id) {
          widget.onPlatformViewCreated?.call(id);
          if (mounted) setState(() {});
        },
        arguments: widget.creationParams);

    // Report initial surface size and widget position
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportSurfaceSize();
      _reportWidgetPosition();
    });

    _cursorSubscription = _controller._cursor.listen((cursor) {
      setState(() {
        _cursor = cursor;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      focusNode: _focusNode,
      canRequestFocus: true,
      debugLabel: "flutter_inappwebview_windows_custom_platform_view",
      onFocusChange: (focused) {},
      child: SizedBox.expand(key: _key, child: _buildInner()),
    );
  }

  Widget _buildInner() {
    return NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (notification) {
          _reportSurfaceSize();
          _reportWidgetPosition();
          return true;
        },
        child: SizeChangedLayoutNotifier(
            child: _controller.value.isInitialized
                ? Listener(
                    onPointerHover: (ev) {
                      // ev.kind is for whatever reason not set to touch
                      // even on touch input
                      if (_pointerKind == PointerDeviceKind.touch) {
                        // Ignoring hover events on touch for now
                        return;
                      }
                      _controller._setCursorPos(ev.localPosition);
                    },
                    onPointerDown: (ev) {
                      _reportSurfaceSize();
                      _reportWidgetPosition();

                      // Ruddr (L246): a press asks Flutter for no focus.
                      // WebView2 takes Windows' focus with the click, and
                      // Flutter's focus parks as its window loses it; a
                      // request here, once the view had lost it so, had
                      // Flutter's window take Windows' focus back, and a
                      // second click in a page's field blurred it.

                      _pointerKind = ev.kind;
                      if (ev.kind == PointerDeviceKind.touch) {
                        _controller._setPointerUpdate(
                            InAppWebViewPointerEventKind.down,
                            ev.pointer,
                            ev.localPosition,
                            ev.size,
                            ev.pressure);
                        return;
                      }
                      final button = _getButton(ev.buttons);
                      _downButtons[ev.pointer] = button;
                      _controller._cursorTo(ev.localPosition);
                      _controller._setPointerButtonState(button, true);
                    },
                    onPointerUp: (ev) {
                      _pointerKind = ev.kind;
                      if (ev.kind == PointerDeviceKind.touch) {
                        _controller._setPointerUpdate(
                            InAppWebViewPointerEventKind.up,
                            ev.pointer,
                            ev.localPosition,
                            ev.size,
                            ev.pressure);
                        return;
                      }
                      final button = _downButtons.remove(ev.pointer);
                      if (button != null) {
                        _controller._setPointerButtonState(button, false);
                      }
                    },
                    onPointerCancel: (ev) {
                      _pointerKind = ev.kind;
                      final button = _downButtons.remove(ev.pointer);
                      if (button != null) {
                        _controller._setPointerButtonState(button, false);
                      }
                    },
                    onPointerMove: (ev) {
                      _pointerKind = ev.kind;
                      if (ev.kind == PointerDeviceKind.touch) {
                        _controller._setPointerUpdate(
                            InAppWebViewPointerEventKind.update,
                            ev.pointer,
                            ev.localPosition,
                            ev.size,
                            ev.pressure);
                      } else {
                        _controller._setCursorPos(ev.localPosition);
                      }
                    },
                    onPointerSignal: (signal) {
                      if (signal is PointerScrollEvent) {
                        _controller._cursorTo(signal.localPosition);
                        _scroll(signal.scrollDelta, at: signal.localPosition);
                      }
                    },
                    // Ruddr (L45): a touchpad's pans are left to the app,
                    // which scrolls the page by them as they come: as
                    // wheel units, WebView2 eases each one in, and the page
                    // trails the fingers.
                    child: MouseRegion(
                        cursor: _cursor, child: _texture(context)),
                  )
                : const SizedBox()));
  }

  /// The texture, drawn 1:1 from the view's top left at the size of the
  /// canvas each frame is copied into, and clipped to the view (Ruddr, L45):
  /// a frame never shows stretched to a size it wasn't drawn at, as the
  /// view resizes ahead of WebView2. From the screen's whole pixel nearest
  /// the view's top left (Ruddr, L65), so that wherever the view stands,
  /// beside a page's threads too, each of its pixels lands on one of the
  /// screen's.
  Widget _texture(BuildContext context) {
    final texture = Texture(
      textureId: _controller._textureId,
      filterQuality: widget.filterQuality,
    );
    final canvas = _controller._canvas;
    if (canvas == null) return texture;
    final ratio = _ratioOf(context);
    return ClipRect(
      child: OnWholePixels(
        ratio: View.of(context).devicePixelRatio,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: canvas.width / ratio,
          maxWidth: canvas.width / ratio,
          minHeight: canvas.height / ratio,
          maxHeight: canvas.height / ratio,
          child: texture,
        ),
      ),
    );
  }

  /// The pixels a point WebView2 draws the view at: where the view is, under
  /// any zoom over it (Ruddr, L45: 0.6.0 took the window's).
  double _ratioOf(BuildContext context) =>
      widget.scaleFactor ?? MediaQuery.devicePixelRatioOf(context);

  /// Scrolls what's [at] by a wheel's turn, [scrollDelta] as Flutter's embedder
  /// made it of the wheel's units, in those units again (Ruddr, L45).
  Future<void> _scroll(Offset scrollDelta, {required Offset at}) async {
    final ratio = View.of(context).devicePixelRatio;
    final lines = await (_lines ??= _controller._wheelScrollLines());
    if (!mounted) return;
    _wheelRest += wheelUnits(scrollDelta, ratio: ratio, lines: lines);
    final whole =
        Offset(_wheelRest.dx.roundToDouble(), _wheelRest.dy.roundToDouble());
    _wheelRest -= whole;
    if (whole != Offset.zero) {
      unawaited(_controller._setScrollDelta(whole, at: at));
    }
  }

  /// The canvas for a view [pixels] big: the largest screen's size, or the
  /// view's where it is larger, in whole blocks, so that it rarely changes.
  Size _canvasFor(BuildContext context, Size pixels) {
    var width = pixels.width;
    var height = pixels.height;
    for (final display in View.of(context).platformDispatcher.displays) {
      if (display.size.width > width) width = display.size.width;
      if (display.size.height > height) height = display.size.height;
    }
    double up(double a) => (a / 64).ceil() * 64.0;
    return Size(up(width), up(height));
  }

  void _reportSurfaceSize() async {
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      // Ruddr (L45): at the pixels a point where the view is, and with the
      // canvas its frames are copied into set first.
      final ratio = _ratioOf(context);
      final canvas = _canvasFor(context, box.size * ratio);
      await _controller.ready;
      if (!mounted) return;
      if (canvas != _controller._canvas) {
        await _controller._setCanvasSize(
            canvas.width.toInt(), canvas.height.toInt());
        if (!mounted) return;
        setState(() => _controller._canvas = canvas);
      }
      unawaited(_controller._setSize(box.size, ratio));
    }
  }

  void _reportWidgetPosition() async {
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      await _controller.ready;
      // Ruddr (A812): one that went says no place for the kept view's next.
      if (!mounted) return;
      final position = box.localToGlobal(Offset.zero);
      unawaited(_controller._setPosition(
          position, widget.scaleFactor ?? window.devicePixelRatio));
    }
  }

  @override
  void dispose() {
    super.dispose();
    _cursorSubscription?.cancel();
    // Ruddr (A812): a kept view's stands for its next build.
    if (_keepAliveId == null) _controller.dispose();
    _focusNode.dispose();
  }
}
