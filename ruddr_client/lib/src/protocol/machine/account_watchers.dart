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

/// The file watchers that the account Ruddr runs as holds on a Linux, all its
/// programs together (S972): Linux's inotify instances. One that asks for
/// another past the [most] is refused, and Linux says "Too many open files".
abstract class AccountWatchers
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccountWatchers._({
    required this.held,
    required this.most,
  });

  factory AccountWatchers({
    required int held,
    required int most,
  }) = _AccountWatchersImpl;

  factory AccountWatchers.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccountWatchers(
      held: jsonSerialization['held'] as int,
      most: jsonSerialization['most'] as int,
    );
  }

  /// How many it holds.
  int held;

  /// How many it may hold at once (`fs.inotify.max_user_instances`).
  int most;

  /// Returns a shallow copy of this [AccountWatchers]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccountWatchers copyWith({
    int? held,
    int? most,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccountWatchers',
      'held': held,
      'most': most,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccountWatchers',
      'held': held,
      'most': most,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _AccountWatchersImpl extends AccountWatchers {
  _AccountWatchersImpl({
    required int held,
    required int most,
  }) : super._(
         held: held,
         most: most,
       );

  /// Returns a shallow copy of this [AccountWatchers]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccountWatchers copyWith({
    int? held,
    int? most,
  }) {
    return AccountWatchers(
      held: held ?? this.held,
      most: most ?? this.most,
    );
  }
}
