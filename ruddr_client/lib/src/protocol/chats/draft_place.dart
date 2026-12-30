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
import '../chats/draft_place_kind.dart' as _i3u17hti;

/// Where a box you write in stands (S748): what its draft is kept by, the
/// same on each of your devices.
abstract class DraftPlace
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DraftPlace._({
    required this.id,
    required this.kind,
    required this.key,
    this.draft,
  });

  factory DraftPlace({
    required int id,
    required _i3u17hti.DraftPlaceKind kind,
    required String key,
    int? draft,
  }) = _DraftPlaceImpl;

  factory DraftPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return DraftPlace(
      id: jsonSerialization['id'] as int,
      kind: _i3u17hti.DraftPlaceKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      key: jsonSerialization['key'] as String,
      draft: jsonSerialization['draft'] as int?,
    );
  }

  _i3u17hti.DraftPlaceKind kind;

  /// The decision's, the page's, the thread's, the chat's or the project's
  /// id; 0 where the kind has none.
  int id;

  /// Which of its boxes, by the name the app gives it, as a page's note's
  /// id for the reply written in it, or `thread` for a chat's new thread;
  /// empty for its first, as a decision's note; at most 1,000 characters. A
  /// new chat's is the id the app launches it with.
  String key;

  /// Which of its drafts a message from it takes with it, by its number, as the
  /// device that sent it knew the box (S832): one written since on another
  /// device stays. Null from an app before that, whose message takes the draft
  /// that stands as it comes, and where nothing is sent.
  int? draft;

  /// Returns a shallow copy of this [DraftPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DraftPlace copyWith({
    int? id,
    _i3u17hti.DraftPlaceKind? kind,
    String? key,
    int? draft,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DraftPlace',
      'id': id,
      'kind': kind.toJson(),
      'key': key,
      if (draft != null) 'draft': draft,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DraftPlace',
      'id': id,
      'kind': kind.toJson(),
      'key': key,
      if (draft != null) 'draft': draft,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DraftPlaceImpl extends DraftPlace {
  _DraftPlaceImpl({
    required int id,
    required _i3u17hti.DraftPlaceKind kind,
    required String key,
    int? draft,
  }) : super._(
         id: id,
         kind: kind,
         key: key,
         draft: draft,
       );

  /// Returns a shallow copy of this [DraftPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DraftPlace copyWith({
    int? id,
    _i3u17hti.DraftPlaceKind? kind,
    String? key,
    Object? draft = _Undefined,
  }) {
    return DraftPlace(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      key: key ?? this.key,
      draft: draft is int? ? draft : this.draft,
    );
  }
}
