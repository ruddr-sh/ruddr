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
import '../projects/folder_work_kind.dart' as _i96t0kqz;

/// The server's work in a project's folder, as a rename that waits for it
/// names it (L199): a land and its units, or a unit's review.
abstract class FolderWorkView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FolderWorkView._({
    required this.kind,
    required this.units,
  });

  factory FolderWorkView({
    required _i96t0kqz.FolderWorkKind kind,
    required List<String> units,
  }) = _FolderWorkViewImpl;

  factory FolderWorkView.fromJson(Map<String, dynamic> jsonSerialization) {
    return FolderWorkView(
      kind: _i96t0kqz.FolderWorkKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      units: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['units'],
      ),
    );
  }

  _i96t0kqz.FolderWorkKind kind;

  /// Its units' ids, as A126, in the order the land or review names them;
  /// none for a review of a PR or a branch.
  List<String> units;

  /// Returns a shallow copy of this [FolderWorkView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FolderWorkView copyWith({
    _i96t0kqz.FolderWorkKind? kind,
    List<String>? units,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FolderWorkView',
      'kind': kind.toJson(),
      'units': units.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FolderWorkView',
      'kind': kind.toJson(),
      'units': units.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FolderWorkViewImpl extends FolderWorkView {
  _FolderWorkViewImpl({
    required _i96t0kqz.FolderWorkKind kind,
    required List<String> units,
  }) : super._(
         kind: kind,
         units: units,
       );

  /// Returns a shallow copy of this [FolderWorkView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FolderWorkView copyWith({
    _i96t0kqz.FolderWorkKind? kind,
    List<String>? units,
  }) {
    return FolderWorkView(
      kind: kind ?? this.kind,
      units: units ?? this.units.map((e0) => e0).toList(),
    );
  }
}
