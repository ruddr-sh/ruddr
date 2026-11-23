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
import '../projects/artifacts_event_kind.dart' as _ifthxe0q;
import '../transcripts/artifact_link.dart' as _isi5oqeu;

/// What `projects.watchArtifacts` streams of a project's artifacts (S171;
/// SPEC §12.1): a snapshot of all of them first, as the server keeps them,
/// then each chat's whose change, as its record tells one or it joins the
/// project or leaves it.
abstract class ArtifactsEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ArtifactsEvent._({
    required this.kind,
    this.artifacts,
    this.chatId,
  });

  factory ArtifactsEvent({
    required _ifthxe0q.ArtifactsEventKind kind,
    List<_isi5oqeu.ArtifactLink>? artifacts,
    int? chatId,
  }) = _ArtifactsEventImpl;

  factory ArtifactsEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ArtifactsEvent(
      kind: _ifthxe0q.ArtifactsEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      artifacts: jsonSerialization['artifacts'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_isi5oqeu.ArtifactLink>>(
              jsonSerialization['artifacts'],
            ),
      chatId: jsonSerialization['chatId'] as int?,
    );
  }

  _ifthxe0q.ArtifactsEventKind kind;

  /// A snapshot's: every artifact of the project's chats, each naming its
  /// chat, the newest first. A change's: chat [chatId]'s, all of them as
  /// they are now in this project, none once it has none there.
  List<_isi5oqeu.ArtifactLink>? artifacts;

  /// A change's: the chat whose artifacts these are.
  int? chatId;

  /// Returns a shallow copy of this [ArtifactsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ArtifactsEvent copyWith({
    _ifthxe0q.ArtifactsEventKind? kind,
    List<_isi5oqeu.ArtifactLink>? artifacts =
        const _isc.$UndefinedList<_isi5oqeu.ArtifactLink>(),
    int? chatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ArtifactsEvent',
      'kind': kind.toJson(),
      if (artifacts != null)
        'artifacts': artifacts?.toJson(valueToJson: (v) => v.toJson()),
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ArtifactsEvent',
      'kind': kind.toJson(),
      if (artifacts != null)
        'artifacts': artifacts?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ArtifactsEventImpl extends ArtifactsEvent {
  _ArtifactsEventImpl({
    required _ifthxe0q.ArtifactsEventKind kind,
    List<_isi5oqeu.ArtifactLink>? artifacts,
    int? chatId,
  }) : super._(
         kind: kind,
         artifacts: artifacts,
         chatId: chatId,
       );

  /// Returns a shallow copy of this [ArtifactsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ArtifactsEvent copyWith({
    _ifthxe0q.ArtifactsEventKind? kind,
    List<_isi5oqeu.ArtifactLink>? artifacts =
        const _isc.$UndefinedList<_isi5oqeu.ArtifactLink>(),
    Object? chatId = _Undefined,
  }) {
    return ArtifactsEvent(
      kind: kind ?? this.kind,
      artifacts: artifacts is _isc.UndefinedSentinel
          ? this.artifacts?.map((e0) => e0.copyWith()).toList()
          : artifacts,
      chatId: chatId is int? ? chatId : this.chatId,
    );
  }
}
