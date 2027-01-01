import 'package:flutter/rendering.dart';
import 'package:ruddr_flutter/src/app.dart' show AppRoot, RuddrApp;
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/own_menu.dart' show HeldMenu;

/// Reads the type of every word of the app that a test's frames draw, and
/// fails the test on one the app gave no style ([MotionBinding.drawFrame]):
/// in a family the app has none of, or underlined twice, as MaterialApp
/// underlines, in yellow, text with no style over it (A447). `find.text` finds
/// such words as well as any, so a test that looks for them passes.
///
/// A widget a test shows alone, out of the app's root, has no type to take,
/// and none of its words count. Nor do those of the phone's own menu over
/// words you selected, which Flutter draws in the phone's font.
class DrawnType {
  /// The families the app sets its words in, as the tests load its fonts
  /// (loadAppFonts).
  static final families = <String>{};

  /// The words read, each a span that never changes: one drawn again at each
  /// frame is read once.
  static final _read = Expando<bool>();

  /// What the frame drew out of the app's type, and what's wrong with each.
  final _wrong = <String>{};

  /// Whether the test was told, which one frame's words are enough for.
  var _told = false;

  /// Reads the words [drawn] draws, when it draws any
  /// ([debugOnProfilePaint]).
  void read(RenderObject drawn) {
    final words = switch (drawn) {
      RenderParagraph(:final text) => text,
      RenderEditable(:final text?) => text,
      _ => null,
    };
    if (words == null || (_read[words] ?? false)) return;
    _read[words] = true;
    final wrong = <String>[];
    _readSpan(words, const TextStyle(), wrong);
    if (wrong.isNotEmpty && _inApp(drawn)) _wrong.addAll(wrong);
  }

  void _readSpan(InlineSpan span, TextStyle around, List<String> wrong) {
    if (span is! TextSpan) return;
    final style = around.merge(span.style);
    if (span.text case final words? when words.trim().isNotEmpty) {
      if (_wrongIn(style) case final how?) wrong.add('"$words" $how');
    }
    for (final each in span.children ?? const <InlineSpan>[]) {
      _readSpan(each, style, wrong);
    }
  }

  /// How [style] draws words as the app never does, or null.
  static String? _wrongIn(TextStyle style) {
    final line = style.decoration ?? TextDecoration.none;
    if (line != TextDecoration.none &&
        style.decorationStyle == TextDecorationStyle.double) {
      return 'underlined twice';
    }
    if (families.contains(style.fontFamily)) return null;
    return 'in ${style.fontFamily ?? 'no family'}';
  }

  /// Whether [drawn] is the app's, under its root, neither a test's own nor
  /// the phone's.
  static bool _inApp(RenderObject drawn) {
    var found = false;
    if (drawn.debugCreator case DebugCreator(:final element)) {
      element.visitAncestorElements((above) {
        if (above.widget is HeldMenu ||
            above.widget is AdaptiveTextSelectionToolbar) {
          return false;
        }
        found = above.widget is AppRoot || above.widget is RuddrApp;
        return !found;
      });
    }
    return found;
  }

  /// Fails the test, once, on what the frame drew out of the app's type.
  void tell() {
    if (_wrong.isEmpty || _told) return;
    _told = true;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          "Words drawn out of the app's type: ${_wrong.take(5).join(', ')}",
        ),
        library: "Ruddr's tests",
      ),
    );
  }
}
