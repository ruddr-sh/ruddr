/// Stand-ins for `systemd-run` as other systemds have it (S583), each in a
/// folder put first on a PATH, which pass a scope's words on to this
/// machine's own, whatever its version: told never to expand them where it
/// takes `--expand-environment=`, as 254 and later do, and as they are
/// where it doesn't, as one before 254, which expands nothing in a scope.
library;

import 'dart:io';

import '../../support/executables.dart' show writeExecutable;

/// A PATH with a `systemd-run` first, in [folder], that expands `$` in a
/// scope's command unless told `--expand-environment=no`, as systemd 258
/// and later do: each `${NAME}` in its words becomes NAME's value, none
/// when unset, and each `$$` a `$`, then this machine's own runs them
/// (mechanics only). It reads the options as this package gives them:
/// up to `--` or the first word that isn't one, `-p` with its value.
String expandingSystemdRunPath(String folder) {
  final (:own, :asWritten) = _ownSystemdRun();
  writeExecutable(
    '$folder/systemd-run',
    r'''#!/usr/bin/perl
use strict;
use warnings;
my (@options, $as_written);
while (@ARGV) {
  my $word = $ARGV[0];
  if ($word eq '--') { push @options, shift @ARGV; last }
  last unless $word =~ /^-/;
  shift @ARGV;
  if ($word =~ /^--expand-environment=(.*)$/) { $as_written = $1 eq 'no'; next }
  push @options, $word;
  push @options, shift @ARGV if ($word eq '-p' || $word eq '--property') && @ARGV;
}
unless ($as_written) {
  s#\$(?:\$|\{(\w+)\})#defined $1 ? ($ENV{$1} // '') : '$'#ge for @ARGV;
}
my @own = (OWN);
exec { $own[0] } @own, @options, @ARGV or die "systemd-run: $own[0]: $!\n";
'''
        .replaceFirst('OWN', _perlWords([own, ?asWritten])),
  );
  return '$folder:${Platform.environment['PATH']}';
}

/// A PATH with a `systemd-run` first, in [folder], that refuses
/// `--expand-environment=`, as systemd before 254 does, and passes any
/// other words to this machine's own, which expands none of them
/// (mechanics only).
String systemdRunBefore254Path(String folder) {
  final (:own, :asWritten) = _ownSystemdRun();
  writeExecutable(
    '$folder/systemd-run',
    '#!/bin/bash\n'
        'for word in "\$@"; do\n'
        '  case \$word in --expand-environment*)\n'
        '    echo "systemd-run: unrecognized option \'\$word\'" >&2; exit 1;;\n'
        '  esac\n'
        'done\n'
        'exec $own ${asWritten ?? ''} "\$@"\n',
  );
  return '$folder:${Platform.environment['PATH']}';
}

/// This machine's own `systemd-run`, by its full path, and the switch that
/// tells it to expand nothing, where it takes one: asked with `--version`,
/// which starts nothing.
({String own, String? asWritten}) _ownSystemdRun() {
  final found = Process.runSync('sh', ['-c', 'command -v systemd-run']);
  final own = '${found.stdout}'.trim();
  if (found.exitCode != 0 || own.isEmpty) {
    throw StateError('this machine has no systemd-run');
  }
  const switched = '--expand-environment=no';
  final asked = Process.runSync(own, [switched, '--version']);
  return (own: own, asWritten: asked.exitCode == 0 ? switched : null);
}

/// [words] as perl's single-quoted words, comma-separated.
String _perlWords(List<String> words) => [
  for (final word in words)
    "'${word.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'",
].join(', ');
