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
import '../chats/drafts_event_kind.dart' as _iaauizou;
import '../chats/place_draft.dart' as _ivbkl2k1;

/// Your drafts' stream's one envelope (SPEC §12.1; S748; drafts.watch): a
/// snapshot of the boxes that hold something first, then each change.
abstract class DraftsEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DraftsEvent._({
    required this.kind,
    this.drafts,
    this.version,
    this.draft,
  });

  factory DraftsEvent({
    required _iaauizou.DraftsEventKind kind,
    List<_ivbkl2k1.PlaceDraft>? drafts,
    int? version,
    _ivbkl2k1.PlaceDraft? draft,
  }) = _DraftsEventImpl;

  factory DraftsEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return DraftsEvent(
      kind: _iaauizou.DraftsEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      drafts: jsonSerialization['drafts'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ivbkl2k1.PlaceDraft>>(
              jsonSerialization['drafts'],
            ),
      version: jsonSerialization['version'] as int?,
      draft: jsonSerialization['draft'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ivbkl2k1.PlaceDraft>(
              jsonSerialization['draft'],
            ),
    );
  }

  _iaauizou.DraftsEventKind kind;

  /// snapshot: each box that holds something, and the number of the last
  /// change it knows of: a box it doesn't name holds nothing, as of that
  /// number.
  List<_ivbkl2k1.PlaceDraft>? drafts;

  int? version;

  /// changed: the box as it stands now, its draft empty once it's cleared.
  _ivbkl2k1.PlaceDraft? draft;

  /// Returns a shallow copy of this [DraftsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DraftsEvent copyWith({
    _iaauizou.DraftsEventKind? kind,
    List<_ivbkl2k1.PlaceDraft>? drafts =
        const _isc.$UndefinedList<_ivbkl2k1.PlaceDraft>(),
    int? version,
    _ivbkl2k1.PlaceDraft? draft = const _UndefinedDraftsEvent$draft(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DraftsEvent',
      'kind': kind.toJson(),
      if (drafts != null)
        'drafts': drafts?.toJson(valueToJson: (v) => v.toJson()),
      if (version != null) 'version': version,
      if (draft != null) 'draft': draft?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DraftsEvent',
      'kind': kind.toJson(),
      if (drafts != null)
        'drafts': drafts?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (version != null) 'version': version,
      if (draft != null) 'draft': draft?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedDraftsEvent$draft extends _isc.UndefinedSentinel
    implements _ivbkl2k1.PlaceDraft {
  const _UndefinedDraftsEvent$draft();
}

class _DraftsEventImpl extends DraftsEvent {
  _DraftsEventImpl({
    required _iaauizou.DraftsEventKind kind,
    List<_ivbkl2k1.PlaceDraft>? drafts,
    int? version,
    _ivbkl2k1.PlaceDraft? draft,
  }) : super._(
         kind: kind,
         drafts: drafts,
         version: version,
         draft: draft,
       );

  /// Returns a shallow copy of this [DraftsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DraftsEvent copyWith({
    _iaauizou.DraftsEventKind? kind,
    List<_ivbkl2k1.PlaceDraft>? drafts =
        const _isc.$UndefinedList<_ivbkl2k1.PlaceDraft>(),
    Object? version = _Undefined,
    _ivbkl2k1.PlaceDraft? draft = const _UndefinedDraftsEvent$draft(),
  }) {
    return DraftsEvent(
      kind: kind ?? this.kind,
      drafts: drafts is _isc.UndefinedSentinel
          ? this.drafts?.map((e0) => e0.copyWith()).toList()
          : drafts,
      version: version is int? ? version : this.version,
      draft: draft is _isc.UndefinedSentinel ? this.draft?.copyWith() : draft,
    );
  }
}
