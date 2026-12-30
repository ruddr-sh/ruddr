import '../generated/protocol.dart';
import 'land_steps.dart' show LandStep;
import 'part_paths.dart' show partHas;
import 'test_names.dart';

/// The steps of a land at [place] whose patches touch [paths] (S469):
/// with [project], its project's check; then each part one of them is in,
/// in the settings' order, of [only] alone when given, as a check again
/// takes the parts it checks again: its check, then its tests. A part's
/// steps take its guard words, when it names some (S537). With [every], each
/// part, whatever [paths] touch, as a line of units takes them (S806).
List<LandStep> landStepsOf(
  LandPlace place,
  List<String> paths, {
  Set<String>? only,
  bool project = true,
  bool every = false,
}) => [
  if (project && (place.check?.trim().isNotEmpty ?? false))
    (
      part: null,
      tests: false,
      command: place.check!,
      rerun: null,
      files: null,
      changed: const [],
      guard: null,
    ),
  for (final part in place.parts ?? const <LandPart>[])
    if ((only == null || only.contains(part.name)) &&
        (every || paths.any((path) => partHas(part.paths, path)))) ...[
      if (part.check?.trim().isNotEmpty ?? false)
        (
          part: part.name,
          tests: false,
          command: part.check!,
          rerun: null,
          files: null,
          changed: const [],
          guard: _words(part.guard),
        ),
      if (part.tests?.trim().isNotEmpty ?? false)
        (
          part: part.name,
          tests: true,
          command: part.tests!,
          rerun: (part.rerun?.trim().isNotEmpty ?? false) ? part.rerun : null,
          files:
              (part.rerun?.trim().isNotEmpty ?? false) &&
                  (part.files?.trim().isNotEmpty ?? false)
              ? part.files
              : null,
          changed: [
            for (final path in paths)
              if (partHas(part.paths, path) && isNamedAsTest(path)) path,
          ],
          guard: _words(part.guard),
        ),
    ],
];

/// [guard], guard words, as a step takes them: none for none or blank.
String? _words(String? guard) =>
    (guard?.trim().isNotEmpty ?? false) ? guard : null;
