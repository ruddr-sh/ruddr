import '../agents/left_out.dart';

/// What a Codex launch makes of what its role leaves out (S124; LeftOut):
/// its apps for [LeftOut.connectors], and the [LeftOut.features] its
/// `features-off:` names, each turned off.
extension CodexLeftOut on LeftOut {
  /// What a Codex feature's name is: lowercase letters, digits and `_`.
  /// Any other could change which key its `-c features.<name>=false` sets.
  static final featureName = RegExp(r'^[a-z][a-z0-9_]*$');

  /// The features a Codex launch turns off: its apps for
  /// [LeftOut.connectors], then [LeftOut.features], each once.
  List<String> get codexFeatures => {
    if (connectors) 'apps',
    ...features,
  }.toList();
}
