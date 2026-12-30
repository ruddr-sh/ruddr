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

/// What you can do to a pull request on GitHub, by your click (S1006;
/// review.md, *A pull request's own actions stand where each shows*).
enum PullRequestAct implements _isc.SerializableModel {
  /// Its draft marked ready for review.
  ready,

  /// Turned back into a draft.
  draft,

  /// Closed, with a word as your comment first, where you wrote one.
  close,

  /// Opened again, once closed.
  reopen,

  /// A review asked of someone, or an ask taken back (`pullRequests.ask`,
  /// `pullRequests.takeBack`): never one that `pullRequests.act` takes.
  ask,
  unknown;

  static PullRequestAct fromJson(String name) {
    switch (name) {
      case 'ready':
        return PullRequestAct.ready;
      case 'draft':
        return PullRequestAct.draft;
      case 'close':
        return PullRequestAct.close;
      case 'reopen':
        return PullRequestAct.reopen;
      case 'ask':
        return PullRequestAct.ask;
      case 'unknown':
        return PullRequestAct.unknown;
      default:
        return PullRequestAct.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
