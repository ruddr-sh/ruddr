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

/// What an app runs on: a desktop's Windows, macOS or Linux, or a phone's
/// Android or iOS (platform.md, *macOS*). A name the reader doesn't know, as
/// one from a later build, reads as unknown.
enum DevicePlatform implements _isc.SerializableModel {
  windows,
  android,
  unknown,
  macOS,
  linux,
  iOS;

  static DevicePlatform fromJson(String name) {
    switch (name) {
      case 'windows':
        return DevicePlatform.windows;
      case 'android':
        return DevicePlatform.android;
      case 'unknown':
        return DevicePlatform.unknown;
      case 'macOS':
        return DevicePlatform.macOS;
      case 'linux':
        return DevicePlatform.linux;
      case 'iOS':
        return DevicePlatform.iOS;
      default:
        return DevicePlatform.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
