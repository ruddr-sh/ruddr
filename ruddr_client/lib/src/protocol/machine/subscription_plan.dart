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

/// A Claude subscription's plan (S222; subscriptions.md, Providers): what
/// its week weighs in Claude's combined one, as the app weighs it, Pro 1×,
/// Max 5×, Ultra 10× of Pro's. Main's is read from its login; a token's is
/// given at Add or on its row, or as the server asks it. Unknown is a plan
/// a newer side names (SPEC §12.1): the server keeps none of it.
enum SubscriptionPlan implements _isc.SerializableModel {
  pro,
  max,
  ultra,
  unknown;

  static SubscriptionPlan fromJson(String name) {
    switch (name) {
      case 'pro':
        return SubscriptionPlan.pro;
      case 'max':
        return SubscriptionPlan.max;
      case 'ultra':
        return SubscriptionPlan.ultra;
      case 'unknown':
        return SubscriptionPlan.unknown;
      default:
        return SubscriptionPlan.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
