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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../chats/chat_issue.dart' as _ififuv1s;
import '../chats/chat_pull.dart' as _imn51zll;

/// What a chat is on, on GitHub (S1027; review.md, *What a chat is on*): its
/// pull requests and its issues, as its Code door and its own Work show them,
/// each thing once, whichever ways it's on it. Whole each time any of it moves;
/// both lists are empty for a chat on nothing.
abstract class ChatOn
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatOn._({
    required this.pulls,
    required this.issues,
  });

  factory ChatOn({
    required List<_imn51zll.ChatPull> pulls,
    required List<_ififuv1s.ChatIssue> issues,
  }) = _ChatOnImpl;

  factory ChatOn.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatOn(
      pulls: _iiuo4gst.Protocol().deserialize<List<_imn51zll.ChatPull>>(
        jsonSerialization['pulls'],
      ),
      issues: _iiuo4gst.Protocol().deserialize<List<_ififuv1s.ChatIssue>>(
        jsonSerialization['issues'],
      ),
    );
  }

  /// The one it came to last first.
  List<_imn51zll.ChatPull> pulls;

  /// The issues none of [pulls] closes, the one it came to last first.
  List<_ififuv1s.ChatIssue> issues;

  /// Returns a shallow copy of this [ChatOn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatOn copyWith({
    List<_imn51zll.ChatPull>? pulls,
    List<_ififuv1s.ChatIssue>? issues,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatOn',
      'pulls': pulls.toJson(valueToJson: (v) => v.toJson()),
      'issues': issues.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatOn',
      'pulls': pulls.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'issues': issues.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatOnImpl extends ChatOn {
  _ChatOnImpl({
    required List<_imn51zll.ChatPull> pulls,
    required List<_ififuv1s.ChatIssue> issues,
  }) : super._(
         pulls: pulls,
         issues: issues,
       );

  /// Returns a shallow copy of this [ChatOn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatOn copyWith({
    List<_imn51zll.ChatPull>? pulls,
    List<_ififuv1s.ChatIssue>? issues,
  }) {
    return ChatOn(
      pulls: pulls ?? this.pulls.map((e0) => e0.copyWith()).toList(),
      issues: issues ?? this.issues.map((e0) => e0.copyWith()).toList(),
    );
  }
}
