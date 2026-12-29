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
import '../units/land_remade.dart' as _ixdqm1gk;

/// What a land commits (S227): a unit, or its coordinator's own commit,
/// each as a commit of its own, in its land's order.
abstract class LandEntry
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandEntry._({
    this.unit,
    required this.patch,
    required this.sha,
    required this.message,
    required this.flags,
    required this.readyAt,
    this.commit,
    this.made,
    this.readBy,
    this.byMail,
    this.threeWay,
    this.remade,
  });

  factory LandEntry({
    int? unit,
    required String patch,
    required String sha,
    required String message,
    required List<String> flags,
    required DateTime readyAt,
    String? commit,
    String? made,
    String? readBy,
    bool? byMail,
    bool? threeWay,
    _ixdqm1gk.LandRemade? remade,
  }) = _LandEntryImpl;

  factory LandEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandEntry(
      unit: jsonSerialization['unit'] as int?,
      patch: jsonSerialization['patch'] as String,
      sha: jsonSerialization['sha'] as String,
      message: jsonSerialization['message'] as String,
      flags: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['flags'],
      ),
      readyAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['readyAt']),
      commit: jsonSerialization['commit'] as String?,
      made: jsonSerialization['made'] as String?,
      readBy: jsonSerialization['readBy'] as String?,
      byMail: jsonSerialization['byMail'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['byMail']),
      threeWay: jsonSerialization['threeWay'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['threeWay']),
      remade: jsonSerialization['remade'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ixdqm1gk.LandRemade>(
              jsonSerialization['remade'],
            ),
    );
  }

  /// The unit's row's id; null for the coordinator's own commit.
  int? unit;

  /// Its patch, as its pass named it or as `ruddr unit commit` kept it,
  /// and its sha256 then.
  String patch;

  String sha;

  /// Its commit's message.
  String message;

  /// What its land flags for you once it landed, in the order given.
  List<String> flags;

  /// When its unit passed, or its commit was asked: its order in a check.
  DateTime readyAt;

  /// The commit it landed as, once made.
  String? commit;

  /// Its commit in its line's pull request (S806), which GitHub makes again
  /// as it merges; null for one that lands in no line.
  String? made;

  /// Who read its commit in its line (S806), joined by hand there or read
  /// by mail; null for one as its pass gave it.
  String? readBy;

  /// Whether that reading was its unit's pass (S806), as a unit read by mail
  /// stands on others and could be handed in on no branch: it lands from
  /// wherever it stands; null for no.
  bool? byMail;

  /// Whether its patch applied three-way on its land's tip as its check
  /// was made (S298): not as it stood, its lines moved under it, but by
  /// git's three-way merge, which a failed check's words say; null for
  /// one that applied as it stood, or one from before S298.
  bool? threeWay;

  /// Its patch with its migration (S496) or its generated code (S759) made
  /// again over its land's tip,
  /// which its land applies from then on in place of [patch]; null for
  /// one whose patch applies as its pass named it.
  _ixdqm1gk.LandRemade? remade;

  /// Returns a shallow copy of this [LandEntry]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandEntry copyWith({
    int? unit,
    String? patch,
    String? sha,
    String? message,
    List<String>? flags,
    DateTime? readyAt,
    String? commit,
    String? made,
    String? readBy,
    bool? byMail,
    bool? threeWay,
    _ixdqm1gk.LandRemade? remade = const _UndefinedLandEntry$remade(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandEntry',
      if (unit != null) 'unit': unit,
      'patch': patch,
      'sha': sha,
      'message': message,
      'flags': flags.toJson(),
      'readyAt': readyAt.toJson(),
      if (commit != null) 'commit': commit,
      if (made != null) 'made': made,
      if (readBy != null) 'readBy': readBy,
      if (byMail != null) 'byMail': byMail,
      if (threeWay != null) 'threeWay': threeWay,
      if (remade != null) 'remade': remade?.toJson(),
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

class _UndefinedLandEntry$remade extends _is.UndefinedSentinel
    implements _ixdqm1gk.LandRemade {
  const _UndefinedLandEntry$remade();
}

class _LandEntryImpl extends LandEntry {
  _LandEntryImpl({
    int? unit,
    required String patch,
    required String sha,
    required String message,
    required List<String> flags,
    required DateTime readyAt,
    String? commit,
    String? made,
    String? readBy,
    bool? byMail,
    bool? threeWay,
    _ixdqm1gk.LandRemade? remade,
  }) : super._(
         unit: unit,
         patch: patch,
         sha: sha,
         message: message,
         flags: flags,
         readyAt: readyAt,
         commit: commit,
         made: made,
         readBy: readBy,
         byMail: byMail,
         threeWay: threeWay,
         remade: remade,
       );

  /// Returns a shallow copy of this [LandEntry]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandEntry copyWith({
    Object? unit = _Undefined,
    String? patch,
    String? sha,
    String? message,
    List<String>? flags,
    DateTime? readyAt,
    Object? commit = _Undefined,
    Object? made = _Undefined,
    Object? readBy = _Undefined,
    Object? byMail = _Undefined,
    Object? threeWay = _Undefined,
    _ixdqm1gk.LandRemade? remade = const _UndefinedLandEntry$remade(),
  }) {
    return LandEntry(
      unit: unit is int? ? unit : this.unit,
      patch: patch ?? this.patch,
      sha: sha ?? this.sha,
      message: message ?? this.message,
      flags: flags ?? this.flags.map((e0) => e0).toList(),
      readyAt: readyAt ?? this.readyAt,
      commit: commit is String? ? commit : this.commit,
      made: made is String? ? made : this.made,
      readBy: readBy is String? ? readBy : this.readBy,
      byMail: byMail is bool? ? byMail : this.byMail,
      threeWay: threeWay is bool? ? threeWay : this.threeWay,
      remade: remade is _is.UndefinedSentinel
          ? this.remade?.copyWith()
          : remade,
    );
  }
}
