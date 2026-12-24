import 'dart:io';

import '../../support/executables.dart';

/// A stand-in for the installed Codex, at [path], which answers `features
/// list`, given a launch's `-c` flags, as Codex 0.180.0 does: a feature it
/// doesn't have refused in its words, and exit 1. Each run adds a line to
/// [runs].
final class StandInCodex {
  StandInCodex(this.folder);

  final String folder;

  String get path => '$folder/bin/codex';

  /// How many times it ran.
  int get runs {
    final kept = File('$folder/runs');
    return kept.existsSync() ? kept.readAsLinesSync().length : 0;
  }

  /// Puts in place a Codex that has [features] alone, as an install or an
  /// update of it does.
  void having(List<String> features) => _install('''
for flag in "\$@"; do
  case "\$flag" in features.*=false) ;; *) continue ;; esac
  name=\${flag#features.}
  name=\${name%=false}
  case " ${features.join(' ')} " in
    *" \$name "*) ;;
    *)
      echo "WARNING: proceeding, even though we could not update PATH" >&2
      echo "Error: unknown configuration field \\`features.\$name\\` for -c/--config. Use a dedicated flag or set the key in config.toml." >&2
      exit 1 ;;
  esac
done
''');

  /// Puts in place an older Codex, which takes any name.
  void takingAny() => _install('');

  /// Puts in place a Codex that fails, naming no feature, as one whose
  /// `config.toml` can't be read does, quoting its line [quoted].
  void failing({String quoted = 'model ='}) => _install(
    'echo "Error: config.toml:3: expected a value" >&2\n'
    'echo "3 | $quoted" >&2\n'
    'exit 1\n',
  );

  void _install(String body) => writeExecutable(
    path,
    '#!/bin/sh\necho ran >> "$folder/runs"\n$body',
  );
}
