import 'dart:io';

import 'package:ruddr_server/src/languages/languages.dart';

import '../../support/held_programs.dart';

/// The command that starts the tests' language server of sled
/// (fake_language_server.dart), writing its lines to [log]; with
/// [deafToShutdown], one that never answers `shutdown`; with [analyzes],
/// one that analyzes each document it opens for that long, in the
/// background, reporting its work, and with [analysisGate] too, on until
/// that file is there, with [beginsAfter] too, its begin reported that
/// long after the open, and with [oneAnalysis] too, one analysis for every
/// document, as Dart's (L464); with [tokensHeld], one that answers a
/// document's tokens, asked while it holds that text, once the gate file
/// is there; with [logCloses], one that writes each document it closes to [log]; with
/// [logAsks], one that writes each call on a document to it (S160); with
/// [hoversHeld], one that answers a hover on that word once the gate file
/// is there, with [logCancels], one that writes each call cancelled to
/// [log] (S172), and with [highlights], one that marks a word's places,
/// read or written (S198); with [symbols], one that finds its workspace's
/// symbols by name, and with [oddKind] too, the first it finds of a kind
/// that's no number; with [failSymbols], one that fails to give a
/// document's symbols; with [held], one that holds each call of that
/// method while a file of that name stands in its root folder (S198).
List<String> fakeServerCommand(
  String log, {
  bool logCloses = false,
  bool logAsks = false,
  bool logCancels = false,
  bool deafToShutdown = false,
  Duration? analyzes,
  String? analysisGate,
  Duration? beginsAfter,
  bool oneAnalysis = false,
  ({String text, String gate})? tokensHeld,
  ({String word, String gate})? hoversHeld,
  bool highlights = false,
  bool symbols = false,
  bool oddKind = false,
  bool failSymbols = false,
  ({String method, String name})? held,
}) => [
  Platform.resolvedExecutable,
  heldProgramNow('test/languages/support/fake_language_server.dart'),
  '--log',
  log,
  if (logCloses) '--log-closes',
  if (logAsks) '--log-asks',
  if (deafToShutdown) '--deaf-to-shutdown',
  if (analyzes != null) ...['--analyzes', '${analyzes.inMilliseconds}'],
  if (analysisGate != null) ...['--analysis-gate', analysisGate],
  if (beginsAfter != null) ...[
    '--begins-after',
    '${beginsAfter.inMilliseconds}',
  ],
  if (oneAnalysis) '--one-analysis',
  if (tokensHeld != null) ...[
    '--tokens-held',
    tokensHeld.text,
    tokensHeld.gate,
  ],
  if (hoversHeld != null) ...[
    '--hovers-held',
    hoversHeld.word,
    hoversHeld.gate,
  ],
  if (logCancels) '--log-cancels',
  if (highlights) '--highlights',
  if (symbols) '--symbols',
  if (oddKind) '--odd-kind',
  if (failSymbols) '--fail-symbols',
  if (held != null) ...['--held', held.method, held.name],
];

/// Sled, the tests' language: its `.sled` files served by the fake server,
/// which writes its lines to [log]; with [deafToShutdown], one that never
/// answers `shutdown`; with [analyzes], one that analyzes each document it
/// opens for that long, in the background, reporting its work, and with
/// [analysisGate], [beginsAfter] and [oneAnalysis] too, as
/// [fakeServerCommand] says, and with [reportsAnalysis], its language says
/// it reports them (L464); with [tokensHeld], one that answers a
/// document's tokens, asked while it holds that text, once the gate file
/// is there; with [logCloses], one that writes each document
/// it closes to [log]; with [logAsks], one that writes each call on a
/// document to it (S160); with [hoversHeld] and [logCancels], as
/// [fakeServerCommand] says (S172), and [highlights], [symbols],
/// [oddKind], [failSymbols] and [held] too (S198).
Language sledLanguage(
  String log, {
  bool logCloses = false,
  bool logAsks = false,
  bool logCancels = false,
  bool deafToShutdown = false,
  Duration? analyzes,
  String? analysisGate,
  Duration? beginsAfter,
  bool oneAnalysis = false,
  ({String text, String gate})? tokensHeld,
  ({String word, String gate})? hoversHeld,
  bool highlights = false,
  bool symbols = false,
  bool oddKind = false,
  bool failSymbols = false,
  ({String method, String name})? held,
  bool reportsAnalysis = false,
}) => Language(
  id: 'sled',
  extensions: const ['.sled'],
  reportsAnalysis: reportsAnalysis,
  command: fakeServerCommand(
    log,
    logCloses: logCloses,
    logAsks: logAsks,
    logCancels: logCancels,
    deafToShutdown: deafToShutdown,
    analyzes: analyzes,
    analysisGate: analysisGate,
    beginsAfter: beginsAfter,
    oneAnalysis: oneAnalysis,
    tokensHeld: tokensHeld,
    hoversHeld: hoversHeld,
    highlights: highlights,
    symbols: symbols,
    oddKind: oddKind,
    failSymbols: failSymbols,
    held: held,
  ),
);

/// The lines the fake server wrote to [log], none before its first.
List<String> serverLines(String log) =>
    File(log).existsSync() ? File(log).readAsLinesSync() : const [];

/// Whether process [pid] runs: it has a folder in /proc, and isn't a
/// zombie.
bool runs(int pid) {
  final status = File('/proc/$pid/status');
  if (!status.existsSync()) return false;
  try {
    return !status.readAsLinesSync().any(
      (line) => line.startsWith('State:') && line.contains('Z'),
    );
  } on FileSystemException {
    return false;
  }
}
