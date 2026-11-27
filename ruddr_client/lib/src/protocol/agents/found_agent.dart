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
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/found_place.dart' as _i1gq2s0s;
import '../agents/found_via.dart' as _iihb73zz;
import '../agents/session_state.dart' as _iz4hbxke;

/// A session of yours, found where Claude and Codex keep them, that can
/// come in (S100; agents.md, A first start shows your running agents).
abstract class FoundAgent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FoundAgent._({
    required this.kind,
    required this.session,
    required this.folder,
    required this.via,
    this.title,
    required this.lastActivityAt,
    required this.state,
    this.place,
    this.placeName,
    this.where,
    required this.avatarSeed,
  });

  factory FoundAgent({
    required _i36msw6e.AgentKind kind,
    required String session,
    required String folder,
    required _iihb73zz.FoundVia via,
    String? title,
    required DateTime lastActivityAt,
    required _iz4hbxke.SessionState state,
    _i1gq2s0s.FoundPlace? place,
    String? placeName,
    _i1gq2s0s.FoundPlace? where,
    required String avatarSeed,
  }) = _FoundAgentImpl;

  factory FoundAgent.fromJson(Map<String, dynamic> jsonSerialization) {
    return FoundAgent(
      kind: _i36msw6e.AgentKind.fromJson((jsonSerialization['kind'] as String)),
      session: jsonSerialization['session'] as String,
      folder: jsonSerialization['folder'] as String,
      via: _iihb73zz.FoundVia.fromJson((jsonSerialization['via'] as String)),
      title: jsonSerialization['title'] as String?,
      lastActivityAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['lastActivityAt'],
      ),
      state: _iz4hbxke.SessionState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      place: jsonSerialization['place'] == null
          ? null
          : _i1gq2s0s.FoundPlace.fromJson(
              (jsonSerialization['place'] as String),
            ),
      placeName: jsonSerialization['placeName'] as String?,
      where: jsonSerialization['where'] == null
          ? null
          : _i1gq2s0s.FoundPlace.fromJson(
              (jsonSerialization['where'] as String),
            ),
      avatarSeed: jsonSerialization['avatarSeed'] as String,
    );
  }

  _i36msw6e.AgentKind kind;

  /// Claude's session id, or Codex's thread id.
  String session;

  /// The folder it ran in, where it resumes.
  String folder;

  /// How its folder stands to its repository's.
  _iihb73zz.FoundVia via;

  /// Its title: Claude's AI title, else its first message, on one line,
  /// at most 200 characters; null for none.
  String? title;

  /// When its transcript was last written.
  DateTime lastActivityAt;

  /// Whether it runs, and how: idle or busy for Claude, open for Codex.
  _iz4hbxke.SessionState state;

  /// Where it runs, read from its process; while it doesn't, Orca for one
  /// whose folder is in one of Orca's worktrees (S123), else null.
  _i1gq2s0s.FoundPlace? place;

  /// The place's own name: herdr's terminal's, Orca's worktree's.
  String? placeName;

  /// Where it runs, as [place] says it, named for any agent (S180): the
  /// agent's own desktop app is [FoundPlace.desktop], its agent the
  /// session's [kind], where [place] says codexDesktop.
  _i1gq2s0s.FoundPlace? where;

  /// The seed of its face, the same each time it's listed: its chat
  /// keeps it when it comes in with it (LaunchRequest.avatarSeed).
  String avatarSeed;

  /// Returns a shallow copy of this [FoundAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FoundAgent copyWith({
    _i36msw6e.AgentKind? kind,
    String? session,
    String? folder,
    _iihb73zz.FoundVia? via,
    String? title,
    DateTime? lastActivityAt,
    _iz4hbxke.SessionState? state,
    _i1gq2s0s.FoundPlace? place,
    String? placeName,
    _i1gq2s0s.FoundPlace? where,
    String? avatarSeed,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FoundAgent',
      'kind': kind.toJson(),
      'session': session,
      'folder': folder,
      'via': via.toJson(),
      if (title != null) 'title': title,
      'lastActivityAt': lastActivityAt.toJson(),
      'state': state.toJson(),
      if (place != null) 'place': place?.toJson(),
      if (placeName != null) 'placeName': placeName,
      if (where != null) 'where': where?.toJson(),
      'avatarSeed': avatarSeed,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FoundAgent',
      'kind': kind.toJson(),
      'session': session,
      'folder': folder,
      'via': via.toJson(),
      if (title != null) 'title': title,
      'lastActivityAt': lastActivityAt.toJson(),
      'state': state.toJson(),
      if (place != null) 'place': place?.toJson(),
      if (placeName != null) 'placeName': placeName,
      if (where != null) 'where': where?.toJson(),
      'avatarSeed': avatarSeed,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FoundAgentImpl extends FoundAgent {
  _FoundAgentImpl({
    required _i36msw6e.AgentKind kind,
    required String session,
    required String folder,
    required _iihb73zz.FoundVia via,
    String? title,
    required DateTime lastActivityAt,
    required _iz4hbxke.SessionState state,
    _i1gq2s0s.FoundPlace? place,
    String? placeName,
    _i1gq2s0s.FoundPlace? where,
    required String avatarSeed,
  }) : super._(
         kind: kind,
         session: session,
         folder: folder,
         via: via,
         title: title,
         lastActivityAt: lastActivityAt,
         state: state,
         place: place,
         placeName: placeName,
         where: where,
         avatarSeed: avatarSeed,
       );

  /// Returns a shallow copy of this [FoundAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FoundAgent copyWith({
    _i36msw6e.AgentKind? kind,
    String? session,
    String? folder,
    _iihb73zz.FoundVia? via,
    Object? title = _Undefined,
    DateTime? lastActivityAt,
    _iz4hbxke.SessionState? state,
    Object? place = _Undefined,
    Object? placeName = _Undefined,
    Object? where = _Undefined,
    String? avatarSeed,
  }) {
    return FoundAgent(
      kind: kind ?? this.kind,
      session: session ?? this.session,
      folder: folder ?? this.folder,
      via: via ?? this.via,
      title: title is String? ? title : this.title,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      state: state ?? this.state,
      place: place is _i1gq2s0s.FoundPlace? ? place : this.place,
      placeName: placeName is String? ? placeName : this.placeName,
      where: where is _i1gq2s0s.FoundPlace? ? where : this.where,
      avatarSeed: avatarSeed ?? this.avatarSeed,
    );
  }
}
