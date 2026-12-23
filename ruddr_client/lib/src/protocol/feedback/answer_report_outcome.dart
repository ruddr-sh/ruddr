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

/// What came of an agent's answer you reported (S581; feedback.md, An
/// agent's answer): it went to ruddr.sh; ruddr.sh took 10 from your
/// address today already; or ruddr.sh couldn't be reached, which nothing
/// tries again. `unknown` is a word this app doesn't know, which it reads
/// as out of reach, as it does ruddr.sh refusing it for a reason this
/// server doesn't know.
enum AnswerReportOutcome implements _isc.SerializableModel {
  sent,
  tooMany,
  unreachable,
  unknown;

  static AnswerReportOutcome fromJson(String name) {
    switch (name) {
      case 'sent':
        return AnswerReportOutcome.sent;
      case 'tooMany':
        return AnswerReportOutcome.tooMany;
      case 'unreachable':
        return AnswerReportOutcome.unreachable;
      case 'unknown':
        return AnswerReportOutcome.unknown;
      default:
        return AnswerReportOutcome.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
