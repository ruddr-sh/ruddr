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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../transcripts/artifact_link.dart' as _isi5oqeu;
import '../transcripts/chat_link.dart' as _ic9kdfc2;

/// What a chat's Pages lists after its open pages (S103; live.md, The
/// chat's Pages): its artifacts, then every link that went by in it, each
/// once, the newest first, read from its agent's record.
abstract class ChatLinks
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ChatLinks._({
    required this.artifacts,
    required this.links,
  });

  factory ChatLinks({
    required List<_isi5oqeu.ArtifactLink> artifacts,
    required List<_ic9kdfc2.ChatLink> links,
  }) = _ChatLinksImpl;

  factory ChatLinks.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatLinks(
      artifacts: _i9eg9cwp.Protocol().deserialize<List<_isi5oqeu.ArtifactLink>>(
        jsonSerialization['artifacts'],
      ),
      links: _i9eg9cwp.Protocol().deserialize<List<_ic9kdfc2.ChatLink>>(
        jsonSerialization['links'],
      ),
    );
  }

  List<_isi5oqeu.ArtifactLink> artifacts;

  /// None you removed from Pages, until it goes by again.
  List<_ic9kdfc2.ChatLink> links;

  /// Returns a shallow copy of this [ChatLinks]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatLinks copyWith({
    List<_isi5oqeu.ArtifactLink>? artifacts,
    List<_ic9kdfc2.ChatLink>? links,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatLinks',
      'artifacts': artifacts.toJson(valueToJson: (v) => v.toJson()),
      'links': links.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatLinks',
      'artifacts': artifacts.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'links': links.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _ChatLinksImpl extends ChatLinks {
  _ChatLinksImpl({
    required List<_isi5oqeu.ArtifactLink> artifacts,
    required List<_ic9kdfc2.ChatLink> links,
  }) : super._(
         artifacts: artifacts,
         links: links,
       );

  /// Returns a shallow copy of this [ChatLinks]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatLinks copyWith({
    List<_isi5oqeu.ArtifactLink>? artifacts,
    List<_ic9kdfc2.ChatLink>? links,
  }) {
    return ChatLinks(
      artifacts:
          artifacts ?? this.artifacts.map((e0) => e0.copyWith()).toList(),
      links: links ?? this.links.map((e0) => e0.copyWith()).toList(),
    );
  }
}
