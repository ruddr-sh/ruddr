/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// A device's largest view of a chat (A170): what fills the first view
/// of its chat panel at its largest supported width, which the app tells
/// as it opens `chats.watchModels`, for the server to keep each chat's
/// history above its turn as far as it fills it. The server can't lay
/// the thread out: these are the app's own measures, from which it
/// estimates each piece's height.
abstract class ChatView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatView._({
    required this.form,
    required this.height,
    required this.textWidth,
    required this.lineHeight,
    required this.glyphWidth,
    required this.bubbleExtra,
    required this.rowHeight,
    required this.cardHeight,
  });

  factory ChatView({
    required String form,
    required double height,
    required double textWidth,
    required double lineHeight,
    required double glyphWidth,
    required double bubbleExtra,
    required double rowHeight,
    required double cardHeight,
  }) = _ChatViewImpl;

  factory ChatView.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatView(
      form: jsonSerialization['form'] as String,
      height: (jsonSerialization['height'] as num).toDouble(),
      textWidth: (jsonSerialization['textWidth'] as num).toDouble(),
      lineHeight: (jsonSerialization['lineHeight'] as num).toDouble(),
      glyphWidth: (jsonSerialization['glyphWidth'] as num).toDouble(),
      bubbleExtra: (jsonSerialization['bubbleExtra'] as num).toDouble(),
      rowHeight: (jsonSerialization['rowHeight'] as num).toDouble(),
      cardHeight: (jsonSerialization['cardHeight'] as num).toDouble(),
    );
  }

  /// The device's form, `desktop` or `phone`: the server keeps each
  /// form's last view, across a restart.
  String form;

  /// The thread's height, its view at its tallest, in logical pixels.
  double height;

  /// The width a bubble's text wraps at, with the chat column at its
  /// widest.
  double textWidth;

  /// A line of a bubble's text.
  double lineHeight;

  /// A glyph of a bubble's text, on average.
  double glyphWidth;

  /// What a bubble adds to its lines: its padding, and the gap under it.
  double bubbleExtra;

  /// A run of lines, folded, or a line that stands alone, with its gap.
  double rowHeight;

  /// A decision's or a page's card, with its gap.
  double cardHeight;

  /// Returns a shallow copy of this [ChatView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatView copyWith({
    String? form,
    double? height,
    double? textWidth,
    double? lineHeight,
    double? glyphWidth,
    double? bubbleExtra,
    double? rowHeight,
    double? cardHeight,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatView',
      'form': form,
      'height': height,
      'textWidth': textWidth,
      'lineHeight': lineHeight,
      'glyphWidth': glyphWidth,
      'bubbleExtra': bubbleExtra,
      'rowHeight': rowHeight,
      'cardHeight': cardHeight,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatView',
      'form': form,
      'height': height,
      'textWidth': textWidth,
      'lineHeight': lineHeight,
      'glyphWidth': glyphWidth,
      'bubbleExtra': bubbleExtra,
      'rowHeight': rowHeight,
      'cardHeight': cardHeight,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatViewImpl extends ChatView {
  _ChatViewImpl({
    required String form,
    required double height,
    required double textWidth,
    required double lineHeight,
    required double glyphWidth,
    required double bubbleExtra,
    required double rowHeight,
    required double cardHeight,
  }) : super._(
         form: form,
         height: height,
         textWidth: textWidth,
         lineHeight: lineHeight,
         glyphWidth: glyphWidth,
         bubbleExtra: bubbleExtra,
         rowHeight: rowHeight,
         cardHeight: cardHeight,
       );

  /// Returns a shallow copy of this [ChatView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatView copyWith({
    String? form,
    double? height,
    double? textWidth,
    double? lineHeight,
    double? glyphWidth,
    double? bubbleExtra,
    double? rowHeight,
    double? cardHeight,
  }) {
    return ChatView(
      form: form ?? this.form,
      height: height ?? this.height,
      textWidth: textWidth ?? this.textWidth,
      lineHeight: lineHeight ?? this.lineHeight,
      glyphWidth: glyphWidth ?? this.glyphWidth,
      bubbleExtra: bubbleExtra ?? this.bubbleExtra,
      rowHeight: rowHeight ?? this.rowHeight,
      cardHeight: cardHeight ?? this.cardHeight,
    );
  }
}
