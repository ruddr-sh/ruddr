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

/// What a call event tells.
enum CallEventKind implements _isc.SerializableModel {
  call,

  /// The first of a stream (S834): this server hears which calls the app
  /// has shown ([AppPlace.shown]). An app from before it reads it as
  /// unknown, and one that does tells an older server nothing.
  hearsShown,

  /// Of the calls the app asks about, those that have gone (A643;
  /// [CallEvent.gone]). An app from before it asks about none.
  gone,
  unknown;

  static CallEventKind fromJson(String name) {
    switch (name) {
      case 'call':
        return CallEventKind.call;
      case 'hearsShown':
        return CallEventKind.hearsShown;
      case 'gone':
        return CallEventKind.gone;
      case 'unknown':
        return CallEventKind.unknown;
      default:
        return CallEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
