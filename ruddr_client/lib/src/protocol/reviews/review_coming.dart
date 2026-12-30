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
import '../reviews/review_coming_step.dart' as _i624p9q0;

/// How far a review's code came as Ruddr brings it in (S875; github.md, *It
/// shows each part as it comes*): git's fetch, then what the review shows,
/// then the folder its cards and definitions are read in, and its packages.
/// What came before a step stays shown while it runs.
abstract class ReviewComing
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewComing._({
    required this.step,
    this.received,
    this.objects,
    this.prepared,
    this.packages,
    this.preparing,
    this.failed,
    this.whyFailed,
    this.whyNoFolder,
    this.waitsFor,
  });

  factory ReviewComing({
    required _i624p9q0.ReviewComingStep step,
    int? received,
    int? objects,
    int? prepared,
    int? packages,
    List<String>? preparing,
    List<String>? failed,
    Map<String, String>? whyFailed,
    String? whyNoFolder,
    String? waitsFor,
  }) = _ReviewComingImpl;

  factory ReviewComing.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewComing(
      step: _i624p9q0.ReviewComingStep.fromJson(
        (jsonSerialization['step'] as String),
      ),
      received: jsonSerialization['received'] as int?,
      objects: jsonSerialization['objects'] as int?,
      prepared: jsonSerialization['prepared'] as int?,
      packages: jsonSerialization['packages'] as int?,
      preparing: jsonSerialization['preparing'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['preparing'],
            ),
      failed: jsonSerialization['failed'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['failed'],
            ),
      whyFailed: jsonSerialization['whyFailed'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<Map<String, String>>(
              jsonSerialization['whyFailed'],
            ),
      whyNoFolder: jsonSerialization['whyNoFolder'] as String?,
      waitsFor: jsonSerialization['waitsFor'] as String?,
    );
  }

  _i624p9q0.ReviewComingStep step;

  /// A fetch's: how many objects git received, of how many, by git's own
  /// count; null before git counts them.
  int? received;

  int? objects;

  /// How many of its packages were prepared, failed ones too, of how many;
  /// null before they're known, and for a review that prepares none.
  int? prepared;

  int? packages;

  /// The packages prepared now, by their folders' paths from the
  /// repository's top, empty for one at the top itself.
  List<String>? preparing;

  /// Those that couldn't be prepared, named alike: their cards are read
  /// without what a package gives.
  List<String>? failed;

  /// Why each of [failed] couldn't be, by the name it has there: one line for
  /// people, from what its tool said, with no path of this PC's (L725). Null
  /// with none failed, and from a server before it.
  Map<String, String>? whyFailed;

  /// Why the folder couldn't be made, told as [whyFailed] is, with [step]
  /// ready, as nothing more comes until `reviews.prepareAgain` (S933). Null
  /// for one that was, and from a server before it.
  String? whyNoFolder;

  /// Who wrote the PR, by their GitHub login, while its packages wait for
  /// your Prepare (S961; github.md, *Whose code your PC prepares*): somebody
  /// you don't work with, `ghost` for an account that's gone. It comes with
  /// [step] ready, as nothing more comes until `reviews.prepare`, or until a
  /// login comes to your Collaborators list; and it comes back as one goes.
  /// Null for a review that waits for nothing, and from a server before it.
  String? waitsFor;

  /// Returns a shallow copy of this [ReviewComing]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewComing copyWith({
    _i624p9q0.ReviewComingStep? step,
    int? received,
    int? objects,
    int? prepared,
    int? packages,
    List<String>? preparing = const _isc.$UndefinedList<String>(),
    List<String>? failed = const _isc.$UndefinedList<String>(),
    Map<String, String>? whyFailed = const _isc.$UndefinedMap<String, String>(),
    String? whyNoFolder,
    String? waitsFor,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewComing',
      'step': step.toJson(),
      if (received != null) 'received': received,
      if (objects != null) 'objects': objects,
      if (prepared != null) 'prepared': prepared,
      if (packages != null) 'packages': packages,
      if (preparing != null) 'preparing': preparing?.toJson(),
      if (failed != null) 'failed': failed?.toJson(),
      if (whyFailed != null) 'whyFailed': whyFailed?.toJson(),
      if (whyNoFolder != null) 'whyNoFolder': whyNoFolder,
      if (waitsFor != null) 'waitsFor': waitsFor,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewComing',
      'step': step.toJson(),
      if (received != null) 'received': received,
      if (objects != null) 'objects': objects,
      if (prepared != null) 'prepared': prepared,
      if (packages != null) 'packages': packages,
      if (preparing != null) 'preparing': preparing?.toJson(),
      if (failed != null) 'failed': failed?.toJson(),
      if (whyFailed != null) 'whyFailed': whyFailed?.toJson(),
      if (whyNoFolder != null) 'whyNoFolder': whyNoFolder,
      if (waitsFor != null) 'waitsFor': waitsFor,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewComingImpl extends ReviewComing {
  _ReviewComingImpl({
    required _i624p9q0.ReviewComingStep step,
    int? received,
    int? objects,
    int? prepared,
    int? packages,
    List<String>? preparing,
    List<String>? failed,
    Map<String, String>? whyFailed,
    String? whyNoFolder,
    String? waitsFor,
  }) : super._(
         step: step,
         received: received,
         objects: objects,
         prepared: prepared,
         packages: packages,
         preparing: preparing,
         failed: failed,
         whyFailed: whyFailed,
         whyNoFolder: whyNoFolder,
         waitsFor: waitsFor,
       );

  /// Returns a shallow copy of this [ReviewComing]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewComing copyWith({
    _i624p9q0.ReviewComingStep? step,
    Object? received = _Undefined,
    Object? objects = _Undefined,
    Object? prepared = _Undefined,
    Object? packages = _Undefined,
    List<String>? preparing = const _isc.$UndefinedList<String>(),
    List<String>? failed = const _isc.$UndefinedList<String>(),
    Map<String, String>? whyFailed = const _isc.$UndefinedMap<String, String>(),
    Object? whyNoFolder = _Undefined,
    Object? waitsFor = _Undefined,
  }) {
    return ReviewComing(
      step: step ?? this.step,
      received: received is int? ? received : this.received,
      objects: objects is int? ? objects : this.objects,
      prepared: prepared is int? ? prepared : this.prepared,
      packages: packages is int? ? packages : this.packages,
      preparing: preparing is _isc.UndefinedSentinel
          ? this.preparing?.map((e0) => e0).toList()
          : preparing,
      failed: failed is _isc.UndefinedSentinel
          ? this.failed?.map((e0) => e0).toList()
          : failed,
      whyFailed: whyFailed is _isc.UndefinedSentinel
          ? this.whyFailed?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : whyFailed,
      whyNoFolder: whyNoFolder is String? ? whyNoFolder : this.whyNoFolder,
      waitsFor: waitsFor is String? ? waitsFor : this.waitsFor,
    );
  }
}
