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
import '../chats/chat_draft.dart' as _io2m7w68;
import '../chats/draft_place.dart' as _ig9xfohp;

/// What you're writing in one box (S748; drafts.watch).
abstract class PlaceDraft
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PlaceDraft._({
    required this.place,
    required this.draft,
  });

  factory PlaceDraft({
    required _ig9xfohp.DraftPlace place,
    required _io2m7w68.ChatDraft draft,
  }) = _PlaceDraftImpl;

  factory PlaceDraft.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlaceDraft(
      place: _iiuo4gst.Protocol().deserialize<_ig9xfohp.DraftPlace>(
        jsonSerialization['place'],
      ),
      draft: _iiuo4gst.Protocol().deserialize<_io2m7w68.ChatDraft>(
        jsonSerialization['draft'],
      ),
    );
  }

  _ig9xfohp.DraftPlace place;

  _io2m7w68.ChatDraft draft;

  /// Returns a shallow copy of this [PlaceDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PlaceDraft copyWith({
    _ig9xfohp.DraftPlace? place,
    _io2m7w68.ChatDraft? draft,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlaceDraft',
      'place': place.toJson(),
      'draft': draft.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PlaceDraft',
      'place': place.toJsonForProtocol(),
      'draft': draft.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PlaceDraftImpl extends PlaceDraft {
  _PlaceDraftImpl({
    required _ig9xfohp.DraftPlace place,
    required _io2m7w68.ChatDraft draft,
  }) : super._(
         place: place,
         draft: draft,
       );

  /// Returns a shallow copy of this [PlaceDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PlaceDraft copyWith({
    _ig9xfohp.DraftPlace? place,
    _io2m7w68.ChatDraft? draft,
  }) {
    return PlaceDraft(
      place: place ?? this.place.copyWith(),
      draft: draft ?? this.draft.copyWith(),
    );
  }
}
