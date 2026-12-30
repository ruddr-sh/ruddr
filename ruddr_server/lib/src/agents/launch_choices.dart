import '../transcripts/launch_reads.dart' show LaunchChoices;

/// The [LaunchChoices] in [argv], a command line as hc keeps it, whose program
/// takes each by one of these flags, its value the word after: `--model`; or,
/// for a flag of many settings, with how the value starts, as
/// `-c model_reasoning_effort=`. The last wins of one passed twice, as each
/// program reads its own.
LaunchChoices launchChoicesIn(
  List<String> argv, {
  required List<String> model,
  List<String> effort = const [],
  List<String> permissionMode = const [],
}) {
  String? valueOf(List<String> flags, String flag, String value) {
    for (final each in flags) {
      final [name, ...starts] = each.split(' ');
      final start = starts.join();
      if (flag == name && value.startsWith(start)) {
        return value.substring(start.length);
      }
    }
    return null;
  }

  String? itsModel, itsEffort, itsMode;
  for (var i = 0; i + 1 < argv.length; i++) {
    final (flag, value) = (argv[i], argv[i + 1]);
    if (valueOf(model, flag, value) case final named?) {
      itsModel = named;
    } else if (valueOf(effort, flag, value) case final named?) {
      itsEffort = named;
    } else if (valueOf(permissionMode, flag, value) case final named?) {
      itsMode = named;
    } else {
      continue;
    }
    // Its value is never a flag of its own.
    i++;
  }
  return (model: itsModel, effort: itsEffort, permissionMode: itsMode);
}
