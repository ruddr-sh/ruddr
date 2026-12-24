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

/// Anywhere's price by the month, as ruddr.sh sells it (A438; payments.md,
/// The paywall, Starting), which the offer in the app's R shows: what
/// Ruddr's cloud's `plans.prices` gives for Anywhere each month.
abstract class RuddrPrice
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RuddrPrice._({
    required this.amount,
    required this.currency,
  });

  factory RuddrPrice({
    required String amount,
    required String currency,
  }) = _RuddrPriceImpl;

  factory RuddrPrice.fromJson(Map<String, dynamic> jsonSerialization) {
    return RuddrPrice(
      amount: jsonSerialization['amount'] as String,
      currency: jsonSerialization['currency'] as String,
    );
  }

  /// What it charges each month, in the currency's smallest unit, as text,
  /// such as "999" for $9.99.
  String amount;

  /// The currency it charges in, as ISO 4217 codes it, such as "USD".
  String currency;

  /// Returns a shallow copy of this [RuddrPrice]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RuddrPrice copyWith({
    String? amount,
    String? currency,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RuddrPrice',
      'amount': amount,
      'currency': currency,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RuddrPrice',
      'amount': amount,
      'currency': currency,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RuddrPriceImpl extends RuddrPrice {
  _RuddrPriceImpl({
    required String amount,
    required String currency,
  }) : super._(
         amount: amount,
         currency: currency,
       );

  /// Returns a shallow copy of this [RuddrPrice]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RuddrPrice copyWith({
    String? amount,
    String? currency,
  }) {
    return RuddrPrice(
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
    );
  }
}
