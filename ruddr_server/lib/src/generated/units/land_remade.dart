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

/// A land's unit's patch with its migration (S496) or its generated code
/// (S759) made again over the land's tip, as the land keeps it and applies
/// it from then on, in place of the patch its pass named, whose sha256 its
/// entry keeps. One made again more than once keeps all that was.
abstract class LandRemade
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandRemade._({
    required this.patch,
    required this.sha,
    this.generated,
    this.migration,
    this.follows,
    required this.replaced,
  });

  factory LandRemade({
    required String patch,
    required String sha,
    List<String>? generated,
    String? migration,
    String? follows,
    required List<String> replaced,
  }) = _LandRemadeImpl;

  factory LandRemade.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandRemade(
      patch: jsonSerialization['patch'] as String,
      sha: jsonSerialization['sha'] as String,
      generated: jsonSerialization['generated'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['generated'],
            ),
      migration: jsonSerialization['migration'] as String?,
      follows: jsonSerialization['follows'] as String?,
      replaced: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['replaced'],
      ),
    );
  }

  /// The patch, beside the one its pass named, and its sha256.
  String patch;

  String sha;

  /// The files its project's generators write that it conflicted in, made
  /// again (S759); null for none, and for one from before it.
  List<String>? generated;

  /// The migration made again; null when the generator found nothing to
  /// make, as when a sibling made the same change, and for one whose
  /// migration applied, or that has none.
  String? migration;

  /// The migration it follows: the last of the tree it applied to; null
  /// where none was made again.
  String? follows;

  /// The patch's own migrations, which it replaced; none for none.
  List<String> replaced;

  /// Returns a shallow copy of this [LandRemade]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandRemade copyWith({
    String? patch,
    String? sha,
    List<String>? generated = const _is.$UndefinedList<String>(),
    String? migration,
    String? follows,
    List<String>? replaced,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandRemade',
      'patch': patch,
      'sha': sha,
      if (generated != null) 'generated': generated?.toJson(),
      if (migration != null) 'migration': migration,
      if (follows != null) 'follows': follows,
      'replaced': replaced.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _LandRemadeImpl extends LandRemade {
  _LandRemadeImpl({
    required String patch,
    required String sha,
    List<String>? generated,
    String? migration,
    String? follows,
    required List<String> replaced,
  }) : super._(
         patch: patch,
         sha: sha,
         generated: generated,
         migration: migration,
         follows: follows,
         replaced: replaced,
       );

  /// Returns a shallow copy of this [LandRemade]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandRemade copyWith({
    String? patch,
    String? sha,
    List<String>? generated = const _is.$UndefinedList<String>(),
    Object? migration = _Undefined,
    Object? follows = _Undefined,
    List<String>? replaced,
  }) {
    return LandRemade(
      patch: patch ?? this.patch,
      sha: sha ?? this.sha,
      generated: generated is _is.UndefinedSentinel
          ? this.generated?.map((e0) => e0).toList()
          : generated,
      migration: migration is String? ? migration : this.migration,
      follows: follows is String? ? follows : this.follows,
      replaced: replaced ?? this.replaced.map((e0) => e0).toList(),
    );
  }
}
