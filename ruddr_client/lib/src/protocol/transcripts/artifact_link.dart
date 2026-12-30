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

/// An artifact of a chat (SPEC §11; S103), as its agent's record tells
/// it: published there, linked to it, or linked in its messages.
abstract class ArtifactLink
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ArtifactLink._({
    required this.url,
    this.title,
    required this.at,
    this.path,
    this.version,
    this.chatId,
  });

  factory ArtifactLink({
    required String url,
    String? title,
    required DateTime at,
    String? path,
    int? version,
    int? chatId,
  }) = _ArtifactLinkImpl;

  factory ArtifactLink.fromJson(Map<String, dynamic> jsonSerialization) {
    return ArtifactLink(
      url: jsonSerialization['url'] as String,
      title: jsonSerialization['title'] as String?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      path: jsonSerialization['path'] as String?,
      version: jsonSerialization['version'] as int?,
      chatId: jsonSerialization['chatId'] as int?,
    );
  }

  /// Its address, `https://claude.ai/artifact/<id>` or
  /// `https://claude.ai/code/artifact/<id>`.
  String url;

  /// Its title as last published or linked; null when none tells it.
  String? title;

  /// When it last went by.
  DateTime at;

  /// The file it was last published from, as the record names it.
  String? path;

  /// Its latest publish's number among its own, as `v3` counts it; null
  /// when none here tells it.
  int? version;

  /// The chat whose record tells it (S113): in a project's artifacts
  /// (`projects.watchArtifacts`), the chat each is listed under, an artifact
  /// two chats tell once in each; null from a server before it.
  int? chatId;

  /// Returns a shallow copy of this [ArtifactLink]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ArtifactLink copyWith({
    String? url,
    String? title,
    DateTime? at,
    String? path,
    int? version,
    int? chatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ArtifactLink',
      'url': url,
      if (title != null) 'title': title,
      'at': at.toJson(),
      if (path != null) 'path': path,
      if (version != null) 'version': version,
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ArtifactLink',
      'url': url,
      if (title != null) 'title': title,
      'at': at.toJson(),
      if (path != null) 'path': path,
      if (version != null) 'version': version,
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ArtifactLinkImpl extends ArtifactLink {
  _ArtifactLinkImpl({
    required String url,
    String? title,
    required DateTime at,
    String? path,
    int? version,
    int? chatId,
  }) : super._(
         url: url,
         title: title,
         at: at,
         path: path,
         version: version,
         chatId: chatId,
       );

  /// Returns a shallow copy of this [ArtifactLink]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ArtifactLink copyWith({
    String? url,
    Object? title = _Undefined,
    DateTime? at,
    Object? path = _Undefined,
    Object? version = _Undefined,
    Object? chatId = _Undefined,
  }) {
    return ArtifactLink(
      url: url ?? this.url,
      title: title is String? ? title : this.title,
      at: at ?? this.at,
      path: path is String? ? path : this.path,
      version: version is int? ? version : this.version,
      chatId: chatId is int? ? chatId : this.chatId,
    );
  }
}
