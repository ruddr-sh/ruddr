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

/// How an agent's usage stands in Providers (S285; other-agents.md, Usage,
/// read alike): read, failed, or not on this machine. An agent not read
/// yet has none.
enum ProviderReadState implements _isc.SerializableModel {
  /// Read: its windows' time is the reading's readAt.
  read,

  /// Its last read failed: why is the reading's failure, in its reader's
  /// words, until a read works again.
  failed,

  /// Its command isn't on this machine: the server's start didn't find
  /// it (Machine.missing).
  notHere,
  unknown;

  static ProviderReadState fromJson(String name) {
    switch (name) {
      case 'read':
        return ProviderReadState.read;
      case 'failed':
        return ProviderReadState.failed;
      case 'notHere':
        return ProviderReadState.notHere;
      case 'unknown':
        return ProviderReadState.unknown;
      default:
        return ProviderReadState.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
