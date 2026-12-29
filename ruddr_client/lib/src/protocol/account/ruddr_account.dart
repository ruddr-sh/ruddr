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
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as _imtqc230;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../account/ruddr_account_stage.dart' as _i6v8bnpl;

/// Where this machine stands with its Ruddr account (S418; payments.md,
/// Signing in and the plan), for the app's watch: signed out; signing in,
/// with the link its browser opens and when that ends; or signed in, to its
/// account, with its email, and the plan it holds and its end, or none, as
/// Ruddr's cloud said them last (S576), and that plan as the R reads it
/// (S419).
/// Never the credential the server calls the cloud with, nor the secret it
/// collects its sign-in with.
abstract class RuddrAccount
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RuddrAccount._({
    required this.stage,
    this.link,
    this.linkEndsAt,
    this.account,
    this.plan,
    this.email,
    this.until,
    this.planHeld,
    this.looksForPlan,
  });

  factory RuddrAccount({
    required _i6v8bnpl.RuddrAccountStage stage,
    String? link,
    DateTime? linkEndsAt,
    _isc.UuidValue? account,
    String? plan,
    String? email,
    DateTime? until,
    _imtqc230.MachinePlan? planHeld,
    bool? looksForPlan,
  }) = _RuddrAccountImpl;

  factory RuddrAccount.fromJson(Map<String, dynamic> jsonSerialization) {
    return RuddrAccount(
      stage: _i6v8bnpl.RuddrAccountStage.fromJson(
        (jsonSerialization['stage'] as String),
      ),
      link: jsonSerialization['link'] as String?,
      linkEndsAt: jsonSerialization['linkEndsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['linkEndsAt'],
            ),
      account: jsonSerialization['account'] == null
          ? null
          : _isc.UuidValueJsonExtension.fromJson(jsonSerialization['account']),
      plan: jsonSerialization['plan'] as String?,
      email: jsonSerialization['email'] as String?,
      until: jsonSerialization['until'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['until']),
      planHeld: jsonSerialization['planHeld'] == null
          ? null
          : _imtqc230.MachinePlan.fromJson(jsonSerialization['planHeld']),
      looksForPlan: jsonSerialization['looksForPlan'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['looksForPlan']),
    );
  }

  _i6v8bnpl.RuddrAccountStage stage;

  /// Signing in: the site's sign-in page, for the app to open and to copy.
  String? link;

  /// Signing in: when its link ends, unfinished.
  DateTime? linkEndsAt;

  /// Signed in: the id of the account it is signed in to.
  _isc.UuidValue? account;

  /// Signed in: the plan its account holds, by the cloud client's name for
  /// it (MachinePlanName), such as `anywhere`, or `unknown` for one this
  /// server doesn't know: a word, so an app that doesn't know a plan the
  /// cloud adds still reads the rest (SPEC §12.1). None while it holds
  /// nothing, and until the cloud first said.
  String? plan;

  /// Signed in: its account's email (cloud's C29), whether it holds a plan
  /// or not (S678). None while the account has none, and until the cloud
  /// first said.
  String? email;

  /// Signed in: how long [plan] stands without the cloud saying it again;
  /// none while [plan] is none.
  DateTime? until;

  /// Signed in: the plan its account holds, as Ruddr's cloud last read it
  /// for the R (S419; payments.md, Your plan, in the app): the cloud's own
  /// model (ruddr_cloud_client), with its plan and cycle, how it's held,
  /// its status, its next charge, its trial's end, and when its card was
  /// last declined; an ended one keeps its plan and cycle, with the day it
  /// ended. Read as it signs in, as the server starts, with each renewal,
  /// and as the app asks (`account.readPlan`); none while its account never
  /// held one, and until it's first read. Never kept in the server's file.
  _imtqc230.MachinePlan? planHeld;

  /// Signed in: whether the server looks for the plan a checkout your
  /// browser is on buys (S784), so that any window of the app, and the
  /// phone, has it looked for at once as you come back
  /// (`account.readPlan`). Null while it isn't signed in, and from a server
  /// before it, which looks for one too and doesn't say.
  bool? looksForPlan;

  /// Returns a shallow copy of this [RuddrAccount]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RuddrAccount copyWith({
    _i6v8bnpl.RuddrAccountStage? stage,
    String? link,
    DateTime? linkEndsAt = const _isc.$UndefinedDateTime(),
    _isc.UuidValue? account = const _isc.$UndefinedUuidValue(),
    String? plan,
    String? email,
    DateTime? until = const _isc.$UndefinedDateTime(),
    _imtqc230.MachinePlan? planHeld,
    bool? looksForPlan,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RuddrAccount',
      'stage': stage.toJson(),
      if (link != null) 'link': link,
      if (linkEndsAt != null) 'linkEndsAt': linkEndsAt?.toJson(),
      if (account != null) 'account': account?.toJson(),
      if (plan != null) 'plan': plan,
      if (email != null) 'email': email,
      if (until != null) 'until': until?.toJson(),
      if (planHeld != null) 'planHeld': planHeld?.toJson(),
      if (looksForPlan != null) 'looksForPlan': looksForPlan,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RuddrAccount',
      'stage': stage.toJson(),
      if (link != null) 'link': link,
      if (linkEndsAt != null) 'linkEndsAt': linkEndsAt?.toJson(),
      if (account != null) 'account': account?.toJson(),
      if (plan != null) 'plan': plan,
      if (email != null) 'email': email,
      if (until != null) 'until': until?.toJson(),
      if (planHeld != null)
        'planHeld':
            // ignore: unnecessary_type_check
            planHeld is _isc.ProtocolSerialization
            ? (planHeld as _isc.ProtocolSerialization).toJsonForProtocol()
            :
              // ignore: dead_code
              planHeld?.toJson(),
      if (looksForPlan != null) 'looksForPlan': looksForPlan,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RuddrAccountImpl extends RuddrAccount {
  _RuddrAccountImpl({
    required _i6v8bnpl.RuddrAccountStage stage,
    String? link,
    DateTime? linkEndsAt,
    _isc.UuidValue? account,
    String? plan,
    String? email,
    DateTime? until,
    _imtqc230.MachinePlan? planHeld,
    bool? looksForPlan,
  }) : super._(
         stage: stage,
         link: link,
         linkEndsAt: linkEndsAt,
         account: account,
         plan: plan,
         email: email,
         until: until,
         planHeld: planHeld,
         looksForPlan: looksForPlan,
       );

  /// Returns a shallow copy of this [RuddrAccount]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RuddrAccount copyWith({
    _i6v8bnpl.RuddrAccountStage? stage,
    Object? link = _Undefined,
    DateTime? linkEndsAt = const _isc.$UndefinedDateTime(),
    _isc.UuidValue? account = const _isc.$UndefinedUuidValue(),
    Object? plan = _Undefined,
    Object? email = _Undefined,
    DateTime? until = const _isc.$UndefinedDateTime(),
    Object? planHeld = _Undefined,
    Object? looksForPlan = _Undefined,
  }) {
    return RuddrAccount(
      stage: stage ?? this.stage,
      link: link is String? ? link : this.link,
      linkEndsAt: linkEndsAt is _isc.UndefinedSentinel
          ? this.linkEndsAt
          : linkEndsAt,
      account: account is _isc.UndefinedSentinel ? this.account : account,
      plan: plan is String? ? plan : this.plan,
      email: email is String? ? email : this.email,
      until: until is _isc.UndefinedSentinel ? this.until : until,
      planHeld: planHeld is _imtqc230.MachinePlan?
          ? planHeld
          : this.planHeld?.copyWith(),
      looksForPlan: looksForPlan is bool? ? looksForPlan : this.looksForPlan,
    );
  }
}
