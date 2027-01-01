import 'package:serverpod/serverpod.dart';

import '../services.dart';
import 'tries.dart';
import 'units.dart';

/// `ruddr unit` (S79; design page 10, Through Ruddr): a coordinator's
/// units, their files and their handing on. Each call carries the calling
/// agent's token, from its RUDDR_TOKEN, and acts in that chat's team, and
/// returns the CLI's line. Errors are [AgentException]s, as [Units] says.
class UnitsEndpoint extends Endpoint {
  /// `ruddr unit add <member>`, the brief [brief] piped in ([Units.add]);
  /// with [fix], `--fix`, a fix, else a feature (S102). A CLI from before
  /// it adds a feature.
  Future<String> add(
    Session session,
    String token,
    String member,
    String? review,
    String? after,
    String? over,
    String? afterLand,
    bool hold,
    String? item,
    String brief, {
    bool? fix,
  }) => RuddrServices.units.add(
    token,
    member: member,
    brief: brief,
    review: review,
    after: after,
    over: over,
    afterLand: afterLand,
    hold: hold,
    item: item,
    fix: fix ?? false,
  );

  /// `ruddr unit move <unit>` ([Units.move]); with [out], `--out`, its
  /// land taken out of the queue (L276); with [review], `--review`, its
  /// review moved to that member (S395); with [over], `--over`, built
  /// over that unit, or none for `none` (L519). A CLI from before them
  /// moves.
  Future<String> move(
    Session session,
    String token,
    String unit,
    String? after,
    bool first,
    String? to, {
    bool? out,
    String? review,
    String? over,
  }) => RuddrServices.units.move(
    token,
    unit,
    after: after,
    first: first,
    to: to,
    out: out ?? false,
    review: review,
    over: over,
  );

  /// `ruddr unit drop <unit>` ([Units.drop]); with [to], `--to`, the unit
  /// that takes over what others leave to it, or [unbuilt], `--unbuilt`, as
  /// that won't be built (S721). A CLI from before gives neither.
  Future<String> drop(
    Session session,
    String token,
    String unit, {
    String? to,
    bool? unbuilt,
  }) => RuddrServices.units.drop(
    token,
    unit,
    to: to,
    unbuilt: unbuilt ?? false,
  );

  /// `ruddr unit hold <unit>…` ([Units.hold]); with [untilLand],
  /// `--until-land`, held until that unit lands (S428). A CLI from before
  /// it holds until released.
  Future<String> hold(
    Session session,
    String token,
    List<String> units, {
    String? untilLand,
  }) => RuddrServices.units.hold(token, units, untilLand: untilLand);

  /// `ruddr unit release <unit>…`, a parked one's repeat kept as a flag
  /// with [flag] ([Units.release]); a parked one's ruling the words
  /// [ruling] piped in, the settled decision [decision], `--decision`, or
  /// both (L205). A CLI from before them releases with none.
  Future<String> release(
    Session session,
    String token,
    List<String> units,
    bool flag, {
    String? ruling,
    String? decision,
  }) => RuddrServices.units.release(
    token,
    units,
    flag: flag,
    ruling: ruling ?? '',
    decision: decision,
  );

  /// `ruddr unit answer <unit>`, the answer [text] piped in
  /// ([Units.answer]).
  Future<String> answer(
    Session session,
    String token,
    String unit,
    String text,
  ) => RuddrServices.units.answer(token, unit, text);

  /// `ruddr unit show <unit>` ([Units.show]); with [notes], `--notes`, each
  /// step's text whole (S794). A CLI from before it prints them as before.
  Future<String> show(
    Session session,
    String token,
    String unit, {
    bool? notes,
  }) => RuddrServices.units.show(token, unit, notes: notes ?? false);

  /// `ruddr team report [--since <since>]` ([Units.report]; S357).
  Future<String> report(Session session, String token, String? since) =>
      RuddrServices.units.report(token, since);

  /// `ruddr unit next` ([Units.next]).
  Future<String> next(Session session, String token) =>
      RuddrServices.units.next(token);

  /// `ruddr unit done <unit>`, its note [note] piped in ([Units.done]): with
  /// [patch], `--patch`, [report], `--report` (S794), or both, each an
  /// absolute path. A CLI from before S794 gives a patch alone.
  Future<String> done(
    Session session,
    String token,
    String unit,
    String? patch,
    String note, {
    String? report,
  }) => RuddrServices.units.done(token, unit, patch, note, report: report);

  /// `ruddr unit try <path>…`, [paths] the test files and folders as named
  /// from [folder], the one it's called from ([Tries.ask]; S679).
  Future<String> tryTests(
    Session session,
    String token,
    String folder,
    List<String> paths,
  ) => RuddrServices.tries.ask(token, folder, paths);

  /// `ruddr unit try --drop <n>`, the caller's try [number] taken back
  /// ([Tries.drop]; L595).
  Future<String> dropTry(Session session, String token, String number) =>
      RuddrServices.tries.drop(token, number);

  /// `ruddr unit try` with no tests, a coordinator's: its team's tries
  /// ([Tries.list]; S722).
  Future<String> listTries(Session session, String token) =>
      RuddrServices.tries.list(token);

  /// `ruddr unit try --first <n>`, try [number] of a coordinator's team moved
  /// to the front of its line ([Tries.first]; S722).
  Future<String> moveTry(Session session, String token, String number) =>
      RuddrServices.tries.first(token, number);

  /// `ruddr unit ask <unit>`, with `--block` [block], the question [text]
  /// piped in ([Units.ask]).
  Future<String> ask(
    Session session,
    String token,
    String unit,
    bool block,
    String text,
  ) => RuddrServices.units.ask(token, unit, text, block: block);

  /// `ruddr unit findings <unit>`, with `--repeats` [repeats], the findings
  /// [text] piped in ([Units.findings]).
  Future<String> findings(
    Session session,
    String token,
    String unit,
    bool repeats,
    String text,
  ) => RuddrServices.units.findings(token, unit, text, repeats: repeats);

  /// `ruddr unit pass <unit>`, its nits and flags the note [note] piped
  /// in, if any ([Units.pass]; S310), and with `--tests`, [tests], the
  /// absolute path of its reviewer's tests patch (S513). A CLI from before
  /// them passes with neither.
  Future<String> pass(
    Session session,
    String token,
    String unit, {
    String? note,
    String? tests,
  }) => RuddrServices.units.pass(token, unit, note: note ?? '', tests: tests);

  /// `ruddr unit pass <unit>… --in <name> --read <reviewer>`, [units] read by
  /// mail by [reader], which wait to land with [goesInWith], as `the seventh
  /// part`, their note [note] piped in, if any ([Units.passIn]; S1031).
  Future<String> passIn(
    Session session,
    String token,
    List<String> units,
    String goesInWith,
    String reader, {
    String? note,
  }) => RuddrServices.units.passIn(
    token,
    units,
    goesInWith: goesInWith,
    reader: reader,
    note: note ?? '',
  );

  /// `ruddr unit land <unit>…`, the commits' messages [message] piped in
  /// ([Units.land], S80; S227), flags retired (S367); put next with
  /// [first], `--first` (S243), a base with a unit over it taken alone
  /// with [alone], `--alone` (L276), and by pull request with [pr], `--pr`
  /// (S425). A CLI from before them lands in its turn, refuses such a
  /// base, and lands by pull request as its place's settings say.
  Future<String> land(
    Session session,
    String token,
    List<String> units,
    String message, {
    bool? first,
    bool? alone,
    bool? pr,
  }) => RuddrServices.units.land(
    token,
    units,
    message: message,
    first: first ?? false,
    alone: alone ?? false,
    pr: pr ?? false,
  );

  /// `ruddr unit land --stop <unit>`, or `commit` or `nightly`, [named]
  /// ([Units.stopLand]; S905).
  Future<String> stopLand(Session session, String token, String named) =>
      RuddrServices.units.stopLand(token, named);

  /// `ruddr unit land --line <commit>`, [commit] as the repository of
  /// [folder], the one it's called from, names it, each unit's message
  /// [message] piped in ([Units.landLine]; S806), with the text of the file
  /// `--read` names, [reads], and with [dry], `--dry`, only what it lacks.
  Future<String> landLine(
    Session session,
    String token,
    String folder,
    String commit,
    String message, {
    String? reads,
    bool? dry,
  }) => RuddrServices.units.landLine(
    token,
    folder: folder,
    commit: commit,
    message: message,
    reads: reads,
    dry: dry ?? false,
  );

  /// `ruddr unit commit`, the commit's message [message] piped in
  /// ([Units.commit], S227), by pull request with [pr], `--pr` (S425); a
  /// CLI from before it, as its place's settings say.
  Future<String> commit(
    Session session,
    String token,
    String message, {
    bool? pr,
  }) => RuddrServices.units.commit(token, message: message, pr: pr ?? false);
}
