import 'package:hc_client/hc_client.dart';

/// What the server's gateway to hc follows and needs (SPEC §7.1, §7.4).
/// The package's defaults are every terminal, from any core with framed
/// mode and the event channel.
abstract final class ServerHc {
  /// The terminals the server launched, labelled `app=ruddr`: the mirror
  /// holds them alone.
  static const filter = {'app': 'ruddr'};

  /// The features the server needs of a core: the package's, and `status`,
  /// its agents' own reports.
  static const requiredFeatures = {
    ...HcConnection.defaultRequiredFeatures,
    'status',
  };
}
