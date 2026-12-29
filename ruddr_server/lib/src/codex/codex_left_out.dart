import '../agents/feature_part.dart';
import '../agents/launch_recipe.dart' show tomlString;
import '../agents/left_out.dart';

/// What a Codex launch makes of what its role leaves out (S124; LeftOut):
/// its apps for [LeftOut.connectors], and the [LeftOut.features] its
/// `features-off:` names, each turned off, with those Ruddr turns off
/// itself ([LeftOut.byRuddr]).
extension CodexLeftOut on LeftOut {
  /// What a Codex feature's name is: lowercase letters, digits and `_`.
  /// Any other could change which key its `-c features.<name>=false` sets.
  static final featureName = RegExp(r'^[a-z][a-z0-9_]*$');

  /// The features its role has a Codex launch turn off: its apps for
  /// [LeftOut.connectors], then [LeftOut.features], each once.
  List<String> get codexFeatures => {
    if (connectors) 'apps',
    ...features,
  }.toList();

  /// The `-c` flags a Codex launch, and its lists' talk (S230), pass for
  /// it: [LeftOut.skills] each disabled in its `skills.config`, then
  /// [codexFeatures] each turned off, without those the installed Codex
  /// doesn't have ([LeftOut.unknown]), and Ruddr's own
  /// ([LeftOut.byRuddr]), each once.
  List<String> get codexFlags => [
    if (skills.isNotEmpty) ...[
      '-c',
      'skills.config=[${[for (final skill in skills) '{name=${tomlString(skill)},enabled=false}'].join(',')}]',
    ],
    ...featuresOff(
      {
        for (final feature in codexFeatures)
          if (!unknown.contains(feature)) feature,
        ...byRuddr,
      }.toList(),
    ),
  ];

  /// The `-c` flags that turn each of [features] off.
  static List<String> featuresOff(List<String> features) => [
    for (final feature in features) ...['-c', 'features.$feature=false'],
  ];
}

/// Which features the installed Codex has (S631; probed on 0.177.3 to
/// 0.180.0): `codex features list`, given a launch's own `-c` flags,
/// refuses what a start refuses, a name it doesn't know, in the same
/// words, with no login and no service asked. What it lists isn't read, as
/// it leaves out the older names Codex takes still, such as `collab`.
final class CodexFeatures extends FeaturePart {
  const CodexFeatures();

  static final _refused = RegExp(
    'unknown configuration field `features\\.([a-z][a-z0-9_]*)`',
  );

  @override
  List<String> namesIn(LeftOut leftOut) => leftOut.codexFeatures;

  /// A session made on another login resumes on this one (S572; L491, 3):
  /// Codex can refuse that behind this feature, off in 0.180.
  @override
  List<String> byRuddr({required bool acrossLogins}) => [
    if (acrossLogins) 'cli_resume_account_check',
  ];

  @override
  List<String> flagsFor(List<String> names) => [
    ...CodexLeftOut.featuresOff(names),
    'features',
    'list',
  ];

  @override
  String? unknownIn(String errors) => _refused.firstMatch(errors)?.group(1);
}
