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
import '../github/issue_found.dart' as _ikjm5pg2;

/// What Find found among a project's open issues (S1020; github.md, *Issues*,
/// *The list*), as `issues.findAll` answers it.
abstract class IssuesFound
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssuesFound._({
    required this.found,
    required this.elsewhere,
  });

  factory IssuesFound({
    required List<_ikjm5pg2.IssueFound> found,
    required List<int> elsewhere,
  }) = _IssuesFoundImpl;

  factory IssuesFound.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssuesFound(
      found: _iiuo4gst.Protocol().deserialize<List<_ikjm5pg2.IssueFound>>(
        jsonSerialization['found'],
      ),
      elsewhere: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['elsewhere'],
      ),
    );
  }

  /// The issues that match in the tab it was asked in, the latest first, as the
  /// list orders them.
  List<_ikjm5pg2.IssueFound> found;

  /// The numbers of those that match and aren't in that tab, the latest first:
  /// what the list's foot counts for each other tab, "2 more in Collaborators".
  /// Never their count alone, as the list may show those with a pull request
  /// only.
  List<int> elsewhere;

  /// Returns a shallow copy of this [IssuesFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssuesFound copyWith({
    List<_ikjm5pg2.IssueFound>? found,
    List<int>? elsewhere,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssuesFound',
      'found': found.toJson(valueToJson: (v) => v.toJson()),
      'elsewhere': elsewhere.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssuesFound',
      'found': found.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'elsewhere': elsewhere.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _IssuesFoundImpl extends IssuesFound {
  _IssuesFoundImpl({
    required List<_ikjm5pg2.IssueFound> found,
    required List<int> elsewhere,
  }) : super._(
         found: found,
         elsewhere: elsewhere,
       );

  /// Returns a shallow copy of this [IssuesFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssuesFound copyWith({
    List<_ikjm5pg2.IssueFound>? found,
    List<int>? elsewhere,
  }) {
    return IssuesFound(
      found: found ?? this.found.map((e0) => e0.copyWith()).toList(),
      elsewhere: elsewhere ?? this.elsewhere.map((e0) => e0).toList(),
    );
  }
}
