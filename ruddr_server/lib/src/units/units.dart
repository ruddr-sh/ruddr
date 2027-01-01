import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random, max, min;

import 'package:crypto/crypto.dart' show sha256;
import 'package:ruddr_client/page_kit.dart' show isMarkdownFile;
import 'package:ruddr_client/review_moves.dart';
import 'package:ruddr_client/text_way.dart';
import 'package:serverpod/serverpod.dart'
    show
        Column,
        ColumnOrderingOperations,
        ColumnSelections,
        QueryParameters,
        Session,
        TableRowDatabaseJsonExtension,
        Transaction;

import '../agents/agent_machine.dart' as m;
import '../agents/agent_programs.dart' show programOf;
import '../agents/agent_service.dart' show AgentService, WithSession;
import '../chats/chat_place.dart';
import '../chats/compactions.dart';
import '../decisions/owed_lines.dart';
import '../disk_turns.dart';
import '../generated/protocol.dart';
import '../github/check_end.dart';
import '../machine/disk_writes.dart';
import '../projects/folder_moves.dart' show replaceFile;
import '../projects/repositories.dart' show Repositories;
import '../numbered_rows.dart';
import '../raw_columns.dart';
import '../refusals.dart';
import '../reviews/review_diff.dart' show patchedFilesOf;
import '../rows/rule_rows.dart';
import '../said_duration.dart';
import '../said_time.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../state/state_service.dart';
import '../team/team_service.dart';
import '../tells_in_order.dart';
import '../transcripts/chat_tokens.dart' show RequestTokens;
import 'dealt_here.dart' show elsewhereOf;
import 'finding_kinds.dart';
import 'land_line.dart';
import 'land_place_steps.dart';
import 'land_record.dart';
import 'land_status.dart';
import 'land_steps.dart';
import 'landing.dart';
import 'pinned_tests.dart';
import 'remote_checks.dart';
import 'migration_remake.dart';
import 'packed_patches.dart';
import 'review_worktrees.dart';
import 'team_check.dart';
import 'team_runs.dart';
import 'team_settings.dart';
import 'team_units.dart';
import 'tests_patch.dart';
import 'unit_files.dart';
import 'unit_report.dart';
import 'unit_rows.dart';
import '../serial.dart';
import '../whole_file.dart';
import '../word_list.dart';
import 'wakes.dart';

/// A step written with a unit's row: its kind, who took it, its text, its
/// patch's sha256, and a done's base and the units it was checked over
/// ([UnitStep.base], [UnitStep.over]); its round, null for the row's.
typedef _Step = ({
  UnitStepKind kind,
  String by,
  int? round,
  String? text,
  String? patchSha,
  String? base,
  List<String>? over,
});

/// A line written with a unit's row, owed to chat [chatId]: a member's, or
/// with [wakes] its coordinator's wake.
typedef _Line = ({int chatId, String line, bool wakes});

/// What the start's sweep and a chat's delete read of a land's row
/// (S613): the columns they use, and of its place its folder alone, never
/// the whole row, whose place, checks and entries each row's decode cost
/// (S597; S605).
typedef _LandRow = ({
  int id,
  String key,
  int coordinatorChatId,
  String folder,
  List<int> units,
  LandPhase phase,
  DateTime? endedAt,
  int? splitOf,
  String? half,
  bool deleted,
});

/// Where a team's units are checked and land ([Units._placeOf], S134): its
/// project's name; how they land; the folder whose HEAD a done is checked
/// at and a review made at, whose repository a land is made in and whose
/// branch it moves, where its after-land script runs, and those words of
/// it; and the team the settings name, null for none: its name, its
/// worktree as they name it, its branch, and whether it names a check of
/// its own (S582).
typedef _Place = ({
  String? project,
  ProjectLand? land,
  String folder,
  String head,
  ({String name, String named, String branch, bool check})? team,
});

/// What stays as it was in [holder], the tree that has a land's branch, as the
/// land's files came there (S883): the files you changed there ([yours]), and
/// the submodules that couldn't go to their new commits ([links]).
typedef _Behind = ({String holder, Set<String> yours, Set<String> links});

/// A land of units whose files didn't all come to the tree that has its
/// branch (S689), and those of them, from the repository's top, that your
/// commit reads apart: [files], against what they were before it, as the
/// index never had them since, or lacks its change in them; [left], those
/// of them the index has as they were then, no change of yours; and
/// [back], those the index took from it, and you staged as they were
/// before it since.
typedef _Unbrought = ({
  UnitLand land,
  List<String> files,
  List<String> left,
  List<String> back,
});

/// What a land's check again checks (S469; S456): its [project]'s check
/// or not, and its [parts] by their names, each with its check and its
/// tests; null for each part its patches touch.
typedef _Chosen = ({bool project, Set<String>? parts});

/// A check again that checks nothing (S469).
const _Chosen _noneChosen = (project: false, parts: <String>{});

_Step _stepOf(
  UnitStepKind kind,
  String by, {
  int? round,
  String? text,
  String? patchSha,
  String? base,
  List<String>? over,
}) => (
  kind: kind,
  by: by,
  round: round,
  text: text,
  patchSha: patchSha,
  base: base,
  over: over,
);

/// A coordinator's team through Ruddr (S79; design page 10, The team
/// through Ruddr): its units, each with its brief, its place in its
/// member's queue and its status, and their handing on, as `ruddr unit`
/// drives them.
///
/// A unit's brief is a file ([UnitFiles]), its text alone; what it is and
/// where it stands are its `team_unit` row's, with a `unit_step` row for
/// each step, and no file copies them (team/p7 C): a member reads its
/// queue through `ruddr unit next` and `show`. A
/// member is handed its next unit once it rests with none in hand, its
/// transcript marking its turn's end (SPEC §22): the team's settings
/// compact it first when they say so ([TeamSettings]), then its line goes.
/// A done goes to its reviewer the same way, its worktree made and the
/// patches of the chain it's built over applied, then its own
/// ([ReviewWorktrees]); findings go
/// back to its member at once; a light unit's done goes to the
/// coordinator. What needs the coordinator wakes it: a pass, a light
/// unit's done, a question, a block, a third round and each after it, a
/// repeat's park, a stall, and an implementer that rests with nothing it
/// can start (S439); the wakes that come within [gather] of the first go
/// as one.
///
/// The lines go as your notes do ([OwedLines]): typed into the chat's
/// agent; each `unit_line` row keeps
/// whether its line went, across a restart too. A unit's row, its steps,
/// the lines they owe and its item's line in the coordinator's state are
/// written in one transaction, so a restart finds all of them or none, and
/// a line goes only once its item says it.
///
/// The units' lock holds what's kept in memory and its one write to the
/// database (S599; S613): a file read, a folder removed, git, a process
/// stopped and a role's read come before it or after it, so another
/// unit's verb never waits for them.
final class Units implements OwedLines, TeamUnits {
  Units({
    required this.withSession,
    required this.team,
    required this.files,
    required this.settings,
    ReviewWorktrees? worktrees,
    Landing? landing,
    this.compactor,
    StateService? state,
    this.gather = const Duration(minutes: 1),
    this.freshWait = const Duration(minutes: 5),
    UnitRows? held,
    DiskTurns? disk,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : worktrees = worktrees ?? ReviewWorktrees(),
       landing = landing ?? Landing(),
       _units = held ?? UnitRows(),
       disk = disk ?? DiskTurns(),
       _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _timerAt = timer ?? serverTimer,
       _log = log ?? ((_) {}) {
    this.state = state;
    // A patch built over a sibling's migration that the sibling's land
    // made again is judged over that migration as its land replaced it
    // (S496), and over a round of its base that another took the place of,
    // as that round wrote it (S719).
    this.worktrees.remakes.replaced = _replacedDefinition;
  }

  final WithSession withSession;

  /// Who calls, and the names of the caller's team (SPEC §20).
  final TeamService team;

  /// The briefs, the queues and the patches.
  final UnitFiles files;

  /// The team's workflow: its lanes, its members' defaults, its compaction
  /// and its stall.
  final TeamSettings settings;

  final ReviewWorktrees worktrees;

  /// A land's git and its commands (S80).
  final Landing landing;

  /// What the lands and the nightlies run now (S905): each is waited for to
  /// its end, told once its log says nothing new for an hour, and stopped as
  /// its coordinator asks ([stopLand]).
  late final runs = TeamRuns(
    landing: landing,
    takesBack: _quietTakenBack,
    now: _now,
    timer: _timer,
    log: _log,
  );

  /// What the nightly that runs now of the project named so runs with, for
  /// its stop (S905; [stopLand]); null for none that runs. Set by
  /// [Nightlies], as they're made after the units. Without it, none runs.
  LandFiles? Function(String project)? nightlyOf;

  /// The lands' turn with what's tidied at rest (S863), the old patches' packing
  /// among it: that runs beside no land, nor beside a backup, which reads them.
  final DiskTurns disk;

  /// What tells a member rests, compacts it, and gives its context; set by
  /// `run` before [follow], as it's made after the decisions. Without it, a
  /// member rests once its agent takes typing, and none is compacted.
  Compactor? compactor;

  /// The coordinators' state, whose item a unit's `--item` names, and
  /// whose state carries its land queue ([stateLandsOf], S367); set by
  /// `run` before [follow]. Without it, no item is written.
  StateService? get state => _state;
  set state(StateService? state) {
    _state = state;
    state?.landsOf = stateLandsOf;
  }

  StateService? _state;

  /// The agents' asks to be woken (S157), a land's fired in the
  /// transaction of the step that ends it; set by `run` before [follow].
  /// Without it, none fires.
  Wakes? wakes;

  /// The caller's settled decision as a ruling, from its token and the
  /// decision's id (L205; DecisionService.ruling), which `release
  /// --decision` carries to a parked unit's member; set by `run`, as the
  /// decisions are made after the units. Without it, `--decision` is
  /// refused.
  Future<String> Function(String token, String decision)? rulingOf;

  /// The settled rules as rows (S372), which a brief's `Builds:` line
  /// names, and its unit's land marks landed; set by `run`, as they're made
  /// after the decisions. Without them, a brief's `Builds:` line is read
  /// for none.
  RuleRows? rows;

  /// A page's file and the ids of its settled decisions, as `misses/p1`,
  /// by its place ([ChatPlace.place]) and its topic, null for no page
  /// there (S373; PageService.settledOf), which a land reads to tell the
  /// coordinator once a page's units have all landed ([_auditsAfter]);
  /// set by `run`, as the decisions are made after the units. Without it,
  /// no land tells.
  ({String file, Set<String> settled})? Function(int place, String topic)?
  pageOf;

  /// A chat's requests, each one's tokens and when, by its id (S357;
  /// TranscriptService.tokens), which `ruddr team report` gives each
  /// unit's rounds by member; set by `run`. Without it, none show.
  Future<List<RequestTokens>> Function(int chatId)? tokensOf;

  /// How long the coordinator's wakes wait for those that come with them.
  final Duration gather;

  /// How long a handing on waits for its member's fresh start to rest
  /// ([_startFresh]); its compaction waits for its record's end alone.
  final Duration freshWait;

  final DateTime Function() _now;

  /// Makes the timers of the units' waits, as the gather's: [Timer.new]'s
  /// unless given.
  final Timer Function(Duration duration, void Function() callback) _timer;

  /// Makes the stall's, which is due at a time: [serverTimer]'s unless given.
  final Timer Function(Duration duration, void Function() callback) _timerAt;
  final void Function(String message) _log;

  AgentService get agents => team.agents;

  /// The units, by their rows' ids, and by what they're looked for by: new
  /// ones, unless given.
  final UnitRows _units;

  /// The lines not told yet, by their rows' ids.
  final _lines = <int, UnitLine>{};

  /// What a land or a drop asks a member to remove (L228), by its chat's
  /// id, while it waits for the hand-off coming next, which carries it as
  /// its first line ([_hand]): held here alone, never written until then,
  /// so a restart in between loses it.
  final _carried = <int, List<(TeamUnit, String)>>{};

  /// The units whose last step was a question or a block: they wait on the
  /// coordinator, and stall for none.
  final _asking = <int>{};

  /// The commit each landed unit landed as, by its row's id, as its landed
  /// step says, for its item's line.
  final _landedAs = <int, String>{};

  /// The decisions each unit neither landed nor dropped names in its brief
  /// by their codes ([decisionsCoded]), by its row's id, which the audits
  /// of a land's end read ([_auditsAfter]): kept as it's added, from the
  /// brief it's given, and read from the briefs as the units start, as a
  /// brief changes only through Ruddr (S613), so a land's end reads no
  /// file under the units' lock.
  final _coded = <int, List<String>>{};

  /// The units whose last park waits on their coordinator, by their rows'
  /// ids, as their last parked steps say ([_parkedAtCoordinator]; S310),
  /// whatever they are now: a hold between keeps it, so the park the hold's
  /// release brings back waits there still. Never by their rounds: one a
  /// repeat parked at its fourth round before S310 waits on the owner
  /// still.
  final _atCoordinator = <int>{};

  final _owed = TellsInOrder<int>();

  /// Each unit as it's written, for a team's review (S131): told after
  /// its write, never inside it.
  final _unitChanges = StreamController<TeamUnit>.broadcast();

  /// Each coordinator's timer for its gathered wakes.
  final _gathers = <int, Timer>{};

  /// The members being handed their next now, and those looked at again
  /// once it's done.
  final _handing = <int>{};
  final _again = <int>{};

  /// The hands under way ([_hand]), each until it ends, done or failed,
  /// which [close] waits for (L335): git may still be making a review's
  /// worktree in the coordinator's repository.
  final _hands = <Future<void>>{};

  /// Since when each member chat rests with nothing of its own running in
  /// the background, as last seen: its stall counts from then (S297, d1).
  final _restingSince = <int, DateTime>{};

  /// The member chats seen waiting on what they recorded at the stall's
  /// last look (S297): one that waits no more rests from then on, for its
  /// stall.
  final _waiting = <int>{};

  /// Since when each member chat has had no unit in hand with its next one
  /// to hand, as last seen: the stall of a unit waiting for its hand counts
  /// from then at the earliest (S360).
  final _freeSince = <int, DateTime>{};

  /// The implementers that rest with nothing they can start, as their
  /// coordinators were told (S439), by their chats: each one's wake, kept
  /// in its row ([UnitLine.idleChatId]) until its next hand clears it
  /// ([_write]), so a stretch wakes its coordinator once, a restart's look
  /// included. A hand that comes while its wake still gathers deletes it:
  /// it tells of a stretch that ended.
  final _idleWakes = <int, UnitLine>{};

  /// Since when the next stall of each member that rests counts, of the
  /// units it has in hand or is handed next: it's due the settings' stall
  /// after, and [_stallTimer] stands on the soonest ([_timeStalls]; S711).
  final _stallsFrom = <UnitMember, DateTime>{};

  /// Whether the settings gave no stall when the stalls were last timed, or
  /// they never were: every member's is timed at the next.
  var _untimed = true;

  Timer? _stallTimer;
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _writes = Serial('units');

  /// The team settings' writes, one after another, in the order their
  /// renames came, outside the units' lock (S599; [renameMember]).
  final _settingsWrites = Serial('team settings');
  var _closed = false;

  /// The lands not ended, by their keys, the first called first (S164):
  /// the queue, and those running, which the server, started again,
  /// takes up where they stood. A unit lands now while one holds it, and
  /// waits for its land while one that holds it has committed. A land is
  /// known by its key alone, never by its row's id, which a row made after
  /// its delete may take again. Each change tells its coordinator's state
  /// its queue may have moved ([_landsMoved], S367).
  late final _open = _OpenLands(_landsMoved, _landLeft);

  /// Keeps the key of [land], which left the open lands without landing,
  /// with its names and the parts it touched, while an open land was
  /// checked over it (S456): those go back without it as the lands are
  /// next handed on ([_overLeft]). One that waited for the lands ahead of
  /// it, unchecked, waits no more ([_waitsFor]).
  void _landLeft(UnitLand land) {
    _waitsFor.remove(land.key);
    _triesItself.remove(land.key);
    if (!_open.values.any(
      (each) => each.checksOver?.contains(land.key) ?? false,
    )) {
      return;
    }
    _left[land.key] = (names: _landNames(land), parts: _partsOf(land).toSet());
    if (!_closed) _run(_dispatch);
  }

  /// The coordinators whose land queue may have moved since their state
  /// was last told ([_landsMoved]).
  final _landsMoving = <int>{};

  /// Tells coordinator [chatId]'s state its land queue may have moved
  /// (S367; [StateService.landsMoved]), once for all the changes of the
  /// step that moved it: as each land is queued, taken, saved, ended,
  /// split or moved.
  void _landsMoved(int chatId) {
    onLands?.call();
    // A unit that starts after a land waits for that land's end too
    // ([_landEnding]).
    _units.touchWaiting(chatId);
    if (!_landsMoving.add(chatId) || _landsMoving.length > 1) return;
    scheduleMicrotask(() {
      final moved = [..._landsMoving];
      _landsMoving.clear();
      for (final chatId in moved) {
        state?.landsMoved(chatId);
        if (!_landMoves.isClosed) _landMoves.add(chatId);
      }
    });
  }

  /// Coordinator [chatId]'s land queue as its state draws it (S367;
  /// state.md, Today and Next: the coordinator's lane holds it, and To land
  /// lists it), in the queue's order ([_byTurn]): the lands under way
  /// first, then those that wait their turn; each with its units, whether
  /// its check is under way, its commit after it included, and since
  /// when, and when it was queued. A land whose delete began is none.
  List<StateLand> stateLandsOf(int chatId) => [
    for (final land in _open.values.toList()..sort(_byTurn))
      if (land.coordinatorChatId == chatId && land.deletedAt == null)
        _stateLandOf(land),
  ];

  /// [land] as its coordinator's state draws it ([stateLandsOf]).
  StateLand _stateLandOf(UnitLand land) {
    // One by pull request waits its turn as its head is checked here (S885).
    final here = switch (land.pullRequest) {
      LandPullRequest(here: true, :final startedAt?, greenAt: null) =>
        startedAt,
      _ => null,
    };
    final checking = switch (land.phase) {
      LandPhase.checking || LandPhase.committing => true,
      _ => here != null,
    };
    return StateLand(
      key: land.key,
      units: [
        for (final id in land.units)
          if (_units[id] case final unit?)
            StateLandUnit(name: unit.name, title: unit.title, kind: unit.kind),
      ],
      checking: checking,
      checkingAt: checking ? land.checkingAt ?? here : null,
      quietSince: land.worktree == null
          ? null
          : runs.quietSince(_checkFiles(land).run),
      queuedAt: land.queuedAt,
    );
  }

  /// The end of each open land's count in its folder (S129), which a
  /// rename waits for, by its key.
  final _counted = <String, Completer<void>>{};

  /// Completes once the start's cleanup of the deleted lands and their
  /// leftovers ended ([_deleteGone]), or the units closed: a land called
  /// waits for it, so the cleanup's rows are never older than a land
  /// (S164).
  final _cleaned = Completer<void>();

  /// The lands its checkers took (S280), by their keys, each with the
  /// checker's name: from the moment one took it, under the units' lock,
  /// to its check's pass, or its end, or its way back to the queue to
  /// check again. Under way, so a move can't move it while its check is
  /// made ready (S243), and its checker takes no other meanwhile. Once its
  /// check passed, it waits to commit off the checkers ([_toCommitNow];
  /// S456), its checker free to take the next.
  final _taken = <String, String>{};

  /// The checks here of the heads of lands by pull request (S885), by their
  /// lands' keys, from the moment a checker took one to its end. Apart from
  /// [_taken]: such a land waits its turn in the queue, or is at its turn, as
  /// its head is checked, as it does while GitHub's CI runs.
  final _pullChecks = <String, _PullCheck>{};

  /// What each checker's host said when last asked whether that checker
  /// takes a land (S281; [_hostTakes]), and when, by the checker
  /// ([_askKey]), as two checkers sharing a host may each have a rule of
  /// their own: an answer that it takes one goes with the land it took.
  final _hostSaid = <String, ({HostSaid said, DateTime at})>{};

  /// What each checker on another machine's host answered when last
  /// asked, as logged, by the checker ([_askKey]; S281): whether it took a
  /// land, or why it took none (S438; [HostAnswer]); a change is logged
  /// once.
  final _hostAnswered = <String, HostAnswer>{};

  /// The checkers whose hosts are asked now ([_askKey]; S281).
  final _hostsAsked = <String>{};

  /// What asks each checker's host again, once [hostAskEvery] passed,
  /// while it took no land ([_askKey]; S281).
  final _hostAgain = <String, Timer>{};

  /// How long a host's answer holds (S281): one that takes no land is
  /// asked again once it passed, while a land waits that it would take.
  static const hostAskEvery = Duration(minutes: 1);

  /// What runs for the lands now (S280): their checks and the commits'
  /// run ([_runCommits]); and what completes once none runs.
  var _running = 0;
  Completer<void>? _idle;

  /// Whether the commits' run runs now (S280).
  var _commitsRun = false;

  /// Whether the lands stopped at one they couldn't write (S164): none
  /// starts till the next land is called, or the server starts again.
  var _stuck = false;

  /// The keys of the lands held back from their commits (S280;
  /// [_heldBack]), each logged once as it's held.
  final _held = <String>{};

  /// The lands that ended without landing, by their keys, with their names
  /// and the parts they touched (S456; [_OpenLands]), while an open land
  /// names them among those it was checked over: each such land goes back
  /// without them ([_overLeft]).
  final _left = <String, ({List<String> names, Set<String> parts})>{};

  /// The keys of the lands whose check starts again at the queue's front
  /// once it stopped, as a land it was checked over left (S456;
  /// [_overLeft]): their checks ([_landChecked]) take them back.
  final _restarts = <String>{};

  /// The stop of each check that starts again, by its land's key (S456),
  /// which its land waits for before it goes back, so nothing of it runs
  /// in its worktree as the next is made there.
  final _stops = <String, Future<void>>{};

  /// The keys of the lands checked that go back to check again without a
  /// land they were checked over (S456; [_checksAgainWithout]).
  final _sendingBack = <String>{};

  /// What each land whose check failed over lands that hadn't passed yet
  /// waits on, by its key (S456; [_failureWaits]): done once each of them
  /// passed, or one left, as [_dispatched] finds it.
  final _failing = <String, Completer<void>>{};

  /// The lands whose patches apply on their branch's tip but not over the
  /// lands under way ahead of them, by their keys, each with those lands'
  /// keys and the tip it applied on (S456): unchecked, they wait in the
  /// queue till those ended ([_pick]).
  final _waitsFor = <String, ({Set<String> keys, String? tip})>{};

  /// The key of the land whose commits run now (S456; [_commitRun]).
  String? _committingNow;

  /// The lands whose commit moved their branch, by their keys, till the
  /// lands that wait on it were tried on its new tip (S443; [_triedOn]):
  /// no checker takes a land on that branch meanwhile ([_pick]).
  final _moving = <String, UnitLand>{};

  /// How many lands started their commits since the server started
  /// (S599): a check that read its tip before one did reads it again
  /// ([_tipRead]).
  var _movesStarted = 0;

  /// The lands whose commits run now, outside the units' lock, by their
  /// keys, each with what's done once they ended, from their start to
  /// their branch moved and their units marked landed, or to their failure
  /// (S599): a check of a land on that branch reads its tip once they
  /// ended ([_tipRead]).
  final _branchMoves = <String, ({UnitLand land, Completer<void> ended})>{};

  /// What waits for a change of an open land's row, or its end, by its key
  /// (S689; [_changeOf]).
  final _landChanges = <String, Completer<void>>{};

  /// The keys of the lands a checker took whose check hasn't read their
  /// branch's tip yet (S456; [_landChecked]).
  final _unread = <String>{};

  /// The lands a checker took before a land's commit moved their branch,
  /// whose check reads the tip it made, by their keys, each with the tip
  /// it moved from (S456): S443's try passes them by, as their checker
  /// has them, so each tries itself on the tip it reads, as S443 would
  /// have ([_landChecked]). So does each that waited for the lands ahead
  /// of it, unchecked, once they ended ([_waitsOver]), as its checker had
  /// it still as one of them moved its branch.
  final _triesItself = <String, String?>{};

  /// The lands landed whose parts' after-steps are still to run or end
  /// (S227), by their keys: they run one at a time, the first landed
  /// first, beside the lands after them ([_runSteps]).
  final _stepping = <String, UnitLand>{};

  /// The after-steps' run, done once none is left, or it stopped at one
  /// it couldn't write.
  var _steps = Future<void>.value();
  var _stepsRun = false;

  /// The start's delete of what deleted coordinators' lands left (S164),
  /// which [close] waits for.
  var _gone = Future<void>.value();

  /// Completes once the units close: a land's wait ends then, and it
  /// writes nothing more (S164).
  final _closing = Completer<void>();

  /// A unit's name, as its brief's first line gives it: `S79`, `A71`.
  static final _name = RegExp(r'^[A-Za-z]+[0-9]+[a-z]?$');

  /// A word that may be a unit's name, in a `Leaves:` line (S373): never
  /// a part of a decision's id, as `r3` or `p1` in `state-r3/p1`.
  static final _unitWord = RegExp(
    r'(?<![\w/-])[A-Za-z]+[0-9]+[a-z]?(?![\w/-])',
  );

  /// A brief's first line: `- **S79. Its title**`, `# S79. Its title` or
  /// `S79. Its title`.
  static final _briefLine = RegExp(
    r'^\s*(?:[-*+]\s+)?(?:#+\s+)?(\*\*)?([A-Za-z]+[0-9]+[a-z]?)\.\s+(.+)$',
  );

  @override
  Stream<int> get owed => _owed.stream;

  /// Reads the units neither landed nor dropped, the lines not told yet, the
  /// implementers told resting with nothing to start (S439), and the lands
  /// not ended, with the units over that one of these names. The rest comes
  /// after ([whole]).
  Future<void> start() async {
    final (
      units,
      lines,
      idle,
      asking,
      parked,
      lands,
      stepping,
    ) = await withSession((
      session,
    ) async {
      // The index of what landed mended first, in the start's own read of
      // its rows (S597; S730).
      await DiskWrites.atStart(
        () => session.db.transaction(
          (transaction) => _mendIndex(session, transaction: transaction),
        ),
      );
      // The few rows of each table it keeps, found by their indexes (S730).
      final idleIds = await _idsBy(session, _idleLines);
      final parkedIds = await _idsBy(session, _parkedSteps);
      final openIds = await _idsBy(session, _openLands);
      final steppingIds = await _idsBy(session, _steppingLands);
      final lines = await UnitLine.db.find(
        session,
        where: (t) => t.toldAt.equals(null),
        orderBy: (t) => t.id,
      );
      final lands = await UnitLand.db.find(
        session,
        where: (t) => t.id.inSet(openIds),
        orderBy: (t) => t.id,
      );
      // Its after-steps to run or end, once landed (S227).
      final stepping = await UnitLand.db.find(
        session,
        where: (t) =>
            t.id.inSet(steppingIds) &
            t.phase.equals(LandPhase.landed) &
            t.stepsEndedAt.equals(null),
        orderBy: (t) => t.id,
      );
      return (
        await _openAndNamed(session, {
          for (final line in lines) ?line.unitId,
          for (final land in [...lands, ...stepping]) ...land.units,
        }),
        lines,
        await UnitLine.db.find(
          session,
          where: (t) => t.id.inSet(idleIds),
          orderBy: (t) => t.id,
        ),
        // What's kept of the steps, no other's words read (S723): the units
        // whose last step asks, then what parked each.
        await session.db.unsafeQuery(_askingLast),
        await UnitStep.db.find(
          session,
          where: (t) => t.id.inSet(parkedIds),
          orderBy: (t) => t.id,
        ),
        lands,
        stepping,
      );
    });
    _whole = null;
    _isWhole = false;
    _jobsByParts.clear();
    _landedAs.clear();
    _open
      ..clear()
      ..addAll({for (final land in lands) land.key: land});
    _stepping
      ..clear()
      ..addAll({for (final land in stepping) land.key: land});
    _units
      ..clear()
      ..addAll({for (final unit in units) unit.id!: unit});
    await _codedAgain();
    await _leftBefore(lands);
    _lines
      ..clear()
      ..addAll({for (final line in lines) line.id!: line});
    _idleWakes
      ..clear()
      ..addAll({for (final line in idle) line.idleChatId!: line});
    _asking
      ..clear()
      ..addAll([for (final row in asking) row.first! as int]);
    final parkedBy = <int, String?>{
      for (final step in parked) step.unitId: step.text,
    };
    _atCoordinator
      ..clear()
      ..addAll([
        for (final unit in units)
          if (parkedBy[unit.id] == _parkedAtCoordinator) unit.id!,
      ]);
    await _settleFormerWakes();
  }

  /// What's over (S1040; startup.md, *What's over is read after what isn't*):
  /// the units landed or dropped, the commit each landed as, and what the last
  /// lands' runs were dealt (S733). It's read once the chats' list is out, or as
  /// soon as something asks for it, which waits for this read alone, and one
  /// asked for by its name for its own ([_shown]): before it, [_units] has the
  /// units open, and those they, an open land or a line not told yet name
  /// ([_openAndNamed]).
  @override
  Future<void> get whole => _whole ??= _readOver();
  Future<void>? _whole;

  /// Whether [whole] is read.
  var _isWhole = false;

  Future<void> _readOver() async {
    final List<TeamUnit> over;
    final List<List<Object?>> landed;
    final Map<String, int> dealt;
    try {
      (over, landed, dealt) = await withSession(
        (session) async => (
          await TeamUnit.db.find(
            session,
            where: (t) => t.status.inSet(_overStatuses),
            orderBy: (t) => t.id,
          ),
          await session.db.unsafeQuery(_landedSteps),
          await _lastDealt(session),
        ),
      );
    } on Object {
      // Whoever asks next has it read again.
      _whole = null;
      rethrow;
    }
    _units.joined(over);
    _landedAs.addAll({
      for (final row in landed) row[0]! as int: row[1]! as String,
    });
    // What a run read meanwhile was dealt is newer.
    _jobsByParts.addAll({...dealt, ..._jobsByParts});
    _isWhole = true;
  }

  /// Team [teamId]'s unit named [name], its case aside, to be shown: read by
  /// itself where those over aren't yet ([whole]). Throws as [_unitIn].
  Future<TeamUnit> _shown(int teamId, String name) async {
    if (!_isWhole && _named(teamId, name) == null) {
      _units.joined([
        ?await withSession(
          (session) => TeamUnit.db.findFirstRow(
            session,
            where: (t) =>
                t.coordinatorChatId.equals(teamId) & t.name.ilike(name),
          ),
        ),
      ]);
    }
    return _unitIn(teamId, name);
  }

  /// Done once [whole] is, asked again while the database refuses it, or once the
  /// units close.
  Future<void> _untilWhole() async {
    while (!_closed) {
      try {
        return await whole;
      } on Object catch (error) {
        if (_closed) return;
        _log('could not read the units that are over: $error');
      }
      final again = Completer<void>();
      final timer = _timer(_wholeAgain, again.complete);
      await Future.any([again.future, _closing.future]);
      timer.cancel();
    }
  }

  static const _wholeAgain = Duration(seconds: 10);

  static const _overStatuses = {UnitStatus.landed, UnitStatus.dropped};

  /// The units neither landed nor dropped, and those over that they're looked at
  /// with: the ones [named] by an open land or a line, by their rows' ids, and
  /// the ones an open unit starts after the land of, waits for or is built over,
  /// as far as [_overChain] goes.
  static Future<List<TeamUnit>> _openAndNamed(
    Session session,
    Set<int> named,
  ) async {
    final found = {
      for (final unit in await TeamUnit.db.find(
        session,
        where: (t) => t.status.notInSet(_overStatuses) | t.id.inSet(named),
      ))
        unit.id!: unit,
    };
    String keyOf(int teamId, String name) => '$teamId ${name.toLowerCase()}';
    final asked = <String>{
      for (final unit in found.values) keyOf(unit.coordinatorChatId, unit.name),
    };
    var from = found.values.toList();
    while (true) {
      final wanted = <int, Set<String>>{};
      for (final unit in from) {
        for (final name in [
          if (unit.status != UnitStatus.landed || UnitRows.isReport(unit))
            ?unit.overUnit,
          if (!UnitRows.isOver(unit)) ...[?unit.afterLand, ?unit.heldUntil],
        ]) {
          if (asked.add(keyOf(unit.coordinatorChatId, name))) {
            (wanted[unit.coordinatorChatId] ??= {}).add(name);
          }
        }
      }
      if (wanted.isEmpty) break;
      from = [
        for (final MapEntry(key: teamId, value: names) in wanted.entries)
          ...await TeamUnit.db.find(
            session,
            where: (t) =>
                t.coordinatorChatId.equals(teamId) &
                [
                  for (final name in names) t.name.ilike(name),
                ].reduce((a, b) => a | b),
          ),
      ];
      found.addAll({for (final unit in from) unit.id!: unit});
    }
    return found.values.toList()..sort((a, b) => a.id!.compareTo(b.id!));
  }

  /// Reads, as the units start, the decisions each unit neither landed nor
  /// dropped names in its brief by their codes, into [_coded] (S613): the
  /// briefs at once, before any land's end reads them. A brief that's gone
  /// names none, as its read at a land's end found before.
  Future<void> _codedAgain() async {
    _coded.clear();
    final open = [
      for (final unit in _units.values)
        if (!_isOver(unit)) unit,
    ];
    final briefs = await Future.wait([
      for (final unit in open)
        files.readBrief(unit.coordinatorChatId, unit.name),
    ]);
    for (final (at, unit) in open.indexed) {
      _coded[unit.id!] = decisionsCoded(briefs[at] ?? '');
    }
  }

  /// Keeps, in [_left], each land one of [open] was checked over that
  /// ended without landing before this start (S456; S164): a restart that
  /// came between its end and the open land's going back without it, as
  /// [_left] is kept in memory alone, leaves that to its row, which never
  /// moved its branch; or to its having none, as one taken out of the queue
  /// is deleted (S670; [_deleteLand]): what it touched isn't known then, so
  /// it counts as each part of those over it, and one that had landed
  /// before its delete only has them checked once more. The lands are next
  /// handed on from there ([_overLeft]).
  Future<void> _leftBefore(List<UnitLand> open) async {
    _left.clear();
    final keys = {
      for (final land in open)
        for (final key in land.checksOver ?? const <String>[])
          if (!_open.containsKey(key)) key,
    };
    if (keys.isEmpty) return;
    final ended = await withSession(
      (session) => UnitLand.db.find(session, where: (t) => t.key.inSet(keys)),
    );
    for (final land in ended) {
      keys.remove(land.key);
      if (land.movedAt != null) continue;
      _left[land.key] = (
        names: _landNames(land),
        parts: _partsOf(land).toSet(),
      );
    }
    for (final key in keys) {
      _left[key] = (
        names: const ['a land deleted since'],
        parts: {
          for (final land in open)
            if (land.checksOver?.contains(key) ?? false) ..._partsOf(land),
        },
      );
    }
  }

  /// Settles the wakes a server before S370 asked, which it kept in memory
  /// alone: its migration marks at the epoch each unit not over whose
  /// holder was paused as that server stopped. Each such unit that
  /// server's look asked to wake its holder for, as [_consider] asks it
  /// ([_wasWoken]), keeps a mark, as of this start; the others' marks go.
  Future<void> _settleFormerWakes() async {
    final former = [
      for (final unit in _units.values)
        if (unit.wokeAt?.millisecondsSinceEpoch == 0) unit,
    ];
    if (former.isEmpty) return;
    final at = _now().toUtc();
    final settled = [
      for (final unit in former)
        unit.copyWith(wokeAt: _wasWoken(unit) ? at : null),
    ];
    // In one batch, none read back (S599).
    await withSession(
      (session) => session.db.transaction(
        (transaction) => TeamUnit.db.update(
          session,
          settled,
          columns: (t) => [t.wokeAt],
          transaction: transaction,
          noReturn: true,
        ),
      ),
    );
    for (final unit in settled) {
      _units[unit.id!] = unit;
    }
  }

  /// Whether [_consider] asks to wake [unit]'s holder for it while that
  /// one is paused: its line is the first owed to it, or, with nothing in
  /// its hand, it's the one handed to it next.
  bool _wasWoken(TeamUnit unit) {
    final name = _holderOf(unit);
    if (name == null) return false;
    if (unit.handedAt != null) {
      final line = _lines.values
          .where((line) => line.unitId == unit.id && !line.wakes)
          .firstOrNull;
      return line != null && _lineOwed(line.chatId, name)?.id == unit.id;
    }
    final teamId = unit.coordinatorChatId;
    return _inHandOf(teamId, name) == null &&
        _nextToHand(teamId, name)?.id == unit.id;
  }

  /// Follows the members as they rest, and the lines owed: each member's
  /// next is handed once it rests, and the wakes kept go once gathered,
  /// from when the server's state is whole ([AgentService.ready], S216): a
  /// member's rest is its record's as hc runs it. Nothing is written
  /// again: what a unit is and where it stands, its item included, came
  /// with its rows ([_write]). The lands a stop left open go on once the
  /// rows are read. None of it before [after], when given: a hand is a write,
  /// which has what's over read first ([_locked]; S1040).
  Future<void> follow({Future<void>? after}) async {
    try {
      await agents.loaded;
    } on Object {
      if (!_cleaned.isCompleted) _cleaned.complete();
      return;
    }
    if (after != null) await after;
    if (_closed) return;
    unawaited(_followMembers());
    await _untilWhole();
    if (_closed) return;
    // What a deleted coordinator's lands left goes first, then the lands a
    // stop left open go on from where they stood (S164).
    await (_gone = _deleteGone());
    if (!_cleaned.isCompleted) _cleaned.complete();
    if (_closed) return;
    for (final land in _open.values) {
      _count(land);
    }
    await _resumed();
    _runSteps();
  }

  /// The members' rests and the lines owed, followed once the server's
  /// state is whole ([follow]).
  Future<void> _followMembers() async {
    if (_closed) return;
    void follow<T>(Stream<T> events, void Function(T event) onEvent) =>
        _subscriptions.add(agents.followWhole<T>(events, onEvent));
    follow(agents.chatChanges, (change) => _soon(change.chat.id!));
    follow(agents.watchFleet(), (event) {
      if (event.agent?.chatId case final chatId?) _soon(chatId);
    });
    follow(agents.lanesAnswered, (agentId) {
      if (agents.chatIdOfAgent(agentId) case final chatId?) _soon(chatId);
    });
    // Its record's moves: whether it rests is its record's now (S168),
    // which takes hc's word after the fleet shows it.
    follow(agents.moved, (event) => _soon(event.chatId));
    if (compactor case final compactor?) {
      follow(compactor.list.changes, (event) {
        if (event.row case final row?) _soon(row.chatId);
      });
    }
    try {
      await agents.ready;
    } on Object {
      return;
    }
    if (_closed) return;
    final chats = {for (final line in _lines.values) line.chatId};
    for (final chatId in chats) {
      _gatherFor(chatId);
      if (owes(chatId) && !_owed.isClosed) _owed.add(chatId);
    }
    for (final chat in agents.chats.values.toList()) {
      if (chat.coordinatorChatId != null) _soon(chat.id!);
    }
  }

  Future<void> close() async {
    _closed = true;
    if (!_closing.isCompleted) _closing.complete();
    if (!_cleaned.isCompleted) _cleaned.complete();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    for (final timer in _gathers.values) {
      timer.cancel();
    }
    _gathers.clear();
    _stallTimer?.cancel();
    runs.close();
    _pullTimer?.cancel();
    _pullTimer = null;
    _packTimer?.cancel();
    for (final timer in _hostAgain.values) {
      timer.cancel();
    }
    _hostAgain.clear();
    for (final unmade in _unmadeReviews.values) {
      unmade.again.cancel();
    }
    _unmadeReviews.clear();
    // A land stops at its next step, writing nothing more (S164).
    await _gone;
    await lands;
    await _steps;
    // A hand under way ends first, its worktree made or not, and none
    // starts now (L335).
    await Future.wait([..._hands]);
    for (final id in [..._counted.keys]) {
      _uncount(id);
    }
    await _writes.idle;
    await _owed.close();
    await _unitChanges.close();
    await _landMoves.close();
  }

  // A team's review's (S131).

  @override
  List<TeamUnit> unitsOf(int chatId) => [
    for (final unit in _units.values)
      if (unit.coordinatorChatId == chatId) unit,
  ]..sort((a, b) => a.id!.compareTo(b.id!));

  @override
  bool handsNext(int chatId) => switch (agents.chat(chatId)) {
    Chat(coordinatorChatId: final team?, memberName: final name?) =>
      _inHandOf(team, name) == null && _nextToHand(team, name) != null,
    _ => false,
  };

  @override
  Stream<TeamUnit> get changes => _unitChanges.stream;

  @override
  ({int checks, int running})? checksOf(TeamUnit unit) =>
      switch (_landOfUnit(unit.id!)?.pullRequest) {
        LandPullRequest(:final jobs?, :final going?, :final here)
            when going > 0 && !(here ?? false) =>
          (checks: jobs, running: going),
        _ => null,
      };

  @override
  Stream<int> get landMoves => _landMoves.stream;

  final _landMoves = StreamController<int>.broadcast();

  @override
  String patchOf(TeamUnit unit, int round) =>
      files.patchOf(unit.coordinatorChatId, unit.name, round);

  @override
  Future<String> landingPatchOf(
    TeamUnit unit,
    int round, {
    String? sha,
  }) async {
    final now = _units[unit.id] ?? unit;
    final kept = sha ?? (round == now.round ? now.patchSha : null);
    final passed = files.passedPatchOf(
      now.coordinatorChatId,
      now.name,
      round,
    );
    final patch = kept != null && await files.shaOf(passed) == kept
        ? passed
        : patchOf(now, round);
    // Git and the members read it there (S863).
    await PackedPatches.putBack(patch);
    return patch;
  }

  @override
  Map<int, String> get reports => {
    for (final unit in _units.values)
      if (unit.reportSha != null)
        unit.coordinatorChatId: files.reportsOf(unit.coordinatorChatId),
  };

  @override
  List<TeamUnit> overOf(TeamUnit unit) => _overChain(unit);

  @override
  Future<List<UnitStep>> findingsOf(TeamUnit unit) => withSession(
    (session) => UnitStep.db.find(
      session,
      where: (t) =>
          t.unitId.equals(unit.id!) & t.kind.equals(UnitStepKind.findings),
      orderBy: (t) => t.id,
    ),
  );

  @override
  Future<({String base, List<({TeamUnit unit, int round, String? sha})> over})?>
  checkedOf(TeamUnit unit, int round) async {
    final dones = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) =>
            t.unitId.equals(unit.id!) &
            t.kind.equals(UnitStepKind.done) &
            t.round.equals(round),
        orderBy: (t) => t.id,
      ),
    );
    final done = dones.lastOrNull;
    final base = done?.base;
    if (done == null || base == null) return null;
    await whole;
    final over = <({TeamUnit unit, int round, String? sha})>[];
    for (final named in done.over ?? const <String>[]) {
      // `<unit>:<round>`, then `:<sha256>` since S513.
      final match = _checkedOver.firstMatch(named);
      final under = match == null
          ? null
          : _units.values
                .where(
                  (each) =>
                      each.coordinatorChatId == unit.coordinatorChatId &&
                      each.name == match[1],
                )
                .firstOrNull;
      if (match == null || under == null) return null;
      over.add((unit: under, round: int.parse(match[2]!), sha: match[3]));
    }
    return (base: base, over: over);
  }

  /// A unit a done was checked over, as its step keeps it
  /// ([UnitStep.over]): its name, its round, and the sha256 of its patch
  /// then, since S513.
  static final _checkedOver = RegExp(r'^(.+?):([0-9]+)(?::([0-9a-f]{64}))?$');

  @override
  Future<Map<String, List<({TeamUnit unit, String patch})>>> landedIn(
    Set<String> commits,
  ) async {
    if (commits.isEmpty) return const {};
    // By the index of the lands' entries (S597), never their rows, and
    // only the columns it reads: each entry is a commit of its own since
    // S227, and a land's units from before landed as its one commit. The
    // last land that made a commit names its units.
    final rows = await withSession(
      (session) => session.db.unsafeQuery(
        'SELECT "landId", "unit", "patch", "commit" FROM "land_entry_index" '
        'WHERE "commit" IN (SELECT "value" FROM json_each(\$1)) '
        'ORDER BY "landId", "id"',
        parameters: QueryParameters.positional([
          jsonEncode([...commits]),
        ]),
      ),
    );
    final byCommit =
        <String, ({int land, List<({int? unit, String patch})> entries})>{};
    for (final [land as int, unit as int?, patch as String, commit as String]
        in rows) {
      final kept = byCommit[commit];
      if (kept == null || kept.land != land) {
        byCommit[commit] = (land: land, entries: [(unit: unit, patch: patch)]);
      } else {
        kept.entries.add((unit: unit, patch: patch));
      }
    }
    return {
      for (final MapEntry(key: commit, value: (land: _, :entries))
          in byCommit.entries)
        commit: [
          for (final (:unit, :patch) in entries)
            if (_units[unit] case final unit?) (unit: unit, patch: patch),
        ],
    };
  }

  @override
  Future<String?> folderOf(int chatId) async {
    final coordinator = agents.chat(chatId);
    if (coordinator == null) return null;
    return (await _placeOf(coordinator, checked: false)).folder;
  }

  @override
  Future<List<LandGenerator>> generatorsOf(int chatId) async {
    final coordinator = agents.chat(chatId);
    if (coordinator == null) return const [];
    return _generatorsOf(
      (await _placeOf(coordinator, checked: false)).project,
    );
  }

  /// Whether [caller] holds a unit's review now (S692; [Tries]): a unit of
  /// its team's in review, handed to it.
  bool reviews(Chat caller) => switch (caller.memberName) {
    final name? =>
      _units
          .of((teamId: _teamOf(caller), name: name))
          .any(
            (unit) =>
                unit.status == UnitStatus.review &&
                unit.handedAt != null &&
                unit.reviewer == name,
          ),
    null => false,
  };

  /// How many of GitHub's machines [project]'s lands hold or wait for now
  /// (S692; [Tries]): the jobs of their pull requests' runs that hadn't
  /// ended at each land's last look, which reads them every minute. A run
  /// GitHub hasn't dealt yet counts as many as the last of a land that
  /// touches the same parts was dealt (S733; [_jobsByParts]), else its pull
  /// request's last, else the project's, else [unknown].
  int landJobsOf(String project, {required int unknown}) => [
    for (final land in _open.values)
      if (land.place.project == project && _runsCi(land) && !_isHere(land))
        land.pullRequest!.going ??
            _jobsByParts[_dealtBy(land)] ??
            land.pullRequest!.jobs ??
            _lastJobs[project] ??
            unknown,
  ].fold(0, (sum, jobs) => sum + jobs);

  /// Called as the lands let some of GitHub's machines go (S692), which the
  /// tries take; set by [Tries.follow].
  void Function()? landJobsFell;

  /// How many jobs the last run read of each project's lands was dealt, by
  /// the project's name (S692; [landJobsOf]): held here alone, as each run
  /// tells it again in a minute or two.
  final _lastJobs = <String, int>{};

  /// How many jobs the last land's first run was dealt that touches each set
  /// of parts ([_dealtBy]; S733), as a check deals its jobs by the parts its
  /// change touches. Read again from the last lands as the units start
  /// ([_landsDealt]), so a restart forgets none.
  final _jobsByParts = <String, int>{};

  /// What GitHub deals [land]'s run by, as [_jobsByParts] keeps it: its
  /// project and the parts it touches; null in a project with no parts.
  static String? _dealtBy(UnitLand land) => land.place.parts?.isEmpty ?? true
      ? null
      : _dealtKey(land.place.project, _partsOf(land));

  static String _dealtKey(String? project, Iterable<String> parts) =>
      [project, ...parts.toList()..sort()].join(' ');

  /// Keeps how many [jobs] [land]'s run was dealt, for the lands after it
  /// ([_jobsByParts]). One that runs again may have been dealt none of its
  /// parts, its head as it passed (S670; tool/ci/parts.sh), so it tells
  /// nothing of them.
  void _dealtTo(UnitLand land, int jobs) {
    if (land.rechecks != null) return;
    if (_dealtBy(land) case final key?) _jobsByParts[key] = jobs;
  }

  /// How many of the last lands [_jobsByParts] is read from after a start: more
  /// than the sets of parts a day's lands touch.
  static const _landsDealt = 100;

  /// What the last [_landsDealt] lands' runs were dealt, as [_dealtTo] keeps it,
  /// the newest of each set of parts: the few columns it goes by alone, as a
  /// land's row holds its checks' logs (S1040; 5 MB of a hundred).
  static Future<Map<String, int>> _lastDealt(Session session) async {
    final t = UnitLand.t;
    final (place, parts, run) = (
      _columnOf(t.place),
      _columnOf(t.parts),
      _columnOf(t.pullRequest),
    );
    final rows = await session.db.unsafeQuery(
      'SELECT json_extract($place, \'\$.project\'), '
      'json_extract($place, \'\$.parts\'), $parts, '
      'json_extract($run, \'\$.jobs\'), json_extract($run, \'\$.going\'), '
      '${_columnOf(t.rechecks)} '
      'FROM "${t.tableName}" ORDER BY ${_columnOf(t.id)} DESC '
      'LIMIT $_landsDealt',
    );
    final dealt = <String, int>{};
    for (final [project, own, touched, jobs, going, rechecks] in rows) {
      // Its jobs are its own run's once that was read, and tell nothing of one
      // that ran again ([_dealtTo]).
      if (jobs is! int || going == null || rechecks != null) continue;
      if (own is! String) continue;
      final all = [
        for (final part in jsonDecode(own) as List<Object?>)
          (part! as Map<String, Object?>)['name']! as String,
      ];
      if (all.isEmpty) continue;
      final parts = touched is String
          ? (jsonDecode(touched) as List<Object?>).cast<String>()
          : all;
      dealt.putIfAbsent(_dealtKey(project as String?, parts), () => jobs);
    }
    return dealt;
  }

  /// Where chat [caller]'s team runs its tests on GitHub (S679; [Tries]):
  /// its project's name, the folder its units land from, whose repository
  /// it is, the branch they land on, and how its settings say it does.
  ///
  /// Throws [AgentException] `invalid` for a team whose project names no
  /// `tries:`, or one on a branch of its own.
  Future<({String project, String folder, String branch, LandTries tries})>
  triesOf(Chat caller) async {
    final place = await _placeOf(agents.chat(_teamOf(caller))!, checked: false);
    final (:project, :land, :folder, head: _, team: _) = place;
    final tries = land?.tries;
    if (project == null || land == null || tries == null) {
      throw _invalid(
        '${project == null ? 'your chat is in no project' : 'project $project names no workflow that runs your team\'s tests on GitHub'}: '
        'run them here, under its guard',
      );
    }
    return (
      project: project,
      folder: folder,
      branch: land.branch,
      tries: tries,
    );
  }

  /// The files that Ruddr put new in the worktree whose top is [top] itself
  /// (S679; [Tries]), where that's the review worktree of a unit of chat
  /// [caller]'s team, for its folder [home]: those the unit's patch adds, and
  /// the ones it's built over, by the tree its round's was laid out as
  /// ([UnitFiles.keepReviewTree]). They stand there untracked, as
  /// `git apply` leaves them ([ReviewWorktrees.prepare]). None for any other
  /// folder.
  ///
  /// Throws [LandException] with git's words.
  Future<Set<String>> laidOutIn(Chat caller, String home, String top) async {
    final unit = await _reviewedIn(caller, home, top);
    if (unit == null) return const {};
    final laidOut = await files.readReviewTree(
      _teamOf(caller),
      unit.name,
      unit.round,
    );
    if (laidOut == null) return const {};
    return {...await landing.changed(top, laidOut.head, laidOut.tree)};
  }

  /// The unit of chat [caller]'s team whose review worktree, for its folder
  /// [home], has its top at [top]; null for any other folder.
  Future<TeamUnit?> _reviewedIn(Chat caller, String home, String top) async {
    await whole;
    final name = ReviewWorktrees.reviewUnitOf(top.split('/').last);
    final unit = name == null ? null : _named(_teamOf(caller), name);
    return unit != null && top == await worktrees.pathOf(home, unit.name)
        ? unit
        : null;
  }

  /// The units chat [caller]'s tests in the worktree whose top is [top] are
  /// for, by their names (S722; [Tries]): the one whose review worktree that
  /// is, for its team's folder [home], else those handed to it now.
  Future<List<String>> testedIn(Chat caller, String home, String top) async {
    if (await _reviewedIn(caller, home, top) case final unit?) {
      return [unit.name];
    }
    final name = caller.memberName;
    return [
      if (name != null)
        for (final unit in _handedTo(_teamOf(caller), name)) unit.name,
    ];
  }

  @override
  Future<String?> teamFolderOf(int chatId) async {
    final coordinator = agents.chat(chatId);
    if (coordinator == null) return null;
    final place = await _placeOf(coordinator, checked: false);
    return place.team == null ? null : place.folder;
  }

  /// Tells a team's review [unit] as it's kept now (S131).
  void _told(TeamUnit unit) {
    if (!_unitChanges.isClosed) _unitChanges.add(unit);
  }

  /// Renames member chat [chatId] of coordinator chat [teamId]'s team from
  /// [from] to [to] (S525), as its coordinator's `ruddr chat rename` does,
  /// so that each unit of the team neither landed nor dropped reads as if
  /// started under [to] (S525's answer, 1). In one transaction: its name
  /// in the team; each such unit's member and reviewer; and the name of
  /// each such unit's step by it, a `by` or a move's from and to
  /// ([renamedMove]). Then each item whose line one of those units wrote
  /// last takes that unit's line anew ([_itemRenamed]), and the team's
  /// settings name [to] ([_settingsRenamed]): its line, every `reviewer:`
  /// naming [from], and a `reviewer:` line for each other member whose
  /// role gives it [from] as its reviewer (S525's answer, 2). Units landed
  /// or dropped keep every name. The units under [to], left by a member
  /// that ended or was deleted, are its from then on, as they'd be a
  /// start's under that name. The caller checks that the team may give it
  /// [to] ([TeamService.renameMember]).
  ///
  /// The settings are renamed outside the units' lock, one rename after
  /// another in the order their rows were written, each reading the roles
  /// it pins from the members' names as the renames before it left them
  /// (S599): the lock holds the rows' writes alone.
  ///
  /// Throws [AgentException] as [AgentService.renameMember] does.
  Future<void> renameMember(
    int teamId,
    int chatId,
    String from,
    String to,
  ) async {
    late final Future<void> settingsRenamed;
    await _locked(() async {
      TeamUnit renamed(TeamUnit unit) => unit.copyWith(
        member: unit.member == from ? to : unit.member,
        reviewer: unit.reviewer == from ? to : unit.reviewer,
      );
      final open = _units.openIn(teamId);
      final named = [
        for (final unit in open)
          if (unit.member == from || unit.reviewer == from) unit,
      ];
      // Their steps, read before the transaction: no step is written but
      // under the units' lock.
      final steps = open.isEmpty
          ? const <UnitStep>[]
          : await withSession(
              (session) => UnitStep.db.find(
                session,
                where: (t) =>
                    t.unitId.inSet({for (final unit in open) unit.id!}) &
                    (t.by.equals(from) | t.kind.equals(UnitStepKind.moved)),
              ),
            );
      final changed = [
        for (final step in steps)
          if (step.copyWith(
                by: step.by == from ? to : step.by,
                text: step.kind == UnitStepKind.moved
                    ? renamedMove(step.text, from, to)
                    : step.text,
              )
              case final now when now.by != step.by || now.text != step.text)
            now,
      ];
      final stepped = {for (final step in changed) step.unitId};
      await agents.renameMember(
        chatId,
        to,
        also: (session, transaction) async {
          // Its member and its reviewer alone, and the steps' names, each
          // in one batch, none read back.
          await TeamUnit.db.update(
            session,
            [for (final unit in named) renamed(unit)],
            columns: (t) => [t.member, t.reviewer],
            transaction: transaction,
            noReturn: true,
          );
          await UnitStep.db.update(
            session,
            changed,
            columns: (t) => [t.by, t.text],
            transaction: transaction,
            noReturn: true,
          );
        },
      );
      final before = {for (final unit in named) unit.id!: unit};
      for (final unit in named) {
        _units[unit.id!] = renamed(_units[unit.id!] ?? unit);
      }
      await _itemsRenamed(teamId, before);
      for (final unit in open) {
        if (!before.containsKey(unit.id) && !stepped.contains(unit.id)) {
          continue;
        }
        final saved = _units[unit.id!]!;
        _told(saved);
        await state?.unitChanged(saved);
        _changed(saved);
      }
      // Those under its new name may be its to start now.
      _soonByName(teamId, to);
      // Its settings' rename, after those of the renames whose rows came
      // before, and not awaited here: it reads roles and writes a file.
      settingsRenamed = _settingsWrites.run(
        () async => _settingsRenamed(
          from,
          to,
          pinned: await _pinnedFor(teamId, chatId, from),
        ),
      );
    });
    await settingsRenamed;
  }

  /// The members of team [teamId] but chat [chatId] whose role gives them
  /// [from] as their reviewer, and whose line in the settings names none,
  /// by their names now: those a rename of [from] pins in the settings
  /// ([_settingsRenamed]).
  Future<Set<String>> _pinnedFor(int teamId, int chatId, String from) async {
    final pinned = <String>{};
    for (final member in team.membersOf(teamId)) {
      final name = member.memberName;
      if (member.id == chatId || name == null) continue;
      if (settings.current.members[name]?.reviewer != null) continue;
      if ((await _roleOf(member))?.reviewer == from) pinned.add(name);
    }
    return pinned;
  }

  /// A `moved` step's [text] with the name [from] in it renamed [to]: a
  /// review's move from or to it ([reviewMoveText]), or a unit's move from
  /// or to it, as `from server-implementer to app-implementer`; any other
  /// text as it is.
  static String? renamedMove(String? text, String from, String to) {
    String name(String each) => each == from ? to : each;
    if (reviewMoveIn(text) case (from: final was, to: final now)) {
      return reviewMoveText(name(was), name(now));
    }
    if (text case final text? when text.startsWith('from ')) {
      final names = text.substring('from '.length).split(' to ');
      if (names.length == 2 && names.every((each) => each.isNotEmpty)) {
        return 'from ${name(names[0])} to ${name(names[1])}';
      }
    }
    return text;
  }

  /// The items of team [teamId] whose line one of [before]'s units, renamed
  /// since, wrote last, as their latest step says (state-r3/p1 A): each
  /// takes that unit's line anew, written as a step's is ([_itemOf]), in a
  /// transaction of its own. An item whose line another unit wrote last
  /// keeps it.
  Future<void> _itemsRenamed(int teamId, Map<int, TeamUnit> before) async {
    final latest = <String, TeamUnit>{};
    for (final unit in _units.values) {
      final block = unit.item;
      if (unit.coordinatorChatId != teamId || block == null) continue;
      final last = latest[block];
      if (last == null ||
          unit.steppedAt.isAfter(last.steppedAt) ||
          (unit.steppedAt == last.steppedAt && unit.id! > last.id!)) {
        latest[block] = unit;
      }
    }
    for (final unit in latest.values) {
      if (before[unit.id] case final was?) {
        await _itemRenamed(unit, before: was);
      }
    }
  }

  /// [unit]'s item's line now that its member or its reviewer is renamed,
  /// [before] as it was: written as a step's is ([_itemOf]), in a
  /// transaction of its own, none when the line and the members on it
  /// stay.
  Future<void> _itemRenamed(TeamUnit unit, {required TeamUnit before}) async {
    final state = this.state;
    if (state == null) return;
    await state.unitItem(
      unit.coordinatorChatId,
      _itemOf(
        unit,
        atCoordinator:
            unit.status == UnitStatus.parked && _parkedAtItsCoordinator(unit),
        before: before,
      ),
      (writeItem) => withSession(
        (session) => session.db.transaction(
          (transaction) => writeItem(session, transaction),
        ),
      ),
    );
  }

  /// The team's settings with member [from] renamed [to], and the members
  /// [pinned] given [to] as their reviewer ([withMemberRenamed]), replaced
  /// at once, or written anew with those lines alone where there were
  /// none; logged when they can't be, as the rename stands.
  Future<void> _settingsRenamed(
    String from,
    String to, {
    required Set<String> pinned,
  }) async {
    final file = File(settings.path);
    try {
      final exists = await file.exists();
      if (!exists && pinned.isEmpty) return;
      final renamed = withMemberRenamed(
        exists ? await file.readAsString() : '',
        from,
        to,
        pin: pinned,
      );
      if (renamed == null) return;
      await replaceFile(file, renamed);
      _log('the team\'s settings name $to as they named $from');
    } on Object catch (error) {
      _log('the team\'s settings still name $from, renamed $to: $error');
    }
  }

  // The coordinator's verbs.

  /// Adds a unit to the caller's team, as `ruddr unit add` does: its brief
  /// [brief], whose first line names it, built by [member], reviewed by
  /// [review] or the member's reviewer in the team's settings, in its
  /// lane there; queued after [after], a unit of the member's, else after
  /// its last; built over [over], a unit not landed yet; started once
  /// [afterLand] lands; held until released with [hold]; shown by the
  /// caller's state's item [item], which the first unit under it makes,
  /// titled by its brief (S102); a fix with [fix], else a feature. The
  /// rows its brief's `Builds:` line names are its to build from then
  /// (S372; [RuleRows.building]). Returns the CLI's line, as `S79 · queued
  /// for server-implementer · 2nd`, and the rows it builds, as `· builds
  /// 3 rows`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, a brief whose first line names
  /// no unit, a name taken, a lane the settings don't have, no reviewer for
  /// a reviewed lane or one for the coordinator's, an [item] that can't
  /// show units ([StateService.takesUnits]), or a `Builds:` line's word
  /// that names no row; `notFound` for a member, a reviewer, a unit or a
  /// row named that the team hasn't.
  Future<String> add(
    String token, {
    required String member,
    required String brief,
    String? review,
    String? after,
    String? over,
    String? afterLand,
    bool hold = false,
    String? item,
    bool fix = false,
  }) async {
    final caller = await _coordinator(token);
    final teamId = caller.id!;
    final first = brief.split('\n').first;
    final match = _briefLine.firstMatch(first);
    if (match == null) {
      throw _invalid(
        "the brief's first line names the unit: - **S79. Its title**",
      );
    }
    final name = match[2]!;
    var title = match[3]!.trim();
    if (match[1] != null && title.contains('**')) {
      title = title.substring(0, title.indexOf('**')).trim();
    }
    final role = await _roleOf(team.chatNamed(caller, member));
    final (:lane, :reviewer) = _laneFor(member, review, role);
    if (reviewer != null) team.chatNamed(caller, reviewer);
    if (item != null) await state?.takesUnits(teamId, item);
    final rows = this.rows;
    final builds = rows == null ? const <RowId>[] : RuleRows.buildsOf(brief);
    await rows?.mustHave(teamId, builds);
    // Its brief written before the units' lock, and kept as its file within
    // it, once it takes the unit (S599; [UnitFiles.stage]).
    final staged = await files.stage(
      teamId,
      utf8.encode(brief.endsWith('\n') ? brief : '$brief\n'),
    );
    var keptIt = false;
    return _locked(() async {
      if (_named(teamId, name) case final taken?) {
        throw _invalid('$name is added already: ${_statusOf(taken)}');
      }
      final afterUnit = after == null ? null : _unitIn(teamId, after);
      if (afterUnit != null && afterUnit.member != member) {
        throw _invalid(
          '${afterUnit.name} is ${afterUnit.member}\'s, not '
          '$member\'s',
        );
      }
      final overUnit = _baseOf(teamId, over);
      final landsFirst = afterLand == null ? null : _unitIn(teamId, afterLand);
      final place = await _placeAfter(teamId, member, afterUnit);
      await files.keep(staged, files.briefOf(teamId, name));
      keptIt = true;
      final at = _now().toUtc();
      final unit = await _write(
        TeamUnit(
          coordinatorChatId: teamId,
          name: name,
          title: title,
          member: member,
          reviewer: reviewer,
          lane: lane,
          kind: fix ? StateItemKind.fix : StateItemKind.feature,
          status: hold ? UnitStatus.held : UnitStatus.queued,
          heldFrom: hold ? UnitStatus.queued : null,
          place: place,
          overUnit: overUnit?.name,
          afterLand: landsFirst?.name,
          item: item,
          round: 0,
          addedAt: at,
          steppedAt: at,
        ),
        steps: [
          _stepOf(UnitStepKind.added, TeamService.coordinator),
          if (hold) _stepOf(UnitStepKind.held, TeamService.coordinator),
        ],
        also: rows == null || builds.isEmpty
            ? null
            : (session, transaction) async {
                await rows.building(
                  session,
                  transaction,
                  teamId: teamId,
                  unit: name,
                  ids: builds,
                );
                return const [];
              },
      );
      _coded[unit.id!] = decisionsCoded(brief);
      _changed(unit);
      if (builds.isNotEmpty) rows?.changed();
      final position =
          _queueOf(
            teamId,
            member,
          ).indexWhere((queued) => queued.id == unit.id) +
          1;
      return '$name · ${hold ? 'held' : 'queued'} for $member · '
          '${_ordinal(position)}'
          '${builds.isEmpty ? '' : ' · builds ${builds.length} '
                    'row${builds.length == 1 ? '' : 's'}'}';
    }).whenComplete(() async {
      if (!keptIt) await files.drop(staged);
    });
  }

  /// Moves unit [unit] of the caller's team, queued or held before it
  /// started: after [after], first with [first], or to [to]'s queue, last,
  /// with that member's lane and reviewer. Returns the CLI's line, as
  /// `S80 · server-implementer's 1st`. One queued to land moves its land
  /// in the land queue, whole, with the units its call named ([_moveLand],
  /// S243); with [out], its land comes out of the queue ([_landOut], L276).
  /// With [review], its review moves to that member ([_moveReview], S395).
  /// With [over], it's built over that unit from then, or over none for
  /// `none` ([_moveBase], L519).
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for none
  /// or more than one of [after], [first], [to], [out], [review] and
  /// [over], a unit that started and isn't queued to land, or an [after]
  /// of another member's; as [_moveLand] and [_landOut] for one queued to
  /// land, [_moveReview] for [review] and [_moveBase] for [over];
  /// `notFound` for a unit or a member the team hasn't.
  Future<String> move(
    String token,
    String unit, {
    String? after,
    bool first = false,
    String? to,
    bool out = false,
    String? review,
    String? over,
  }) async {
    final caller = await _coordinator(token);
    final teamId = caller.id!;
    if ([
          after != null,
          first,
          to != null,
          out,
          review != null,
          over != null,
        ].where((given) => given).length !=
        1) {
      throw _invalid(
        'move takes one of --after <unit>, --first, --to <member>, --out, '
        '--review <member>, --over <unit>',
      );
    }
    if (over != null) {
      return _locked(
        () => _moveBase(_unitIn(teamId, unit), over == 'none' ? null : over),
      );
    }
    if (review != null) {
      team.chatNamed(caller, review);
      return _locked(() => _moveReview(_unitIn(teamId, unit), review));
    }
    if (out) {
      final (:line, :gone, :names) = await _locked(() async {
        final moved = _unitIn(teamId, unit);
        return _landOut(
          moved,
          _landOfUnit(moved.id!) ??
              (throw _invalid(
                '${moved.name} is ${_statusOf(moved)}, not queued to land: '
                '--out takes a land that waits out of the queue',
              )),
        );
      });
      // Its worktree's git and its row's delete after the units' lock, its
      // delete written within it (S599).
      if (_isHere(gone)) await _pullRunCancelled(gone);
      await _closeLine(gone);
      await _deleteLand(gone, names);
      return line;
    }
    final role = to == null ? null : await _roleOf(team.chatNamed(caller, to));
    return _locked(() async {
      var moved = _unitIn(teamId, unit);
      if (_landOfUnit(moved.id!) case final land?) {
        return _moveLand(
          moved,
          land,
          after: after == null ? null : _unitIn(teamId, after),
          to: to,
        );
      }
      if (!_waitsToStart(moved)) {
        throw _invalid(
          '${moved.name} is ${_statusOf(moved)}: only a unit not started, '
          'or one queued to land, moves',
        );
      }
      final from = moved.member;
      if (to != null) {
        final (:lane, :reviewer) = _laneFor(to, null, role);
        moved = moved.copyWith(
          member: to,
          lane: lane,
          reviewer: reviewer,
          place: await _placeAfter(teamId, to, null),
        );
      } else {
        final afterUnit = after == null ? null : _unitIn(teamId, after);
        if (afterUnit != null && afterUnit.member != moved.member) {
          throw _invalid(
            '${afterUnit.name} is ${afterUnit.member}\'s, not '
            '${moved.member}\'s',
          );
        }
        if (afterUnit?.id == moved.id) {
          throw _invalid('${moved.name} goes after another unit');
        }
        moved = moved.copyWith(
          place: first
              ? await _placeFirst(teamId, moved.member)
              : await _placeAfter(teamId, moved.member, afterUnit),
        );
      }
      moved = await _write(
        moved,
        steps: [
          _stepOf(
            UnitStepKind.moved,
            TeamService.coordinator,
            text: to != null ? 'from $from to $to' : null,
          ),
        ],
      );
      _changed(moved);
      final position =
          _queueOf(
            teamId,
            moved.member,
          ).indexWhere((queued) => queued.id == moved.id) +
          1;
      return '${moved.name} · ${moved.member}\'s ${_ordinal(position)}';
    });
  }

  /// Builds [unit] over the unit named [over] from now, or over none for
  /// null (L519): its next done is checked, and its review and its land
  /// apply its patch, over that one's chain ([_overChain]). The base is as
  /// [add]'s ([_baseOf]). It holds for a unit not landed yet that no
  /// review or land holds: queued, held, in hand, fixing or parked; it
  /// writes no step, as its base is no step of its work, and the unit's row
  /// says it. Returns the CLI's line, as `S595 · built over S590`, or
  /// `S595 · built over no unit`.
  ///
  /// Throws [AgentException] `invalid` for a unit in review, whose
  /// reviewer has its tree as it was, passed, landed or dropped, or built
  /// over that one already; as [_baseOf] for [over].
  Future<String> _moveBase(TeamUnit unit, String? over) async {
    final stands = _stood(unit);
    if (stands == UnitStatus.review) {
      throw _invalid(
        '${unit.name} is ${_statusOf(unit)}: its reviewer has its tree as '
        'it was, so its findings or its pass come first',
      );
    }
    if (!const {
      UnitStatus.queued,
      UnitStatus.working,
      UnitStatus.fixing,
      UnitStatus.parked,
    }.contains(stands)) {
      throw _invalid(
        '${unit.name} is ${_statusOf(unit)}: a unit takes another base '
        'before its review, or after its findings',
      );
    }
    final base = _baseOf(unit.coordinatorChatId, over, unit: unit);
    if (base?.name == unit.overUnit) {
      throw _invalid(
        '${unit.name} is built over ${unit.overUnit ?? 'no unit'} already',
      );
    }
    final moved = await _write(unit.copyWith(overUnit: base?.name));
    _changed(moved);
    return '${moved.name} · built over ${moved.overUnit ?? 'no unit'}';
  }

  /// Moves [unit]'s review to member [reviewer] (S395): one waiting in its
  /// reviewer's queue, or with its member, building or fixing, its rounds,
  /// steps, findings, answers and rulings kept. In review, it takes its
  /// place in [reviewer]'s queue by when it was handed in, and [reviewer]
  /// is looked at for it as any done waits for its reviewer; its old
  /// reviewer's findings and pass are refused from then ([_reviewedBy]).
  /// Its step, `moved`, says the move ([reviewMoveText]), which its new
  /// reviewer's `unit next` reads ([_nextOf]). Returns the CLI's line, as
  /// `S379 · reviewed by server-reviewer-2 · its 3rd`, its place in
  /// [reviewer]'s queue, else where it stands, as `fixing round 2's
  /// findings`.
  ///
  /// Throws [AgentException] `invalid` for a light unit, one its reviewer
  /// holds now, one queued to land, landed or dropped, or one [reviewer]
  /// reviews already.
  Future<String> _moveReview(TeamUnit unit, String reviewer) async {
    if (!_reviews(unit)) {
      throw _invalid('${unit.name}\'s lane, ${unit.lane}, is reviewed by you');
    }
    if (_landOfUnit(unit.id!) != null) {
      throw _invalid('${unit.name} is queued to land: its review stays');
    }
    if (_isOver(unit)) {
      throw _invalid('${unit.name} is ${unit.status.name}: its review stays');
    }
    if (unit.status == UnitStatus.review && unit.handedAt != null) {
      throw _invalid(
        '${unit.name} is in ${unit.reviewer}\'s hands, in review, round '
        '${unit.round}: a review moves before its reviewer takes it',
      );
    }
    if (unit.reviewer == reviewer) {
      throw _invalid('${unit.name} is $reviewer\'s to review already');
    }
    final teamId = unit.coordinatorChatId;
    final moved = await _write(
      unit.copyWith(reviewer: reviewer),
      steps: [
        _stepOf(
          UnitStepKind.moved,
          TeamService.coordinator,
          text: reviewMoveText(unit.reviewer!, reviewer),
        ),
      ],
    );
    _changed(moved);
    final position =
        _queueOf(
          teamId,
          reviewer,
        ).indexWhere((queued) => queued.id == unit.id) +
        1;
    return '${moved.name} · reviewed by $reviewer · '
        '${position == 0 ? _statusOf(moved) : 'its ${_ordinal(position)}'}';
  }

  /// The open land that takes [unit] whose commits started, or whose merge
  /// was asked on GitHub, and which hasn't ended (S599; S425): from then
  /// on it runs its git outside the units' lock, its start guarding it, so
  /// no hold or drop takes [unit] till it ends; null for none.
  UnitLand? _landingNow(TeamUnit unit) => switch (_landOfUnit(unit.id!)) {
    final land? when _commitsStarted(land) => land,
    _ => null,
  };

  /// The open land that takes unit [id], under way or waiting; null for
  /// none.
  UnitLand? _landOfUnit(int id) =>
      _open.values.where((land) => land.units.contains(id)).firstOrNull;

  /// Moves [land], which takes [unit] and waits its turn, whole in the land
  /// queue (S243): after the land that takes [after], its turn the next,
  /// which goes next when that one does, and first when that one is under
  /// way, the lands that touch no part still ahead of it ([_byPlace],
  /// S311); first, after the check under way and those, with no [after],
  /// as `--first`. Its new turn, and the
  /// turns of the lands after it, are written alone, so a land that starts
  /// meanwhile keeps the rest of its row. Within the units' lock. Returns
  /// the CLI's line, as `S80 · queued to land on projects, behind S79`.
  ///
  /// Throws [AgentException] `invalid` for [to], a land under way, an
  /// [after] that isn't landing, or the land itself.
  Future<String> _moveLand(
    TeamUnit unit,
    UnitLand land, {
    TeamUnit? after,
    String? to,
  }) async {
    final names = wordList(_landNames(land));
    if (to != null) {
      throw _invalid(
        '${unit.name} is queued to land: --to moves a unit not started',
      );
    }
    if (_waits(land) == 0) {
      throw _invalid(
        '${unit.name} lands now: only a land that waits its turn moves',
      );
    }
    if (_isLine(land)) {
      throw _invalid(
        '${unit.name} is in ${_landNamed(land)}, which goes before every '
        'other land on ${land.place.branch}',
      );
    }
    final UnitLand? behind;
    if (after == null) {
      behind = null;
    } else {
      behind =
          _landOfUnit(after.id!) ??
          (throw _invalid(
            '${after.name} is ${_statusOf(after)}, not landing: a land moves '
            'after another land',
          ));
      if (behind.key == land.key) {
        throw _invalid('$names goes after another land');
      }
    }
    final (:place, :shifted) = _landPlaceAfter(behind, land.key, _turnOf(land));
    final moved = land.copyWith(turn: place.turn, goesNext: place.next);
    // Its own turn by its key, and the turns behind it in one statement
    // (S599), neither reading a row back.
    final written = await withSession(
      (session) => session.db.transaction((transaction) async {
        final row = await _writeByKey(
          session,
          moved,
          transaction: transaction,
          columns: (t) => [t.turn, t.goesNext],
        );
        await _shiftTurns(session, shifted, transaction: transaction);
        return row != null;
      }),
    );
    if (_open[moved.key] case final open? when written) {
      _open[moved.key] = open.copyWith(
        turn: moved.turn,
        goesNext: moved.goesNext,
      );
    }
    _shifted(shifted);
    return '$names · ${_placeLine(_open[land.key] ?? moved)}';
  }

  /// Where a land whose key is [key] goes in the land queue to stand after
  /// [behind] (S243): its turn the next after that one's, which goes next
  /// when that one does, the lands that wait from that turn on shifted one
  /// later, written with it; else, for no [behind] or one under way, first
  /// among the lands that wait, below [from] too, going next, as
  /// `--first`. A move takes it ([_moveLand]), and a land queued where its
  /// unit's last one stood ([_queued], S443).
  ({({int turn, bool next}) place, List<UnitLand> shifted}) _landPlaceAfter(
    UnitLand? behind,
    String key,
    int from,
  ) {
    final waiting = [
      for (final each in _open.values.toList()..sort(_byTurn))
        if (_waits(each) == 1 && each.key != key) each,
    ];
    if (behind == null || _waits(behind) == 0) {
      return (
        place: (
          turn:
              waiting.fold<int>(
                from,
                (least, each) => min(least, _turnOf(each)),
              ) -
              1,
          next: true,
        ),
        shifted: const [],
      );
    }
    final turn = _turnOf(behind) + 1;
    return (
      place: (turn: turn, next: behind.goesNext ?? false),
      shifted: [
        for (final each in waiting)
          if (_turnOf(each) >= turn) each.copyWith(turn: _turnOf(each) + 1),
      ],
    );
  }

  /// Takes [land], which takes [unit] and waits its turn, out of the land
  /// queue, whole, with the units its call named (L276): they stay passed,
  /// each with a step that says so, for a land of their own later, and its
  /// row goes with what it made, its delete written before it leaves the
  /// queue, its caller deleting the rest after the units' lock
  /// ([_deleteLand], S599). The lands after it keep their order. Within
  /// the units' lock, so the queue never takes it meanwhile ([_taken]).
  /// Returns the CLI's line, as `S80 and S81 · out of the land queue,
  /// passed`, with the land, marked deleted, and its units' names.
  ///
  /// Throws [AgentException] `invalid` for a land under way.
  Future<({String line, UnitLand gone, List<String> names})> _landOut(
    TeamUnit unit,
    UnitLand land,
  ) async {
    if (_waits(land) == 0) {
      throw _invalid(
        '${unit.name} lands now: only a land that waits its turn comes out',
      );
    }
    final names = _landNames(land);
    final marked = land.copyWith(deletedAt: _now().toUtc());
    await withSession(
      (session) => session.db.transaction(
        (transaction) => _writeByKey(
          session,
          marked,
          transaction: transaction,
          columns: (t) => [t.deletedAt],
        ),
      ),
    );
    _open.remove(land.key);
    _uncount(land.key);
    await _outOfQueue(land.units, TeamService.coordinator);
    return (
      line:
          '${_isLine(land) ? _unitsIn(land) : wordList(names)} · '
          'out of the land queue${_isLine(land) ? ', its pull request closed' : ', passed'}',
      gone: marked,
      names: names,
    );
  }

  /// Steps each of units [ids], passed still and in no land, out of the
  /// land queue, by [by]: as `unit move --out` takes its land out (L276),
  /// or a land of units built one over another leaves those not at fault
  /// (S361), each keeping [landsBefore], its land's place, for its next
  /// (S443). Within the units' lock.
  Future<void> _outOfQueue(
    Iterable<int> ids,
    String by, {
    List<String>? landsBefore,
  }) async {
    for (final id in ids) {
      final each = _units[id];
      if (each == null) continue;
      _changed(
        await _write(
          landsBefore == null ? each : each.copyWith(landsBefore: landsBefore),
          steps: [
            _stepOf(UnitStepKind.moved, by, text: 'out of the land queue'),
          ],
        ),
      );
    }
  }

  /// Drops unit [unit] of the caller's team: it leaves its member's queue,
  /// its brief stays, and the rows it builds are open again, with no unit
  /// (S372; [RuleRows.dropped]). Those held until it lands stay held, as
  /// a plain hold holds (S428). Returns the CLI's line, `S80 · dropped`, then for those, as
  /// `S81 stays held, as it waited for S80's land · ruddr unit release
  /// S81`.
  ///
  /// One that a unit not landed yet names in what it leaves ([_leavingTo])
  /// goes only once you say what becomes of that (S721): [to], the unit that
  /// takes it over, or [unbuilt], as it won't be built. Either is written
  /// into that unit's `Leaves:`, beside the dropped one's name, in the drop's
  /// transaction, so it lands with no new round, and the CLI's line says so.
  ///
  /// When those it asks to remove what they made start fresh is read
  /// before the units' lock, and what it made goes after it (S613).
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// unit landed or dropped, one others leave work to, with their lines, or
  /// a [to] that can't take it over ([_takesOver]); `notFound` for a unit
  /// the team hasn't.
  Future<String> drop(
    String token,
    String unit, {
    String? to,
    bool unbuilt = false,
  }) async {
    if (to != null && unbuilt) {
      throw _invalid(
        'give --to, the unit that takes over what was left to $unit, or '
        '--unbuilt, never both',
      );
    }
    final caller = await _coordinator(token);
    final fresh = switch (_named(caller.id!, unit)) {
      final named? => await _freshOf(caller.id!, [
        named.member,
        ...await _reviewersOf(named),
        ?named.reviewer,
      ]),
      null => const <int, StartsFresh>{},
    };
    final line = await _locked(() async {
      final dropped = _unitIn(caller.id!, unit);
      if (_isOver(dropped)) {
        throw _invalid('${dropped.name} is ${_statusOf(dropped)} already');
      }
      // Its merge asked on GitHub (S425), or its commits started (S599),
      // outside the units' lock, it may land still.
      if (_landingNow(dropped) case final land?) {
        throw _invalid(
          land.pullRequest?.mergeStartedAt != null
              ? '${dropped.name} merges on GitHub now: drop it once its land '
                    'ends'
              : '${dropped.name} lands now: drop it once its land ends',
        );
      }
      final leaving = await _leavingTo(dropped);
      final takes = to == null ? null : _takesOver(dropped, to, leaving);
      if (leaving.isNotEmpty && takes == null && !unbuilt) {
        throw _invalid(
          [
            '${dropped.name} isn\'t dropped, as it\'s to take what others '
                'leave:',
            for (final each in leaving)
              '${each.unit.name} leaves '
                  '${wordList([for (final words in each.left) '"$words"'])}',
            'say what becomes of it: ruddr unit drop ${dropped.name} --to '
                '<unit>, which takes it over, or --unbuilt, as it won\'t be '
                'built',
          ].join('\n'),
        );
      }
      final rows = this.rows;
      // Those held until it lands stay held, as a plain hold holds, first,
      // so a stop between leaves none waiting for a unit dropped; its
      // drop's lines say so (S428).
      final waiting = <String>[];
      for (final unit in _units.openIn(dropped.coordinatorChatId)) {
        if (unit.status != UnitStatus.held ||
            unit.heldUntil?.toLowerCase() != dropped.name.toLowerCase()) {
          continue;
        }
        final held = await _write(unit.copyWith(heldUntil: null));
        waiting.add(held.name);
        _changed(held);
      }
      final saved = await _write(
        dropped.copyWith(
          status: UnitStatus.dropped,
          heldFrom: null,
          heldUntil: null,
          goesInWith: null,
          handedAt: null,
        ),
        steps: [_stepOf(UnitStepKind.dropped, TeamService.coordinator)],
        also: (session, transaction) async {
          for (final note in leaving.expand((each) => each.notes)) {
            await UnitStep.db.updateRow(
              session,
              note.copyWith(text: _leftOn(note.text!, dropped, takes)),
              columns: (t) => [t.text],
              transaction: transaction,
            );
          }
          await rows?.dropped(
            session,
            transaction,
            teamId: caller.id!,
            unit: dropped.name,
          );
          return const [];
        },
      );
      _coded.remove(saved.id);
      _changed(saved);
      rows?.changed();
      // Those who made something for it are asked to remove it, as at a
      // land (L228): its member once it started, each reviewer that gave
      // its findings or its pass, the reviewers its review moved from too
      // (S395), and its reviewer that holds its review now.
      final stood = _stood(dropped);
      await _askToRemove(
        caller.id!,
        [
          if (dropped.startedAt != null) (saved.member, saved),
          for (final reviewer in await _reviewersOf(saved)) (reviewer, saved),
          if (_reviews(saved) &&
              stood == UnitStatus.review &&
              dropped.handedAt != null)
            (saved.reviewer!, saved),
        ],
        (_) => 'was dropped',
        fresh: fresh,
      );
      final names = waiting.join(' ');
      return [
        '${saved.name} · dropped',
        if (leaving.isNotEmpty)
          'what ${wordList([for (final each in leaving) each.unit.name])} '
              '${leaving.length > 1 ? 'leave' : 'leaves'} to it '
              '${takes == null ? 'won\'t be built' : 'goes to ${takes.name}'}',
        if (waiting.isNotEmpty)
          '$names ${waiting.length > 1 ? 'stay' : 'stays'} held, as '
              '${waiting.length > 1 ? 'they' : 'it'} waited for '
              '${saved.name}\'s land · ruddr unit release $names',
      ].join('\n');
    });
    // What it made goes, its review worktree and its failed lands', after
    // the units' lock: git's, which another unit's verb never waits for
    // (S613).
    final dropped = _unitIn(caller.id!, unit);
    await _clearOf(dropped);
    // Its pull request, which no land of it will reuse, closes (S425):
    // the one its lands opened, never another of its branch's.
    if (dropped.pullRequest?.number case final number?) {
      await _closePullOf(caller, dropped.name, number);
    }
    return line;
  }

  /// The units of [unit]'s team not landed yet that name it in what they
  /// leave, as their land reads it ([_notesOf]; S721): each with those
  /// `Leaves:` lines, [left], and the steps whose notes hold them. Read
  /// within the units' lock.
  Future<List<({TeamUnit unit, List<String> left, List<UnitStep> notes})>>
  _leavingTo(TeamUnit unit) async {
    final open = {
      for (final each in _units.openIn(unit.coordinatorChatId))
        if (each.id != unit.id) each.id!: each,
    };
    if (open.isEmpty) return const [];
    final word = _wordOf(unit);
    List<String> naming(UnitStep note) => [
      for (final words in labelledIn(note.text ?? '', 'Leaves'))
        if (word.hasMatch(words)) words,
    ];
    final found = [
      for (final MapEntry(key: id, value: notes) in (await _notesOf(
        open.keys.toSet(),
      )).entries)
        (
          unit: open[id]!,
          left: [for (final note in notes) ...naming(note)],
          notes: [
            for (final note in notes)
              if (naming(note).isNotEmpty) note,
          ],
        ),
    ];
    return [
      for (final each in found)
        if (each.notes.isNotEmpty) each,
    ];
  }

  /// What units [ids] leave is in (S373; checks.md, check 2): each one's
  /// last done and last pass, by its id, with each pass before that one since
  /// it was last worked on, as one passed again to go in with others stands on
  /// what its first pass said too ([passIn], S1031), unless it went back
  /// between them: what it passed as then is what it leaves.
  Future<Map<int, List<UnitStep>>> _notesOf(Set<int> ids) async {
    final steps = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) =>
            t.unitId.inSet(ids) &
            t.kind.inSet({
              UnitStepKind.done,
              UnitStepKind.findings,
              UnitStepKind.passed,
            }),
        orderBy: (t) => t.id,
      ),
    );
    final done = <int, UnitStep>{};
    final passes = <int, List<UnitStep>>{};
    // Those worked on since their last pass, as given back or handed in.
    final worked = <int>{};
    for (final step in steps) {
      final id = step.unitId;
      if (step.kind != UnitStepKind.passed) {
        if (step.kind == UnitStepKind.done) done[id] = step;
        worked.add(id);
        continue;
      }
      passes[id] = [if (!worked.remove(id)) ...?passes[id], step];
    }
    return {
      for (final id in {...done.keys, ...passes.keys})
        id: [?done[id], ...?passes[id]],
    };
  }

  /// The unit [to] names, which takes over what [leaving] leave to
  /// [dropped] (S721): one landed already too, which took it, as for a
  /// `Leaves:` that names it (L474).
  ///
  /// Throws [AgentException]: `invalid` for [dropped] itself, one dropped
  /// already, or one of [leaving]; `notFound` for one the team hasn't.
  TeamUnit _takesOver(
    TeamUnit dropped,
    String to,
    List<({TeamUnit unit, List<String> left, List<UnitStep> notes})> leaving,
  ) {
    final unit = _unitIn(dropped.coordinatorChatId, to);
    final not = switch (unit) {
      _ when unit.id == dropped.id => 'it\'s the one you drop',
      _ when unit.status == UnitStatus.dropped => 'it\'s dropped itself',
      _ when leaving.any((each) => each.unit.id == unit.id) =>
        'it\'s what leaves it',
      _ => null,
    };
    if (not == null) return unit;
    throw _invalid(
      '${unit.name} can\'t take over what\'s left to ${dropped.name}: $not',
    );
  }

  /// Unit [unit]'s name as a word of a `Leaves:` line ([_unitWord]).
  static RegExp _wordOf(TeamUnit unit) => RegExp(
    '(?<![\\w/-])${RegExp.escape(unit.name)}(?![\\w/-])',
    caseSensitive: false,
  );

  /// [note] with what its `Leaves:` lines leave to [dropped] taken over by
  /// [takes], or never built without one, said beside its name (S721):
  /// `the phone's half, S81 (dropped, now S82)`.
  static String _leftOn(String note, TeamUnit dropped, TeamUnit? takes) {
    final how = takes == null ? _unbuilt : '(dropped, now ${takes.name})';
    return withLabelled(
      note,
      'Leaves',
      (words) => words.replaceFirstMapped(
        _wordOf(dropped),
        (name) => '${name[0]} $how',
      ),
    );
  }

  /// What a drop writes beside its unit's name in a `Leaves:` line for what
  /// won't be built ([_leftOn]), which a land then takes as it is.
  static const _unbuilt = '(dropped, won\'t be built)';

  /// Closes pull request [number], unit [name]'s, in [coordinator]'s place,
  /// with nothing said on it, while it's open (S425): a dropped unit's,
  /// which no land of it reuses. What fails is logged.
  Future<void> _closePullOf(Chat coordinator, String name, int number) async {
    try {
      final folder = (await _placeOf(coordinator, checked: false)).folder;
      if ((await landing.pullOf(folder, '$number'))?.state != 'OPEN') return;
      await landing.closePull(folder, number);
      _log('closed pull request #$number of $name');
    } on Object catch (error) {
      _log('could not close pull request #$number of $name: $error');
    }
  }

  /// Holds the caller's team's units [units] where they are: one in hand
  /// is taken from its member, who keeps its work as a patch, or its
  /// reviewer, and none starts until released. With [untilLand], a unit
  /// of the team not landed yet, they're held until it lands (S428;
  /// [TeamUnit.heldUntil]): its land hands them on as [release] does
  /// ([_releaseHeldUntil]). Returns the CLI's line, as `S79 S80 · held`,
  /// or `S79 · held until A244 lands`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// unit held, landed or dropped, or an [untilLand] landed or dropped;
  /// `notFound` for one the team hasn't. None is held unless all can be.
  Future<String> hold(
    String token,
    List<String> units, {
    String? untilLand,
  }) async {
    final caller = await _coordinator(token);
    return _locked(() async {
      final held = [for (final name in units) _unitIn(caller.id!, name)];
      for (final unit in held) {
        if (_isOver(unit) || unit.status == UnitStatus.held) {
          final stands = _isOver(unit) ? _statusOf(unit) : unit.status.name;
          throw _invalid('${unit.name} is $stands already');
        }
        // Its commits started outside the units' lock, it may land still
        // (S599).
        if (_landingNow(unit) != null) {
          throw _invalid('${unit.name} lands now: hold it once its land ends');
        }
      }
      final base = untilLand == null ? null : _unitIn(caller.id!, untilLand);
      if (base != null && _isOver(base)) {
        throw _invalid(
          '${base.name} is ${_statusOf(base)} already: hold until a unit '
          'not landed yet',
        );
      }
      final comesBack = base == null
          ? 'when it\'s released'
          : 'once ${base.name} lands';
      for (final unit in held) {
        final saved = await _write(
          unit.copyWith(
            status: UnitStatus.held,
            heldFrom: unit.status,
            heldUntil: base?.name,
            handedAt: null,
          ),
          steps: [
            _stepOf(
              UnitStepKind.held,
              TeamService.coordinator,
              text: base == null ? null : 'until ${base.name} lands',
            ),
          ],
          lines: [
            if (unit.handedAt != null)
              ?_lineTo(
                _holderOf(unit),
                unit,
                unit.status == UnitStatus.review
                    ? 'unit ${unit.name} is held: leave its review; it comes '
                          'back $comesBack'
                    : 'unit ${unit.name} is held: keep your work on it as a '
                          'patch and take it out of your tree; it comes back '
                          '$comesBack',
              ),
          ],
        );
        _changed(saved);
      }
      return '${[for (final unit in held) unit.name].join(' ')} · held'
          '${base == null ? '' : ' until ${base.name} lands'}';
    });
  }

  /// Releases the caller's team's held and parked units [units] (design
  /// page 10, for a hold and a park). A held one goes on where it was held,
  /// one that was in hand handed again once its holder rests. A parked one,
  /// once the owner allows another fix, goes back to its member with the
  /// findings that parked it, for another round; with [flag], its repeated
  /// finding is kept as a flag instead, and it passes, ready to land, when
  /// that was its last blocker. One parked at its coordinator, from round
  /// [_parksAt] on (S310), goes back so as its coordinator allows another
  /// round, and with [flag] passes, its findings kept as flags. One passed to
  /// go in with others ([passIn], S1031) goes back to its member with why,
  /// the words [ruling], the settled [decision] or both, as [findings] gives
  /// a passed one back. Returns the CLI's lines, as `S79 S80 · released`,
  /// `S81 · back to server-implementer with its findings, for round 4`,
  /// `S81 · passed, its repeat kept as a flag`, `S81 · passed, its findings
  /// kept as flags` or `S82 · back to server-implementer with why, for round
  /// 1`.
  ///
  /// A parked one takes a ruling (L205): the words [ruling], the settled
  /// decision [decision] ([rulingOf]), or both, the decision first. Its
  /// member gets it in the same line, ahead of the findings, which it
  /// stands over where they disagree; it's kept as the release's step,
  /// which `unit show` lists and each later `unit next` of its member's
  /// and its reviewer's prints ([_nextOf]). With [flag], it's the pass's
  /// reason.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// unit neither held, parked nor passed to go in with others, [flag] for
  /// one not parked, a ruling for a held one, none for one that goes in with
  /// others, or a [decision] not settled, as [rulingOf] says; as [_passedOf]
  /// for one whose line is queued or lands; `notFound` for one the team
  /// hasn't, or a [decision] the caller's project hasn't. None is released
  /// unless all can be.
  Future<String> release(
    String token,
    List<String> units, {
    bool flag = false,
    String ruling = '',
    String? decision,
  }) async {
    final caller = await _coordinator(token);
    final ruled = [
      if (decision != null)
        await (rulingOf ??
            (throw _invalid('--decision reads no decisions here')))(
          token,
          decision,
        ),
      if (ruling.trim().isNotEmpty) ruling.trim(),
    ].join('\n\n');
    final fresh = flag
        ? await _freshOfLanding(caller.id!, [
            for (final name in units)
              if (_named(caller.id!, name) case final unit?
                  when UnitRows.isReport(unit))
                unit,
          ])
        : const <int, StartsFresh>{};
    final ended = <TeamUnit>[];
    final lines = await _locked(() async {
      final released = [for (final name in units) _unitIn(caller.id!, name)];
      for (final unit in released) {
        final goesIn = _goesIn(unit);
        if (unit.status != UnitStatus.held &&
            unit.status != UnitStatus.parked &&
            !goesIn) {
          throw _invalid(
            '${unit.name} is ${_statusOf(unit)}: release takes a held or a '
            'parked unit, or one that goes in with others',
          );
        }
        if (flag && unit.status != UnitStatus.parked) {
          throw _invalid(
            '--flag is for a parked unit: ${unit.name} is '
            '${goesIn ? _statusOf(unit) : 'held'}',
          );
        }
        if (goesIn) {
          if (ruled.isEmpty) {
            throw _invalid(
              'say why ${unit.name} goes back, for its member to read: '
              "ruddr unit release ${unit.name} <<'MD'",
            );
          }
          _passedOf(caller, unit.name);
          continue;
        }
        if (ruled.isNotEmpty && unit.status != UnitStatus.parked) {
          throw _invalid('a ruling is for a parked unit: ${unit.name} is held');
        }
      }
      final held = <String>[];
      final printed = <String>[];
      for (final unit in released) {
        if (unit.status == UnitStatus.held) {
          final saved = await _unheld(
            unit,
            _stepOf(UnitStepKind.released, TeamService.coordinator),
          );
          held.add(saved.name);
          continue;
        }
        if (_goesIn(unit)) {
          final saved = await _givenFindings(unit, _nameOf(caller), ruled);
          printed.add(
            '${saved.name} · back to ${saved.member} with why, for round '
            '${saved.round + 1}',
          );
          continue;
        }
        final parking = await _lastStep(unit, UnitStepKind.findings);
        final findings = parking?.text?.trim() ?? '';
        final atCoordinator = _parkedAtItsCoordinator(unit);
        final TeamUnit saved;
        if (flag) {
          final steps = [
            _stepOf(
              UnitStepKind.released,
              TeamService.coordinator,
              text: atCoordinator
                  ? 'its findings kept as flags: $findings'
                  : 'its repeat kept as a flag: $findings',
            ),
            _stepOf(
              UnitStepKind.passed,
              TeamService.coordinator,
              // The ruling, the pass's reason (L205).
              text: ruled.isEmpty ? null : ruled,
              patchSha: unit.patchSha,
            ),
          ];
          final kept = atCoordinator
              ? 'its findings kept as flags'
              : 'its repeat kept as a flag';
          // A report is done with its pass (S794).
          if (UnitRows.isReport(unit)) {
            ended.addAll(await _reportEnds(unit, steps: steps, fresh: fresh));
            printed.add('${unit.name} · passed, $kept: reported');
            continue;
          }
          saved = await _write(
            unit.copyWith(
              status: UnitStatus.passed,
              passedAt: _now().toUtc(),
              handedAt: null,
            ),
            steps: steps,
          );
          printed.add('${saved.name} · passed, $kept');
        } else {
          final from =
              'unit ${unit.name} findings, round ${unit.round}, from '
              '${parking?.by ?? unit.reviewer}';
          final allows = atCoordinator
              ? 'its coordinator allows another round'
              : 'the owner allows another fix';
          saved = await _write(
            unit.copyWith(status: UnitStatus.fixing, handedAt: _now().toUtc()),
            steps: [
              _stepOf(
                UnitStepKind.released,
                TeamService.coordinator,
                text: ruled.isEmpty
                    ? atCoordinator
                          ? 'another round, as its coordinator allows'
                          : 'another fix, as the owner allows'
                    : '$_ruledFix$ruled',
              ),
            ],
            lines: [
              ?_lineTo(
                unit.member,
                unit,
                ruled.isEmpty
                    ? '$from · $allows · fix them, then '
                          '${_doneAgain(unit)}\n'
                          '$findings'
                    : '$from · $allows, with a ruling '
                          '· fix them as it rules, then '
                          '${_doneAgain(unit)}\n'
                          '${_rulingHead(unit.round + 1)}\n$ruled\n'
                          'The findings, round ${unit.round}:\n$findings',
              ),
            ],
          );
          printed.add(
            '${saved.name} · back to ${saved.member} with its findings, for '
            'round ${saved.round + 1}',
          );
        }
        _changed(saved);
      }
      return [
        if (held.isNotEmpty) '${held.join(' ')} · released',
        ...printed,
      ].join('\n');
    });
    await _reviewsGone(caller.id!, ended);
    return lines;
  }

  /// Answers the last question on unit [unit] of the caller's team with
  /// [text], to the member that asked. Returns the CLI's line, as
  /// `S79 · answered server-implementer`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// blank answer, or a unit with no question; `notFound` for one the team
  /// hasn't.
  Future<String> answer(String token, String unit, String text) async {
    final caller = await _coordinator(token);
    if (text.trim().isEmpty) {
      throw _invalid("give the answer: unit answer $unit <<'MD'");
    }
    return _locked(() async {
      final answered = _unitIn(caller.id!, unit);
      final asked = (await withSession(
        (session) => UnitStep.db.find(
          session,
          where: (t) =>
              t.unitId.equals(answered.id!) &
              (t.kind.equals(UnitStepKind.asked) |
                  t.kind.equals(UnitStepKind.blocked)),
          orderBy: (t) => t.id,
        ),
      )).lastOrNull;
      if (asked == null) throw _invalid('${answered.name} has no question');
      await _write(
        answered,
        steps: [
          _stepOf(UnitStepKind.answered, TeamService.coordinator, text: text),
        ],
        lines: [
          ?_lineTo(
            asked.by,
            answered,
            'unit ${answered.name} answer from the coordinator:\n$text',
          ),
        ],
      );
      return '${answered.name} · answered ${asked.by}';
    });
  }

  // Everyone's.

  /// Unit [unit] of the caller's team: its status, its people, its patch
  /// and its report, its steps and its brief, as `ruddr unit show` prints
  /// them; with [notes], `--notes`, each step's text whole, in their order
  /// (S794).
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `notFound` for a unit the team hasn't.
  Future<String> show(String token, String unit, {bool notes = false}) async {
    final caller = await team.callerOf(token);
    final shown = await _shown(_teamOf(caller), unit);
    final steps = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) => t.unitId.equals(shown.id!),
        orderBy: (t) => t.id,
      ),
    );
    final brief = await files.readBrief(shown.coordinatorChatId, shown.name);
    // Counted first: what's read next has its round's put back too.
    final putBack = await _putBack(shown);
    final remade = await _remadeOf(shown);
    return [
      _headOf(shown),
      if (shown.patchSha case final sha?)
        'patch ${await _patchToLand(shown)} · sha256 $sha',
      ?_reportLine(shown),
      if (remade != null)
        '${_remadeWords(remade)} · its land applies ${remade.patch} · '
            'sha256 ${remade.sha}',
      if (putBack > 0)
        'its patches were packed away: '
            '${putBack == 1 ? 'one is' : 'all $putBack are'} back at '
            '${putBack == 1 ? 'its path' : 'their paths'} for a week',
      'steps:',
      for (final step in steps) ..._stepLinesOf(shown, step, whole: notes),
      '',
      brief?.trimRight() ??
          '(its brief is gone: ${files.briefOf(shown.coordinatorChatId, shown.name)})',
    ].join('\n');
  }

  /// Has every patch of [unit], once it's over, stand at its path for a week
  /// ([PackedPatches.putBack]), as an old mail or a note names one: how many
  /// were packed away. An open unit's are never packed.
  Future<int> _putBack(TeamUnit unit) async {
    if (!_isOver(unit)) return 0;
    var back = 0;
    final patches = await files.patchesIn(
      unit.coordinatorChatId,
      packed: true,
    );
    for (final MapEntry(key: path, value: name) in patches.entries) {
      if (name != unit.name) continue;
      if (await PackedPatches.putBack(path)) back++;
    }
    return back;
  }

  /// How often the patches nobody works on are looked for ([packsAtRest]), and how
  /// many are packed each time: a server's first look finds thousands, and
  /// they go a little at a time.
  static const packEvery = Duration(minutes: 10);
  static const packAtOnce = 40;

  Timer? _packTimer;

  /// Looks for the patches nobody works on every [packEvery] from now on
  /// ([packOldPatches]), until the units close.
  void packsAtRest() {
    if (_closed) return;
    _packTimer = _timer(packEvery, () {
      unawaited(packOldPatches().whenComplete(packsAtRest));
    });
  }

  /// Packs the patches nobody works on (S863; [PackedPatches]), [packAtOnce]
  /// at most: a unit's a week after it landed or was dropped, unless one
  /// that's open is built over it, and a commit's a week after it was kept,
  /// unless a land holds it still. None while a land runs, whose checks have
  /// the PC, or while a backup reads them ([disk]).
  Future<void> packOldPatches() async {
    final before = _now().subtract(PackedPatches.after);
    try {
      await whole;
      final needed = {for (final unit in _basesOfOpen()) unit.id};
      final held = {
        for (final land in _open.values)
          for (final entry in land.entries ?? const <LandEntry>[]) ...[
            entry.patch,
            ?entry.remade?.patch,
          ],
      };
      final teams = {for (final unit in _units.values) unit.coordinatorChatId};
      var left = packAtOnce;
      for (final team in teams) {
        final patches = await files.patchesIn(team, packed: false);
        final packable = <String>[];
        for (final MapEntry(key: path, value: name) in patches.entries) {
          if (packable.length == left) break;
          if (held.contains(path)) continue;
          if (name != null) {
            final unit = _named(team, name);
            if (unit == null ||
                !_isOver(unit) ||
                needed.contains(unit.id) ||
                !(unit.landedAt ?? unit.steppedAt).isBefore(before)) {
              continue;
            }
          }
          final stat = await File(path).stat();
          if (stat.type == FileSystemEntityType.file &&
              stat.size >= PackedPatches.leastPacked &&
              stat.modified.isBefore(before)) {
            packable.add(path);
          }
        }
        for (final path in packable) {
          if (_closed) return;
          final done = await disk.tidy(() async {
            final why = await PackedPatches.pack(path, before: before);
            if (why != null) _log('$path not packed: $why');
          });
          if (!done) return;
          left--;
        }
        if (left == 0) return;
      }
    } on Object catch (error) {
      _log('the old patches not packed: $error');
    }
  }

  /// What [remade], a land's, says was made again of its patch, as
  /// [RemadePatch.words] says it.
  static String _remadeWords(LandRemade remade) => RemadePatch(
    made: true,
    generated: remade.generated ?? const [],
    migration: switch (remade.follows) {
      final follows? => RemadeMigration(
        replaced: remade.replaced,
        follows: follows,
        version: remade.migration,
      ),
      null => null,
    },
  ).words;

  /// The patch [unit]'s last land kept for its round, its migration (S496)
  /// or its generated code (S759) made again over that land's tip; null for
  /// none. By the index of the lands' entries (S597): the last land's entry
  /// of its round's patch.
  Future<LandRemade?> _remadeOf(TeamUnit unit) async {
    final round = await _patchToLand(unit);
    final entry = await withSession(
      (session) => LandEntryIndex.db.findFirstRow(
        session,
        where: (t) =>
            t.unit.equals(unit.id) &
            t.patch.equals(round) &
            t.entry.notEquals(null),
        orderByList: (t) => [t.landId.desc(), t.entry],
      ),
    );
    return entry?.remade;
  }

  /// `ruddr team report [--since <since>]` (S357; SPEC §20): the caller's
  /// team's units added since [since] ([reportSince]), the last day's
  /// without it, the newest last, each with its rounds, its findings by
  /// kind and each round's tokens by member ([reportLines]). A request
  /// goes to the unit its member held then, among every unit of the team
  /// that held one since; its members' are each of the team's chats by
  /// that name, as [tokensOf] reads them.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a [since] it can't read, or one to come.
  Future<String> report(String token, String? since) async {
    final caller = await _caller(token);
    final teamId = _teamOf(caller);
    final now = _now();
    final from = reportSince(since, now, dateTimeOf: Wakes.dateTimeOf);
    if (from == null) {
      throw _invalid(
        'no time $since: name a date, as 2026-11-28 or 11-28, or a date and '
        'time, as 2026-11-28T09:00, not one to come',
      );
    }
    final units = unitsOf(teamId);
    final shown = [
      for (final unit in units)
        if (!unit.addedAt.isBefore(from)) unit,
    ]..sort((a, b) => a.addedAt.compareTo(b.addedAt));
    if (shown.isEmpty) return 'no units added since ${timeNamed(from, null)}';
    // Those whose holds may take a request made since: one shown, one that
    // stepped since, or one held still.
    final held = [
      for (final unit in units)
        if (!unit.steppedAt.isBefore(from) ||
            !unit.addedAt.isBefore(from) ||
            unit.status == UnitStatus.working ||
            unit.status == UnitStatus.fixing ||
            unit.status == UnitStatus.review)
          unit,
    ];
    final steps = <int, List<UnitStep>>{};
    for (final step in await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) => t.unitId.inSet({for (final unit in held) unit.id!}),
        orderBy: (t) => t.id,
      ),
    )) {
      (steps[step.unitId] ??= []).add(step);
    }
    final requests = <String, List<RequestTokens>>{};
    for (final member in team.membersOf(teamId)) {
      final made = await tokensOf?.call(member.id!) ?? const [];
      (requests[member.memberName!] ??= []).addAll([
        for (final request in made)
          if (!request.at.isBefore(from)) request,
      ]);
    }
    return reportLines(
      shown: shown,
      held: held,
      steps: steps,
      requests: requests,
      now: now,
      statusOf: _statusOf,
    ).join('\n');
  }

  // A member's verbs.

  /// The caller's unit, as `ruddr unit next` prints it: the one it works
  /// on, its findings first, else its next, which it starts; for a
  /// reviewer, the unit to review, its worktree made and its patch
  /// applied. After a compaction, the same call brings it back. One the
  /// team's settings compact the caller before isn't handed here, as the
  /// caller's turn runs: it comes as a line once the caller rests and is
  /// compacted. Nor is one its role starts it fresh before (S125): it comes
  /// as a line in the fresh session.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a coordinator.
  Future<String> next(String token) async {
    final caller = await _member(token);
    final teamId = caller.coordinatorChatId!;
    final name = caller.memberName!;
    final TeamUnit waiting;
    switch (_aheadOf(teamId, name)) {
      case _InHand(:final unit):
        return _nextOf(unit, caller);
      case _NothingAhead():
        return _nothingFor(teamId, name);
      case _Waiting(:final unit):
        waiting = unit;
    }
    if (await _freshFirst(caller.id!, waiting)) {
      return 'unit ${waiting.name} is your next, in a fresh session, as your '
          'role says: end your turn, and it comes there as a line';
    }
    if (_compactsFirst(caller.id!, waiting)) {
      return 'unit ${waiting.name} is your next, after your compaction: end '
          'your turn, and it comes as a line once you\'re compacted';
    }
    // Handed meanwhile, as its rest's handing may have just done.
    final handed =
        await _hand(caller.id!, waiting, line: false) ??
        _inHandOf(teamId, name);
    if (handed != null) return _nextOf(handed, caller);
    final left = _units[waiting.id];
    // Its review can't be made: the next of the queue is the caller's.
    if (left != null && _isUnmade(left)) return next(token);
    return left?.status == UnitStatus.fixing
        ? 'nothing for you: ${waiting.name}\'s patch went back to '
              '${waiting.member}'
        : _nothingFor(teamId, name);
  }

  /// What member [name] of team [teamId] takes up next, as `ruddr unit
  /// next` reads it and a done's last words say it (L254): the unit in its
  /// hand, else the one waiting to be handed it ([_nextToHand]), else none.
  _Ahead _aheadOf(int teamId, String name) {
    if (_inHandOf(teamId, name) case final unit?) return _InHand(unit);
    if (_nextToHand(teamId, name) case final unit?) return _Waiting(unit);
    return const _NothingAhead();
  }

  /// `ruddr unit next`'s words for member [name] of team [teamId] with
  /// nothing to take now: its queue, what waits in it, or that it's empty.
  String _nothingFor(int teamId, String name) {
    final queue = _queueAfter(teamId, name, null);
    return queue.isEmpty
        ? 'nothing for you: your queue is empty'
        : ['nothing for you now', ...queue].join('\n');
  }

  /// Hands the caller's unit [unit] on, done with its patch at [patch], its
  /// report at [report] (S794), or both, each an absolute path, and [note]: to
  /// its reviewer, or the coordinator for a light one. One still queued is
  /// started and handed on in one step (S688), whichever unit the caller has in
  /// hand, which stays there. A patch must apply ([_patchChecked]); a report is
  /// a Markdown file, kept as it stands now, a round's beside another's. A unit
  /// with a report and no patch lands nothing: it's done as it passes ([pass]).
  /// Returns the CLI's line, as `S79 · to server-reviewer, round 1 · sha256
  /// 3b10923f1846 · end your turn: your next comes as a line`, a report's
  /// sha256 said as one, its last words from what the member takes up next
  /// ([_aheadOf]): the unit it holds to go on with, a line to come, or `ruddr
  /// unit next`'s words for nothing to take.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a unit not the caller's, one it can't hand in now
  /// ([_notHandedIn]), neither file, a patch that can't be read or doesn't
  /// apply, a report that can't be read or isn't Markdown, or a
  /// team whose settings put it where it can't be ([_placeOf]); `notFound`
  /// for a unit the team hasn't; `failed` when git fails for a reason of
  /// its own, no patch's (S703).
  Future<String> done(
    String token,
    String unit,
    String? patch,
    String note, {
    String? report,
  }) async {
    final caller = await _member(token);
    final teamId = caller.coordinatorChatId!;
    final named = _unitIn(teamId, unit);
    _mustBeMembers(named, caller);
    if (_notHandedIn(named) case final why?) {
      throw _invalid('${named.name} is ${_statusOf(named)}: $why');
    }
    if (patch == null && report == null) {
      throw _invalid(
        'give its patch, --patch <file>, its report, --report <file>, or '
        'both',
      );
    }
    if (patch != null && !await _holdsText(patch)) {
      throw _invalid('no patch at $patch');
    }
    if (report != null && !await _holdsText(report)) {
      throw _invalid('no report at $report');
    }
    if (report != null && !isMarkdownFile(report)) {
      throw _invalid('$report is no Markdown file, as a report is');
    }
    final checked = patch == null ? null : await _patchChecked(named, patch);
    // What it leaves and the tests it changes, refused here so no review
    // round goes on them (S373; checks.md, checks 2 and 5).
    final left = _leftToNone(named, [note]);
    if (left.isNotEmpty) {
      throw _invalid(
        '${_leavesWords(named.name, left)}: name the unit that takes it, or '
        'ask for one with ruddr unit ask ${named.name}; Leaves: none when '
        'nothing is left',
      );
    }
    final unnamed = checked == null
        ? const <PinnedChange>[]
        : await _unnamedChanges(checked.folder, patch!, note);
    if (unnamed.isNotEmpty) {
      throw _invalid(
        '${_changesWords(named.name, unnamed)}\nname the decision that '
        'changed their rule on a line of your note, as Changes: '
        '<topic>/p<n> <option>',
      );
    }
    // Copied and hashed before the units' lock, and kept as its round's
    // once the lock takes the hand-in (S599).
    final staged = <String, ({String staged, String sha})>{};
    try {
      for (final (what, file) in [('patch', patch), ('report', report)]) {
        if (file == null) continue;
        staged[what] = await files.stageFile(teamId, file);
      }
      return await _locked(() async {
        final current = _units[named.id]!;
        // One still queued may have gone to another member meanwhile (S688).
        _mustBeMembers(current, agents.chat(caller.id!) ?? caller);
        // A hand-in its checks held while another took the next round, and
        // that round's findings came, goes no further: it was made for the
        // round it saw (S599). One handed to its member meanwhile is the
        // same round's.
        if (current.round != named.round || _notHandedIn(current) != null) {
          throw _invalid('${current.name} is ${_statusOf(current)} now');
        }
        final starts = current.status == UnitStatus.queued;
        final round = current.round + 1;
        // Its copy, [what] it is, kept at [path], and its sha256; null for
        // none.
        Future<({String path, String sha})?> kept(
          String what,
          String path,
        ) async {
          final copy = staged.remove(what);
          if (copy == null) return null;
          await files.keep(copy.staged, path);
          return (path: path, sha: copy.sha);
        }

        final keptPatch = await kept(
          'patch',
          files.patchOf(teamId, current.name, round),
        );
        final keptReport = await kept(
          'report',
          files.reportOf(teamId, current.name, round),
        );
        final at = _now().toUtc();
        final saved = await _write(
          current.copyWith(
            status: UnitStatus.review,
            round: round,
            patchSha: keptPatch?.sha,
            reportSha: keptReport?.sha,
            startedAt: starts ? at : current.startedAt,
            doneAt: at,
            handedAt: null,
          ),
          steps: [
            if (starts)
              _stepOf(
                UnitStepKind.started,
                current.member,
                round: current.round,
              ),
            _stepOf(
              UnitStepKind.done,
              current.member,
              text: note.trim().isEmpty ? null : note,
              patchSha: keptPatch?.sha,
              base: checked?.base,
              over: checked == null
                  ? null
                  : [
                      for (final each in checked.chain)
                        '${each.name}:${each.round}'
                            '${each.patchSha == null ? '' : ':${each.patchSha}'}',
                    ],
            ),
          ],
          lines: [
            if (current.reviewer == null)
              _wakeOf(
                current,
                [
                  'unit ${current.name} done, light, round $round, by '
                      '${current.member}',
                  for (final (what, file) in [
                    ('patch', keptPatch),
                    ('report', keptReport),
                  ])
                    if (file case (:final path, :final sha)?)
                      'its $what $path · sha256 $sha',
                  'ruddr unit findings ${current.name}, or unit '
                      'pass ${current.name}'
                      '${note.trim().isEmpty ? '' : '\n${note.trim()}'}',
                ].join(' · '),
              ),
          ],
        );
        _changed(saved);
        // A member that holds another unit goes on with it: no line comes
        // for it at its rest, as [_consider] hands nothing to a member with
        // one in hand (L254).
        final ahead = switch (_aheadOf(teamId, saved.member)) {
          _InHand(:final unit) => 'go on with ${unit.name} · ruddr unit next',
          _Waiting() => 'end your turn: your next comes as a line',
          _NothingAhead() => _nothingFor(teamId, saved.member),
        };
        return [
          '${saved.name} · to ${saved.reviewer ?? 'the coordinator'}, '
              'round $round',
          if (keptPatch?.sha case final sha?) 'sha256 ${sha.substring(0, 12)}',
          if (keptReport?.sha case final sha?)
            'its report\'s sha256 ${sha.substring(0, 12)}',
          ahead,
        ].join(' · ');
      });
    } finally {
      // Not kept: the lock refused the hand-in.
      for (final copy in staged.values) {
        await files.drop(copy.staged);
      }
    }
  }

  /// Whether there's a file at [path], and it isn't empty.
  static Future<bool> _holdsText(String path) async =>
      await File(path).exists() && await File(path).length() > 0;

  /// Checks that [patch], the one [unit] is handed in with, applies, as it
  /// stands or three-way (S298), on the coordinator's HEAD, or its team's
  /// worktree's when its settings give it one ([_placeOf]), over the patches
  /// of the units it's built over, the whole chain of those not landed yet
  /// ([_overChain]), passed or still in review: that folder, the commit it
  /// was checked on, null for one with none, and that chain.
  ///
  /// Throws [AgentException]: `invalid` for a patch that doesn't apply, or a
  /// team whose settings put it where it can't be; `failed` when git fails
  /// for a reason of its own (S703); `unavailable` once the server stops.
  Future<({String folder, String? base, List<TeamUnit> chain})> _patchChecked(
    TeamUnit unit,
    String patch,
  ) async {
    final place = await _placeOf(agents.chat(unit.coordinatorChatId)!);
    final chain = _overChain(unit);
    // The commit it's checked on, where a team's review reads it once HEAD
    // moved on (S131).
    String? base;
    try {
      base = await worktrees.headOf(place.folder);
    } on ReviewWorktreeException {
      base = null;
    }
    // A patch that conflicts in nothing but its migration registry (S496)
    // and its project's generated code (S759), as a sibling's land leaves
    // one, has them made again to know it applies, and nothing kept: its
    // review and its land make them again over their own trees.
    final ReviewWorktreeException? conflict;
    try {
      conflict = await worktrees.conflictOf(
        place.folder,
        [...await _patchesOf(chain), patch],
        at: base ?? 'HEAD',
        what: ReviewWorktrees.reviewOf([unit.name]),
        migrations: MigrationRemake.remake,
        generators: _generatorsOf(place.project),
      );
    } on RemakeStopped {
      throw _restarting('${unit.name} wasn\'t handed in: hand it in');
    }
    if (conflict case ReviewWorktreeException(:final message, patch: null)) {
      throw _gitFailed('${unit.name} wasn\'t handed in', message);
    }
    if (conflict case ReviewWorktreeException(
      message: final words,
    )) {
      final over = await _baseItAppliesOver(
        unit,
        chain,
        patch,
        conflict,
        place,
        base ?? 'HEAD',
      ).timeout(_hintWithin, onTimeout: () => null);
      throw _invalid(
        '${unit.name}\'s patch doesn\'t apply on ${place.head}'
        '${chain.isEmpty ? '' : ' over ${_namesOf(chain)}'}: $words'
        '${await _logNamed(unit, conflict)}'
        '${over == null ? '' : '\nit applies over ${over.name}, not landed '
                  'yet: ask your coordinator for ruddr unit move '
                  '${unit.name} --over ${over.name}, then hand it in '
                  'again'}',
      );
    }
    return (folder: place.folder, base: base, chain: chain);
  }

  /// Why its member can't hand [unit] in now, after what it is
  /// ([_statusOf]): held, or queued until a land, it goes once `ruddr unit
  /// next` could start it, and one it neither builds nor is to build has
  /// nothing to hand in. Null for one it works on or fixes, or one queued
  /// that nothing holds, which its done starts (S688).
  String? _notHandedIn(TeamUnit unit) => switch (unit.status) {
    UnitStatus.working || UnitStatus.fixing => null,
    UnitStatus.queued when !_waitsForLand(unit) => null,
    UnitStatus.queued => 'hand it in after it',
    UnitStatus.held when _toBuild(unit) =>
      unit.heldUntil == null
          ? 'hand it in once it\'s released'
          : 'hand it in then',
    _ => 'done follows its work or its findings',
  };

  /// Asks the coordinator [text] on unit [unit], the caller's, queued or in
  /// hand, or one it reviews: a question its member goes on with its default
  /// for, or with [block] one it can't go on without. Returns the CLI's
  /// line, as `S79 · asked the coordinator`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a blank question, or a unit neither the caller's
  /// nor one it reviews; `notFound` for a unit the team hasn't.
  Future<String> ask(
    String token,
    String unit,
    String text, {
    bool block = false,
  }) async {
    final caller = await _member(token);
    if (text.trim().isEmpty) {
      throw _invalid(
        "give the question, its default first: unit ask "
        "$unit <<'MD'",
      );
    }
    final named = _unitIn(caller.coordinatorChatId!, unit);
    final name = caller.memberName!;
    if (named.member != name && named.reviewer != name) {
      throw _invalid(
        '${named.name} is ${named.member}\'s: you neither build '
        'nor review it',
      );
    }
    return _locked(() async {
      final asked = _units[named.id]!;
      await _write(
        asked,
        steps: [
          _stepOf(
            block ? UnitStepKind.blocked : UnitStepKind.asked,
            name,
            text: text,
          ),
        ],
        lines: [
          _wakeOf(
            asked,
            block
                ? 'unit ${asked.name} blocked: $name asks · ruddr unit answer '
                      '${asked.name}\n${text.trim()}'
                : 'unit ${asked.name} question from $name · ruddr unit '
                      'answer ${asked.name}\n${text.trim()}',
          ),
        ],
      );
      return '${asked.name} · ${block ? 'blocked: the coordinator is told' : 'asked the coordinator'}';
    });
  }

  // A reviewer's verbs, and the coordinator's at its gate.

  /// Gives unit [unit]'s findings [text] of its review: to its member, at
  /// once. From a third review on, with [repeats], a blocker repeats what
  /// an earlier round fixed, and in a lane that parks repeats the unit
  /// parks as the owner's question instead. The coordinator gives a passed
  /// unit back the same way, in either lane, as after a land that failed
  /// (S110): its next round goes as any round does, and a land that waits
  /// its turn with it leaves the queue unchecked (L300). Returns the CLI's
  /// line, as `S79 · findings to server-implementer, round 1`.
  ///
  /// A reviewer's findings go by their items' kinds ([findingsIn]; S310,
  /// team/p15 A): nits and flags alone never hold a unit, and from round 2
  /// only a blocker does, one that says how it holds ([_heldByKind]); from
  /// round [_parksAt] on, they park the unit at its coordinator, to land
  /// with its flags or split, whatever they say. The coordinator's own, at
  /// its gate or giving a passed unit back, go as they're given.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for blank findings, a unit neither in review nor, for
  /// its coordinator, passed, one whose land is under way, a caller that
  /// isn't its reviewer, or the coordinator for a light one, [repeats]
  /// before a third review, or a reviewer's findings whose kinds hold no
  /// unit; `notFound` for a unit the team hasn't.
  Future<String> findings(
    String token,
    String unit,
    String text, {
    bool repeats = false,
  }) async {
    final caller = await _caller(token);
    if (text.trim().isEmpty) {
      throw _invalid("give the findings: unit findings $unit <<'MD'");
    }
    return _locked(() async {
      final passed = _passedOf(caller, unit);
      final reviewed = passed ?? _reviewedBy(caller, unit);
      if (repeats && reviewed.round < 3) {
        throw _invalid(
          '--repeats is for a third review on: '
          '${reviewed.name} is in its round ${reviewed.round}',
        );
      }
      final byReviewer = passed == null && reviewed.reviewer != null;
      if (byReviewer) _heldByKind(reviewed, text);
      final by = _nameOf(caller);
      final lane = _laneOf(reviewed);
      final round = reviewed.round;
      if (byReviewer && round >= _parksAt) {
        final saved = await _write(
          reviewed.copyWith(status: UnitStatus.parked, handedAt: null),
          steps: [
            _stepOf(UnitStepKind.findings, by, text: text),
            _stepOf(UnitStepKind.parked, by, text: _parkedAtCoordinator),
          ],
          lines: [
            _wakeOf(
              reviewed,
              'unit ${reviewed.name} parked at its coordinator, round $round, '
              'by $by${repeats ? ', who says a blocker repeats what an '
                        'earlier round fixed' : ''}: land it with its flags, '
              'or split it · ruddr unit release ${reviewed.name} --flag, or '
              'ruddr unit release ${reviewed.name} for another round\n'
              '${text.trim()}',
            ),
          ],
        );
        _changed(saved);
        return '${saved.name} · parked at its coordinator, round $round: '
            'land it with its flags, or split it';
      }
      if (repeats && lane.parksRepeats) {
        final saved = await _write(
          reviewed.copyWith(status: UnitStatus.parked, handedAt: null),
          steps: [
            _stepOf(UnitStepKind.findings, by, text: text),
            _stepOf(UnitStepKind.parked, by),
          ],
          lines: [
            _wakeOf(
              reviewed,
              'unit ${reviewed.name} parked, round $round: $by says a '
              'blocker repeats what an earlier round fixed · the owner\'s '
              'decision · ruddr unit release ${reviewed.name}, or with '
              '--flag\n${text.trim()}',
            ),
          ],
        );
        _changed(saved);
        return '${saved.name} · parked: a repeat, for the owner';
      }
      final saved = await _givenFindings(
        reviewed,
        by,
        text,
        also: [
          if (round >= 3 &&
              lane.wakesOnThirdRound &&
              reviewed.reviewer != null &&
              passed == null)
            _wakeOf(
              reviewed,
              'unit ${reviewed.name} findings, round $round, by $by, back to '
              '${reviewed.member}\n${text.trim()}',
            ),
        ],
      );
      return '${saved.name} · findings to ${saved.member}${_inRound(saved)}';
    });
  }

  /// Gives [unit] back to its member, in review or passed, with [by]'s
  /// findings [text], which start its next round, and writes [also] with
  /// them: its reviewer's, or its coordinator's of one that passed, by
  /// [findings] or, for one that goes in with others, by [release]. Within the
  /// units' lock.
  Future<TeamUnit> _givenFindings(
    TeamUnit unit,
    String by,
    String text, {
    List<_Line> also = const [],
  }) async {
    final saved = await _write(
      unit.copyWith(
        status: UnitStatus.fixing,
        goesInWith: null,
        handedAt: _now().toUtc(),
      ),
      steps: [_stepOf(UnitStepKind.findings, by, text: text)],
      lines: [?_findingsTo(unit, by, text), ...also],
    );
    _changed(saved);
    return saved;
  }

  /// Passes unit [unit]'s review: it's ready to land, which wakes the
  /// coordinator; one whose result is a report is done with it, and reads as
  /// reported, as nothing of it lands (S794; [_reportEnds]). Its [note], the
  /// nits and flags that ride the pass (S310; team/p15 A), is kept as the
  /// pass's step and comes under the coordinator's line. Returns the CLI's
  /// line, `S79 · passed, round 2`.
  ///
  /// With [tests], the absolute path of its reviewer's tests patch (S513;
  /// the reviewer's role, on a shared-state unit), it passes with the
  /// patch its round lands as with them, over the units it's built over
  /// ([_withTests]): its reviewer's changes to each test file, read
  /// against its review worktree as it was made and merged with what
  /// changed under it since, and its own changes besides. That's the patch
  /// it lands ([_patchToLand]), kept beside its
  /// round's with [tests]'s copy ([UnitFiles.keepPassed]); its sha256 is
  /// the unit's, which the line prints, as
  /// `S79 · passed, round 2 · sha256 3b10923f1846`. Its tests pinned to a
  /// decision are read in it, over those units ([_passable]).
  ///
  /// Throws [AgentException]: as [findings] for the caller and the unit;
  /// `invalid` for a [note] holding a blocker, which goes as findings; for
  /// [tests] that can't be read, change a file that isn't a test or a
  /// test's support, lack a test file its patch changes, don't apply on
  /// its coordinator's HEAD, change a file only the units under it
  /// change, or don't merge with what changed under it since its review
  /// worktree was made, each naming its file; or when its patch doesn't
  /// apply there over them.
  Future<String> pass(
    String token,
    String unit, {
    String note = '',
    String? tests,
  }) async {
    final caller = await _caller(token);
    final kept = _passNote(note, unit);
    final reviewed = _reviewedBy(caller, unit);
    final teamId = reviewed.coordinatorChatId;
    final report = UnitRows.isReport(reviewed);
    if (report && tests != null) {
      throw _invalid(
        '${reviewed.name} handed in a report, which has no tests: pass it '
        'without --tests',
      );
    }
    final composed = tests == null ? null : await _withTests(reviewed, tests);
    final fresh = report
        ? await _freshOfLanding(teamId, [reviewed])
        : const <int, StartsFresh>{};
    var ended = const <TeamUnit>[];
    ({String tests, String passed, String sha})? staged;
    try {
      await _passable(
        reviewed,
        kept,
        report
            ? null
            : composed?.patch ??
                  files.patchOf(teamId, reviewed.name, reviewed.round),
        at: composed?.base ?? 'HEAD',
      );
      // Its tests patch and the patch it lands as, written and hashed
      // before the units' lock, and kept beside its round's patch within it
      // (S599; [UnitFiles.stage]).
      if (composed != null) {
        staged = (
          tests: await files.stage(teamId, composed.tests),
          passed: await files.stage(teamId, composed.bytes),
          sha: sha256.convert(composed.bytes).toString(),
        );
      }
      final line = await _locked(() async {
        final current = _reviewedBy(caller, unit);
        if (current.round != reviewed.round ||
            current.patchSha != reviewed.patchSha) {
          throw _invalid(
            '${current.name}\'s patch changed as you passed it: pass it again',
          );
        }
        final by = _nameOf(caller);
        final wakes = current.reviewer != null && _laneOf(current).wakesOnPass;
        if (report) {
          ended = await _reportEnds(
            current,
            steps: [
              _stepOf(
                UnitStepKind.passed,
                by,
                text: kept.isEmpty ? null : kept,
              ),
            ],
            lines: [
              if (wakes)
                _wakeOf(
                  current,
                  'unit ${current.name} reported, round ${current.round}, '
                  'passed by $by · its report ${_reportOf(current)}'
                  '${kept.isEmpty ? '' : '\n$kept'}',
                ),
            ],
            fresh: fresh,
          );
          return '${current.name} · passed, round ${current.round}: reported';
        }
        String? passed;
        if (staged case (:final tests, passed: final lands, :final sha)?) {
          await files.keep(
            tests,
            files.testsPatchOf(teamId, current.name, current.round),
          );
          await files.keep(
            lands,
            files.passedPatchOf(teamId, current.name, current.round),
          );
          staged = null;
          passed = sha;
        }
        final sha = passed ?? current.patchSha;
        final saved = await _write(
          current.copyWith(
            status: UnitStatus.passed,
            passedAt: _now().toUtc(),
            handedAt: null,
            patchSha: sha,
          ),
          steps: [
            _stepOf(
              UnitStepKind.passed,
              by,
              text: kept.isEmpty ? null : kept,
              patchSha: sha,
            ),
          ],
          lines: [
            if (wakes)
              _wakeOf(
                current,
                'unit ${current.name} passed, round ${current.round}, by $by '
                '· sha256 ${sha?.substring(0, 12)} · ruddr unit '
                'land ${current.name}${kept.isEmpty ? '' : '\n$kept'}',
              ),
          ],
        );
        _changed(saved);
        return '${saved.name} · passed, round ${saved.round}'
            '${passed == null ? '' : ' · sha256 ${passed.substring(0, 12)}'}';
      });
      await _reviewsGone(teamId, ended);
      return line;
    } finally {
      await composed?.scratch.delete(recursive: true);
      // Not kept: the lock refused the pass.
      if (staged case (:final tests, :final passed, sha: _)?) {
        await files.drop(tests);
        await files.drop(passed);
      }
    }
  }

  /// The note [note] of a pass of [unit], as its step keeps it: its nits and
  /// flags (S310). Throws [AgentException] `invalid` for one that holds a
  /// blocker.
  static String _passNote(String note, String unit) {
    if (findingsIn(note).any((item) => item.kind == FindingKind.blocker)) {
      throw _invalid(
        "a blocker holds the unit: give it with ruddr unit findings $unit "
        "<<'MD'",
      );
    }
    return note.trim();
  }

  /// Passes the caller's team's units [units], read by mail by [reader], a
  /// reviewer of its team's, to go in with [goesInWith], as `the seventh
  /// part` (S1031; lands.md, *A line of units*): joined into a line laid on a
  /// machine of the team's own, their work is done, even that of one its
  /// member's queue still has waiting, and they wait to land with the others
  /// of it, which `unit land --line` takes ([landLine]) and no land of their
  /// own does ([_toLand]). Each leaves its member's order or its reviewer's at
  /// once, whoever has it in hand told so, and the next one starts. Its pass
  /// is its [reader]'s step, which says what it goes in with, then the [note]
  /// of its nits and flags. One passed already, with others or not, goes in
  /// with these from now on. Returns the CLI's line, as `S80 S81 · passed,
  /// read by server-reviewer · go in with the seventh part`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a name
  /// that isn't one line, a [reader] that reviews none of its team's units, a
  /// [note] holding a blocker, or a unit parked, landed or dropped, or held
  /// from its park, one queued to land, or one whose result is a report, which
  /// lands nothing; `notFound` for one the team hasn't. None is passed unless
  /// all may be. Each is written by itself, as [hold] and [release] write
  /// theirs: called again, one that stopped midway passes the rest.
  Future<String> passIn(
    String token,
    List<String> units, {
    required String goesInWith,
    required String reader,
    String note = '',
  }) async {
    final caller = await _coordinator(token);
    final name = goesInWith.trim();
    if (name.isEmpty || name.contains('\n')) {
      throw _invalid(
        'name what they go in with on one line, as --in "the seventh part"',
      );
    }
    final kept = _passNote(note, units.firstOrNull ?? '<unit>');
    return _locked(() async {
      final passed = <int, TeamUnit>{
        for (final named in units)
          if (_unitIn(caller.id!, named) case final unit) unit.id!: unit,
      }.values.toList();
      for (final unit in passed) {
        if (!const {
          UnitStatus.queued,
          UnitStatus.working,
          UnitStatus.fixing,
          UnitStatus.review,
          UnitStatus.passed,
        }.contains(_stood(unit))) {
          throw _invalid(
            '${unit.name} is ${_statusOf(unit)}: --in takes a unit queued, '
            'worked on, in review or passed, or held from there',
          );
        }
        if (_landOfUnit(unit.id!) case final land?) {
          throw _invalid('${unit.name} ${_inLand(land, unit)}');
        }
        if (UnitRows.isReport(unit)) {
          throw _invalid(
            '${unit.name} handed in a report, which lands nothing: pass it '
            'without --in',
          );
        }
        if (!_readersOf(unit).contains(reader)) {
          throw _invalid(
            '$reader reviews no unit of your team: name who read '
            '${unit.name}, --read <reviewer>',
          );
        }
      }
      final at = _now().toUtc();
      for (final unit in passed) {
        final saved = await _write(
          unit.copyWith(
            status: UnitStatus.passed,
            goesInWith: name,
            heldFrom: null,
            heldUntil: null,
            // One that passed already did so then.
            passedAt: _stood(unit) == UnitStatus.passed ? unit.passedAt : at,
            handedAt: null,
          ),
          steps: [
            _stepOf(
              UnitStepKind.passed,
              reader,
              text: [
                'goes in with $name',
                if (kept.isNotEmpty) kept,
              ].join('\n'),
            ),
          ],
          lines: [
            if (unit.handedAt != null)
              ?_lineTo(
                _holderOf(unit),
                unit,
                'unit ${unit.name} is passed, read by $reader, and goes in '
                'with $name: '
                '${unit.status == UnitStatus.review ? 'leave its review' : 'keep your work on it as a patch and take it out of your tree'}',
              ),
          ],
        );
        _changed(saved);
      }
      return '${[for (final unit in passed) unit.name].join(' ')} · passed, '
          'read by $reader · go${passed.length == 1 ? 'es' : ''} in with $name';
    });
  }

  /// Whether [unit] passed to go in with others, and waits to land in their
  /// line ([passIn], S1031).
  static bool _goesIn(TeamUnit unit) =>
      unit.status == UnitStatus.passed && unit.goesInWith != null;

  /// Where [unit] stands, or stood as it was held.
  static UnitStatus? _stood(TeamUnit unit) =>
      unit.status == UnitStatus.held ? unit.heldFrom : unit.status;

  /// Who may read [unit] by mail, that reading its pass: its reviewer, a light
  /// one's coordinator, at its gate, and each other reviewer of its team's.
  Set<String> _readersOf(TeamUnit unit) => {
    unit.reviewer ?? TeamService.coordinator,
    for (final other in _units.values)
      if (other.coordinatorChatId == unit.coordinatorChatId) ?other.reviewer,
  };

  /// What [land], an open one, says of [unit], one of its units, to a call
  /// that would take [unit] from under it: that it lands now, or how its land
  /// comes out of the queue first.
  String _inLand(UnitLand land, TeamUnit unit) => _waits(land) == 0
      ? 'lands now'
      : 'is queued to land: take its land out of the queue first, ruddr unit '
            'move ${unit.name} --out';

  /// Unit [unit]'s round's patch with its reviewer's tests, the tests
  /// patch at [tests] (S513; [ReviewWorktrees.withTests]): the bytes of
  /// [tests]; the patch it lands as, over the units it's built over at its
  /// coordinator's HEAD, its [base], with its copy in a [scratch] folder of
  /// its own, at [patch], for its checks before it's kept, which its
  /// caller deletes.
  ///
  /// Throws [AgentException] `invalid` for [tests] that can't be read, or
  /// whose files [testedFilesOf] refuses, or that don't apply so, or that
  /// change a file only the units under it change otherwise, each naming
  /// its file.
  Future<
    ({
      List<int> tests,
      List<int> bytes,
      String base,
      Directory scratch,
      String patch,
    })
  >
  _withTests(TeamUnit unit, String tests) async {
    final List<int> theirs;
    try {
      theirs = await File(tests).readAsBytes();
    } on FileSystemException {
      throw _invalid('no tests patch at $tests');
    }
    final own = files.patchOf(unit.coordinatorChatId, unit.name, unit.round);
    await PackedPatches.putBack(own);
    final List<String> tested;
    try {
      tested = testedFilesOf(
        utf8.decode(await File(own).readAsBytes(), allowMalformed: true),
        utf8.decode(theirs, allowMalformed: true),
      );
    } on TestsPatchRefused catch (refused) {
      throw _invalid(
        refused.lacks
            ? '$tests lacks ${refused.path}, which ${unit.name}\'s patch '
                  'changes: a tests patch holds every test file\'s changes '
                  'from HEAD, rewritten or not'
            : '$tests changes ${refused.path}, which isn\'t a test or a '
                  'test\'s support: a tests patch holds only files under a '
                  'test/ or integration_test/ folder',
      );
    } on FileSystemException {
      throw _invalid('no patch at $own');
    }
    final place = await _placeOf(agents.chat(unit.coordinatorChatId)!);
    final chain = _overChain(unit);
    final over = chain.isEmpty ? '' : ' over ${_namesOf(chain)}';
    final generators = _generatorsOf(place.project);
    final ({
      List<int> patch,
      String base,
      List<String> foreign,
      List<String> unmerged,
    })
    composed;
    try {
      composed = await worktrees.withTests(
        place.folder,
        chain: await _patchesOf(chain),
        own: own,
        tests: tests,
        // What a generator writes among them stays as its member has it, made
        // again as it lands (S759).
        files: [
          for (final file in tested)
            if (!generators.any((each) => partHas(each.paths, file))) file,
        ],
        generators: generators,
        reviewed: await files.readReviewTree(
          unit.coordinatorChatId,
          unit.name,
          unit.round,
        ),
        what: ReviewWorktrees.reviewOf([unit.name]),
      );
    } on ReviewWorktreeException catch (error) {
      if (error.patch == null) {
        throw _gitFailed('${unit.name} wasn\'t passed', error.message);
      }
      throw _invalid(
        error.patch == tests
            ? '$tests doesn\'t apply as ${unit.name}\'s review worktree was '
                  'made: $error'
            : '${unit.name}\'s patch doesn\'t apply on ${place.head}$over: '
                  '$error${await _logNamed(unit, error)}',
      );
    }
    if (composed.foreign.isNotEmpty) {
      throw _invalid(
        '$tests changes ${wordList(composed.foreign)}, which '
        '${unit.name}\'s patch doesn\'t change and ${_namesOf(chain)} '
        '${chain.length == 1 ? 'changes' : 'change'}: a tests patch '
        'rewrites its own unit\'s tests, and leaves the files of the units '
        'under it as its review worktree has them',
      );
    }
    if (composed.unmerged.isNotEmpty) {
      throw _invalid(
        '$tests changes ${wordList(composed.unmerged)}, which changed under '
        '${unit.name} since its review worktree was made$over, and the two '
        'don\'t merge: make your changes again over ${unit.name} as it '
        'stands now',
      );
    }
    final scratch = await Directory.systemTemp.createTemp('ruddr-pass.');
    final patch = '${scratch.path}/${unit.name}.patch';
    try {
      await File(patch).writeAsBytes(composed.patch, flush: true);
    } catch (_) {
      await scratch.delete(recursive: true);
      rethrow;
    }
    return (
      tests: theirs,
      bytes: composed.patch,
      base: composed.base,
      scratch: scratch,
      patch: patch,
    );
  }

  /// Refuses the pass of [unit] with [note] (S373; checks.md, checks 2
  /// and 5): a `Leaves:` line of [note] that names no unit that takes it
  /// ([_leftToNone]), or a test pinned to a decision that [patch], the
  /// patch it passes with, its round's or that with its reviewer's tests
  /// (S513), changes or drops, which its done's `Changes:` doesn't name
  /// ([_unnamedChanges]); [patch] applies on [at], a commit or a tree, and is
  /// null for a report, which changes none (S794).
  ///
  /// Throws [AgentException] `invalid` for either, or for tests that
  /// can't be read before its patch.
  Future<void> _passable(
    TeamUnit unit,
    String note,
    String? patch, {
    required String at,
  }) async {
    final left = _leftToNone(unit, [note]);
    if (left.isNotEmpty) {
      throw _invalid(
        '${_leavesWords(unit.name, left)}: name the unit that takes it, one '
        'of the team\'s not dropped; Leaves: none when nothing is left',
      );
    }
    if (patch == null) return;
    final coordinator = agents.chat(unit.coordinatorChatId)!;
    final unnamed = await _unnamedChanges(
      (await _placeOf(coordinator, checked: false)).folder,
      patch,
      (await _lastStep(unit, UnitStepKind.done))?.text,
      at: at,
    );
    if (unnamed.isNotEmpty) {
      throw _invalid(
        '${_changesWords(unit.name, unnamed)}\n${_backFor(unit.name)}',
      );
    }
  }

  /// The words of each `Leaves:` line of [notes], [unit]'s done's or
  /// pass's, that names no other unit of its team that takes it, one not
  /// dropped (S373; checks.md, check 2), as the line has them: `Leaves:
  /// none` or `Leaves: nothing` alone leaves nothing (L358). [kept], it's
  /// what a land reads, where the drop of the unit a line names may have
  /// written that it won't be built (S721; [_unbuilt]).
  List<String> _leftToNone(
    TeamUnit unit,
    Iterable<String?> notes, {
    bool kept = false,
  }) => [
    for (final note in notes)
      for (final words in labelledIn(note ?? '', 'Leaves'))
        if (!saysNothing(words) &&
            !_namesTakingUnit(unit, words) &&
            !(kept && words.contains(_unbuilt)))
          words,
  ];

  /// Whether [words] name a unit of [unit]'s team but [unit] that takes
  /// what it leaves: any but a dropped one, a landed one too, which took
  /// it already, as one landed while [unit] waited does (L474).
  bool _namesTakingUnit(TeamUnit unit, String words) =>
      _unitWord.allMatches(words).any((match) {
        final named = _named(unit.coordinatorChatId, match[0]!);
        return named != null &&
            named.id != unit.id &&
            named.status != UnitStatus.dropped;
      });

  /// Unit [unit]'s [left], its `Leaves:` lines that name no unit that
  /// takes it, a dropped one or none, as a refusal says them.
  static String _leavesWords(String unit, List<String> left) =>
      '$unit ${_leavesToNone(left)}';

  /// [_leavesWords], after the unit's name.
  static String _leavesToNone(List<String> left) =>
      'leaves ${wordList([for (final words in left) '"$words"'])} to no unit '
      'of the team';

  /// The tests pinned to a decision that the patch at [patch] changes or
  /// drops, read in [cwd]'s repository ([pinnedChangesOf]) as it applies
  /// on [at], `HEAD` unless given, when no `Changes:` line of [note], its
  /// done's, names a decision, the one that changed their rule (S373;
  /// checks.md, check 5); none when one does, or it changes none. Which
  /// decision changed each rule is its reviewer's to check.
  ///
  /// Throws [AgentException] `invalid` when the patch can't be read, or a
  /// test file's before isn't in the repository.
  Future<List<PinnedChange>> _unnamedChanges(
    String cwd,
    String patch,
    String? note, {
    String at = 'HEAD',
  }) async {
    if (_namesChange(note)) return const [];
    try {
      return await pinnedChangesOf(
        utf8.decode(await File(patch).readAsBytes(), allowMalformed: true),
        (blob) => worktrees.blobOf(cwd, blob),
        at: at,
      );
    } on PinnedTestsException catch (error) {
      throw _invalid('the tests its patch changes can\'t be read: $error');
    } on FileSystemException {
      throw _invalid('no patch at $patch');
    }
  }

  /// The tests pinned to a decision that the tree or commit [to] changes
  /// or drops from [from], in [cwd]'s repository, as a unit's patch
  /// applied on its land's branch, after those before it, changes them
  /// ([pinnedChangesOf]), when no `Changes:` line of [note], its done's,
  /// names a decision (S373; checks.md, check 5); none when one does.
  /// What a land reads, so a pin that landed since its patch was made
  /// counts.
  ///
  /// Throws [AgentException] `invalid` when they can't be read.
  Future<List<PinnedChange>> _unnamedOn(
    String cwd,
    String from,
    String to,
    String? note,
  ) async {
    if (_namesChange(note)) return const [];
    try {
      return await pinnedChangesOf(
        await worktrees.testsChanged(cwd, from, to),
        (blob) => worktrees.blobOf(cwd, blob),
        at: from,
      );
    } on PinnedTestsException catch (error) {
      throw refusal(
        AgentErrorKind.invalid,
        'the tests its patch changes can\'t be read: $error',
        says: 'The tests its patch changes couldn\'t be read. Try again.',
      );
    } on ReviewWorktreeException catch (error) {
      throw refusal(
        AgentErrorKind.invalid,
        'the tests its patch changes can\'t be read: $error',
        says: 'The tests its patch changes couldn\'t be read. Try again.',
      );
    }
  }

  /// Whether a `Changes:` line of [note], a done's, names a decision, the
  /// one that changed the rule of the pinned tests it changes (S373).
  static bool _namesChange(String? note) => labelledIn(
    note ?? '',
    'Changes',
  ).any((words) => decisionsNamed(words).isNotEmpty);

  /// Refuses [land] where one of its units changes or drops a test pinned
  /// to a decision as its patch applied in [worktree] on [tip], its
  /// branch's, after the patches before it, [trees] the tree each of its
  /// patches left there, in their order, when no `Changes:` line of its
  /// done names a decision (S373; checks.md, check 5): what it lands, so a
  /// pin that landed since its pass, or lands before it in the same land,
  /// counts. Your own commit has no done, and isn't read.
  ///
  /// Throws [_CheckFails] for the first, its patch named, so it goes back
  /// to its member as a check that fails does; [LandException] when its
  /// tests can't be read.
  Future<void> _refusePinned(
    UnitLand land,
    String worktree,
    String tip,
    List<String> trees,
  ) async {
    final entries = _entriesOf(land);
    for (final (at, patch) in land.patches.indexed) {
      if (at >= trees.length) break;
      final entry = entries
          .where((each) => _appliedOf(each) == patch)
          .firstOrNull;
      final unit = switch (entry?.unit) {
        final id? => _units[id],
        null => null,
      };
      if (unit == null) continue;
      final done = await _lastStep(unit, UnitStepKind.done);
      final List<PinnedChange> unnamed;
      try {
        unnamed = await _unnamedOn(
          worktree,
          at == 0 ? tip : trees[at - 1],
          trees[at],
          done?.text,
        );
      } on AgentException catch (error) {
        throw LandException(error.message);
      }
      if (unnamed.isEmpty) continue;
      throw _CheckFails(
        _changesWhy(unit.name),
        tail: _changesLines(unnamed),
        lines: _changesLines(unnamed),
        patch: patch,
        itsOwn: true,
      );
    }
  }

  /// Unit [unit]'s [unnamed] tests, as a refusal says them: a line each,
  /// its file, its description, what the patch did to it and the
  /// decisions it pins.
  static String _changesWords(String unit, List<PinnedChange> unnamed) =>
      '${_changesWhy(unit)}:\n${_changesLines(unnamed)}';

  /// Why unit [unit] is refused for the tests pinned to decisions it
  /// changes, which its done's `Changes:` doesn't name (S373).
  static String _changesWhy(String unit) => '$unit $_changesUnnamed';

  /// [_changesWhy], after the unit's name.
  static const _changesUnnamed =
      'changes tests pinned to decisions, and its done\'s Changes: names no '
      'decision that changed their rule';

  /// [unnamed], a line each: its file, what the patch did to it, its
  /// description and the decisions it pins (S373).
  static String _changesLines(List<PinnedChange> unnamed) => [
    for (final change in unnamed)
      '${change.path} ${change.dropped ? 'drops' : 'changes'} '
          '"${change.test}", pinned to ${wordList(change.decisions)}',
  ].join('\n');

  /// How unit [unit] goes back for a done that names what it must, from
  /// its pass or its land.
  static String _backFor(String unit) =>
      "give it back for a done that names it: ruddr unit findings $unit "
      "<<'MD'";

  // The land's (S80; the land queue, S227).

  /// Queues the caller's units [names], each passed, to land on its
  /// project's branch, or its team's own ([_placeOf], S134), each as a
  /// commit of its own, as `ruddr unit land` does (S227; patches/c5, area
  /// 7 of design/patches): [message] is their messages, a line each in the
  /// order named, or the whole of it for one unit; flags are retired
  /// (S367; state-r3/p4 A), an edge the owner would meet becoming a unit of
  /// its own. It returns at
  /// once, once they're found ready, with their place, and the queue runs
  /// on ([_runLands]), each land checked alone, with the units its own call
  /// names and no other (S243; team/p28 A), in the order they passed, each
  /// after those it's built over. It waits behind the lands called before
  /// it, unless it goes next ([_byTurn]): one whose patches touch no part
  /// waits only for the check under way and for the lands before it that
  /// touch none (S311), and one called with [first], for those and for the
  /// lands that went next before it. Its check: in a scratch
  /// worktree of the branch's tip with their patches applied, the
  /// project's check, then each of its parts' that their patches touch,
  /// each step under its part's guard, else its checker's or its
  /// project's (S537); then a commit each,
  /// the branch moved only from the tip it checked, the index of the tree
  /// that has the branch taking the commits' files, the units landed, the
  /// push, and the project's after-land script for each commit, handed it
  /// and its unit; then the units that start after their land, and the
  /// parts' after-steps, one at a time beside the lands after it
  /// ([_runSteps]). A check that fails is split in two, and again, until
  /// it finds its unit, which goes back to its member with why, as
  /// findings do, and the rest land ([_split], [_givenBack]), never
  /// parting units built one over another (S361): of those, the one whose
  /// patch doesn't apply goes back, the others staying passed, out of the
  /// queue, and for their check that fails, each goes back. What else
  /// fails wakes the coordinator: a check lost in a restart, which commits
  /// nothing and leaves its units passed, a branch that moved, an index
  /// that didn't take the commits' files, a push, the after-land script or
  /// an after-step; once committed, what follows doesn't run, and the
  /// units that start after their land are held, for the coordinator to
  /// release. A land that passes shows in the units' items alone. With
  /// [pr], `--pr`, or its place's `prs: true`, it lands by pull request,
  /// one unit at a time (S425, S571; lands.md): its pull request opened at
  /// once, its CI on GitHub its check, its turn the first whose CI passed
  /// among those that wait, merged there ([_readPulls], [_pullTurns]).
  /// Returns the CLI's line, as `S80 · landing on projects now`, or `S80 ·
  /// queued to land on projects, behind S78 and S79`, or `S80 · landing on
  /// projects by pull request`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, no message, or not one line
  /// for each of several units, several units with [pr] or under its
  /// place's `prs: true`, which names the one to land first ([_oneAtATime],
  /// S571), no gh on this machine for a land by pull request, a unit not
  /// passed or landing now, one built over a unit not landed that the land
  /// doesn't take, one that another unit not landed is built over, unless
  /// [alone] ([_refuseUnder], L276), a project the team's settings have no
  /// land for, a team they put
  /// where it can't be, a branch the repository hasn't, a patch changed
  /// since its pass, or a unit whose patch doesn't apply on the branch
  /// after those it's built over; `notFound` for a unit the team hasn't.
  /// Patches that apply each alone but not together are queued: the check
  /// that applies them finds the unit that doesn't apply after the others.
  Future<String> land(
    String token,
    List<String> names, {
    required String message,
    bool first = false,
    bool alone = false,
    bool pr = false,
  }) async {
    // Nothing is read or written before the start's cleanup ended (S164).
    if (!_cleaned.isCompleted) {
      _log('a land waits for the start\'s cleanup of the lands');
      await _cleaned.future;
    }
    final caller = await _coordinator(token);
    landing.askAgain();
    final teamId = caller.id!;
    if (message.trim().isEmpty) {
      throw _invalid(
        "give the commit's message: unit land ${names.join(' ')} <<'MD'",
      );
    }
    // By pull request with [pr], or its place's `prs: true` (S425), a unit
    // at a time, as a squash merge makes one commit (S571): what the
    // refusals of a stack say then. Its place is checked after them, as
    // before.
    final prs = (await _placeOf(caller, checked: false)).land?.prs ?? false;
    final byPull = pr || prs;
    final units = _toLand(teamId, names, prs: prs);
    if (!alone) _refuseUnder(units, prs: prs);
    if (prs && units.length > 1) {
      final first = _readyOrder(
        units,
        readyAt: (unit) => (unit.passedAt ?? _now()).toUtc(),
        unitOf: (unit) => unit.id!,
      ).first;
      throw _invalid(_oneAtATime(units, first: first));
    }
    if (pr && units.length > 1) {
      throw _invalid(
        'a land by pull request takes one unit: land '
        '${_namesOf(units)} one at a time, or without --pr',
      );
    }
    // Each unit's message, by the order named.
    final named = <int>[];
    for (final name in names) {
      final id = _unitIn(teamId, name).id!;
      if (!named.contains(id)) named.add(id);
    }
    final lines = [
      for (final line in message.trim().split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    if (named.length > 1 && lines.length != named.length) {
      throw _invalid(
        'give one message for each unit, a line each, in the order named: '
        "unit land ${names.join(' ')} <<'MD'",
      );
    }
    final messages = {
      for (final (at, id) in named.indexed)
        id: named.length == 1 ? message.trim() : lines[at],
    };
    final place = await _placeOf(caller);
    final land = _landOf(place);
    final cwd = place.folder;
    final tip =
        await landing.tipOf(cwd, land.branch) ??
        (throw _invalid('$cwd has no branch ${land.branch} to land on'));
    final entries = <LandEntry>[];
    for (final unit in units) {
      final patch = await _patchToLand(unit);
      if (await files.shaOf(patch) != unit.patchSha) {
        throw _invalid('${unit.name}\'s patch changed since its pass: $patch');
      }
      // What it leaves (S373; checks.md, check 2): its done's and its
      // pass's lines, as they are now.
      final notes = (await _notesOf({unit.id!}))[unit.id] ?? const [];
      final left = _leftToNone(unit, [
        for (final note in notes) note.text,
      ], kept: true);
      if (left.isNotEmpty) {
        throw _invalid(
          '${_leavesWords(unit.name, left)}: add the unit that takes it, '
          'then give ${unit.name} back for a done that names it: ruddr unit '
          "findings ${unit.name} <<'MD'",
        );
      }
      entries.add(
        LandEntry(
          unit: unit.id,
          patch: patch,
          sha: unit.patchSha ?? '',
          message: messages[unit.id]!,
          // Flags are retired (S367; state-r3/p4 A): none, as since.
          flags: const [],
          readyAt: (unit.passedAt ?? _now()).toUtc(),
        ),
      );
    }
    if (byPull) _mayPull(pr);
    // Each unit applies on the branch after the units it's built over, as
    // a call of its own would; what they change together is the queue's
    // check to find, which splits it and gives back the unit that doesn't
    // apply after the others. What they touch says whether it goes next.
    // The tests each changes (S373; checks.md, check 5) as it applies on
    // the branch now, after those it's built over: a pin that landed since
    // its pass counts.
    final touched = <String>{};
    for (final unit in units) {
      final done = await _lastStep(unit, UnitStepKind.done);
      var unnamed = const <PinnedChange>[];
      final words = await _tried(
        cwd,
        await _patchesOf([..._overChain(unit), unit]),
        tip,
        ReviewWorktrees.landOf([unit.name]),
        touched,
        generators: _generatorsOf(place.project),
        onTrees: (trees) async {
          final before = trees.length > 1 ? trees[trees.length - 2] : tip;
          unnamed = await _unnamedOn(cwd, before, trees.last, done?.text);
        },
      );
      if (words != null) {
        throw _invalid('${unit.name} doesn\'t apply on ${land.branch}: $words');
      }
      if (unnamed.isNotEmpty) {
        throw _invalid(
          '${_changesWords(unit.name, unnamed)}\n${_backFor(unit.name)}',
        );
      }
    }
    final parts = _partsTouched([
      for (final part in land.parts) (name: part.name, paths: part.paths),
    ], touched);
    final asked = await _queued(
      teamId,
      place,
      _inOrder(entries),
      message.trim(),
      () => _stillAsCalled(entries),
      parts: parts,
      next: first || parts.isEmpty,
      first: first,
      pullRequest: byPull
          ? LandPullRequest(
              branch: 'unit/${units.single.name}',
              jobs: units.single.pullRequest?.jobs,
              here: land.prsHere ? true : null,
            )
          : null,
    );
    return '${_namesOf(units)} · ${_placeLine(asked)}';
  }

  /// Lands a line of the caller's units (S806; lands.md, *A line of units*),
  /// as `ruddr unit land --line` does: what stands between its project's
  /// branch and [commit], as the repository of [folder] names it, a folder on
  /// this PC the call is made from, a commit a unit, whose subject starts
  /// with its name. They land as one pull request, checked once on GitHub as
  /// it stands, and merge with their commits kept, each with its message in
  /// [message], a line each after its unit's name. [reads] is the text of
  /// `--read`'s file, which names who read a commit joined by hand, or a
  /// unit read by mail ([LineReading.read]). With [dry] it says what the
  /// line lacks, and which units are ready, and does nothing. Returns the
  /// CLI's line, as `4 units · landing on main by pull request`, or, with
  /// [dry], what it read ([LandLine.words]).
  ///
  /// It's laid on its branch as the remote has it now, where GitHub merges
  /// it, [dry] or not. It goes before each land that waits on its branch, and
  /// none is made or merges there till it ended ([_waitsForLine]), as it
  /// merges only on the tip it was laid on. One laid again after it failed takes its pull
  /// request ([_lastLineOf]).
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `invalid` for a member as caller, no gh here, a repository whose
  /// setting `allow_rebase_merge` is off, a line that lacks anything, with
  /// each thing it lacks, one beside another line, or while a land merges
  /// on its branch.
  Future<String> landLine(
    String token, {
    required String folder,
    required String commit,
    required String message,
    String? reads,
    bool dry = false,
  }) async {
    if (!_cleaned.isCompleted) await _cleaned.future;
    final caller = await _coordinator(token);
    landing.askAgain();
    final teamId = caller.id!;
    final place = await _placeOf(caller);
    final land = _landOf(place);
    final cwd = place.folder;
    final setting = await _keepsCommits(cwd);
    if (setting != null && !dry) throw _invalid(setting);
    final (:messages, :twice) = lineMessagesIn(message);
    if (twice.isNotEmpty) {
      throw _invalid('give ${wordList(twice)} one message, not two');
    }
    if (messages.isEmpty && !dry) {
      throw _invalid(
        'give each unit its message, a line each, as S80 feat: Add it: unit '
        "land --line $commit <<'MD'",
      );
    }
    final here =
        await landing.tipOf(cwd, land.branch) ??
        (throw _invalid('$cwd has no branch ${land.branch} to land on'));
    var notes = const <int, List<UnitStep>>{};
    final LandLine line;
    final List<LandEntry> entries;
    try {
      final head =
          await landing.commitOf(folder, commit) ??
          (throw _invalid('$folder has no commit $commit'));
      await landing.bring(cwd, folder, head);
      // GitHub merges it onto the remote's, which comes here as its pull
      // request is made ([_tipOnBoth]).
      final tip =
          await landing.remoteTipOf(cwd, land.branch) ??
          (throw LandException('${land.branch} isn\'t on its remote'));
      if (await landing.commitOf(cwd, tip) == null) {
        await landing.fetch(cwd, land.branch);
      }
      final behind = here == tip || await landing.leadsTo(cwd, here, tip);
      line = await LineReading(landing, worktrees).read(
        cwd,
        branch: land.branch,
        tip: tip,
        head: head,
        messages: messages.isEmpty ? null : messages,
        reads: lineReadsIn(reads ?? ''),
        lacks: [
          ?setting,
          if (!behind)
            '${land.branch} here, at ${here.substring(0, 7)}, holds what its '
                'remote hasn\'t, at ${tip.substring(0, 7)}: push it first',
        ],
        unitsOf: (names) async {
          final units = {
            for (final name in names) name: ?_named(teamId, name),
          };
          notes = await _notesOf({for (final unit in units.values) unit.id!});
          return {
            for (final MapEntry(key: name, value: unit) in units.entries)
              name: await _lineUnitOf(unit, notes[unit.id] ?? const []),
          };
        },
        refused: (unit, from, to, noted) async {
          final id = _unitIn(teamId, unit.name).id!;
          final done = [
            for (final note in notes[id] ?? const <UnitStep>[])
              if (note.kind == UnitStepKind.done) note.text,
          ].lastOrNull;
          final unnamed = await _unnamedOn(
            cwd,
            from,
            to,
            '${done ?? ''}\n$noted',
          );
          return [
            if (unnamed.isNotEmpty)
              '$_changesUnnamed, nor does who read it, after their name in '
                  '--read\'s file:\n${_changesLines(unnamed)}',
          ];
        },
      );
      if (dry) return line.words;
      if (!line.stands) {
        throw _invalid(
          ['nothing lands, as the line isn\'t ready:', ...line.lacking].join(
            '\n',
          ),
        );
      }
      entries = await _lineEntries(teamId, cwd, line);
    } on LandException catch (error) {
      throw _invalid('the line can\'t be read: ${error.message}');
    } on ReviewWorktreeException catch (error) {
      throw _invalid('the line can\'t be read: ${error.message}');
    } on RemakeStopped {
      throw _restarting('the line wasn\'t read: land it');
    }
    final repository = await worktrees.repositoryOf(cwd);
    final last = await _lastLineOf(teamId, land.branch, repository);
    final asked = await _queued(
      teamId,
      place,
      entries,
      message.trim(),
      () {
        _stillAsCalled(entries);
        for (final other in _open.values) {
          if (other.movedAt != null ||
              other.place.branch != land.branch ||
              other.place.repository != repository) {
            continue;
          }
          if (_isLine(other)) {
            throw _invalid(
              '${_landNamed(other)} lands on ${land.branch} already: a line '
              'lands on the tip it was laid on, so lay this one on it once it '
              'landed',
            );
          }
          if (_commitsStarted(other) || other.key == _committingNow) {
            throw _invalid(
              '${_landNamed(other)} merges on ${land.branch} now: lay the '
              'line on it once it landed',
            );
          }
        }
      },
      parts: [for (final part in land.parts) part.name],
      next: true,
      first: true,
      tip: line.base,
      pullRequest: LandPullRequest(
        branch: last?.branch ?? 'line/${newKey()}',
        number: last?.number,
        line: line.head,
        head: entries.last.made,
        here: land.prsHere ? true : null,
      ),
    );
    return '${_unitsIn(asked)} · ${_placeLine(asked)}';
  }

  /// Why GitHub merges no line in [cwd]'s repository, its commits kept
  /// (S806); null when it does. Ruddr changes no setting there.
  Future<String?> _keepsCommits(String cwd) async {
    if (landing.gh == null) {
      return 'gh isn\'t on this machine, so no line lands by pull request';
    }
    try {
      if (await landing.keepsCommits(cwd)) return null;
    } on LandException catch (error) {
      return 'GitHub\'s settings can\'t be read: ${error.message}';
    }
    return 'GitHub merges no pull request there with its commits kept: its '
        'setting allow_rebase_merge is off';
  }

  /// [unit] as its commit of a line is read against it ([LineReading]),
  /// [notes] its last done and its last pass ([_notesOf]).
  Future<LineUnit> _lineUnitOf(TeamUnit unit, List<UnitStep> notes) async {
    // One that goes in with others was read by mail, and lands as it was
    // read there, whatever it was handed in with here (S1031).
    final passed = unit.status == UnitStatus.passed && !_goesIn(unit);
    final patch = passed ? await _patchToLand(unit) : null;
    final whole = patch == null || await files.shaOf(patch) == unit.patchSha;
    final left = _isOver(unit)
        ? const <String>[]
        : _leftToNone(unit, [for (final note in notes) note.text], kept: true);
    TeamUnit? open(String? name) =>
        switch (name == null ? null : _named(unit.coordinatorChatId, name)) {
          final base? when !_isOver(base) => base,
          _ => null,
        };
    return (
      name: unit.name,
      isOver: _isOver(unit),
      patch: whole ? patch : null,
      unpassed: switch (unit) {
        _ when passed || _isOver(unit) => null,
        _ when _goesIn(unit) => 'goes in with ${unit.goesInWith}',
        _ => 'is ${_statusOf(unit)}, not passed',
      },
      reviewers: _readersOf(unit),
      over: unit.overUnit,
      needs: {
        ?open(unit.overUnit)?.name,
        ?open(unit.afterLand)?.name,
      }.toList(),
      lacks: [
        if (_isOver(unit)) 'is ${unit.status.name} already',
        if (_landsNow(unit.id!)) 'lands now',
        if (!whole) 'has another patch than it passed with: $patch',
        if (left.isNotEmpty) _leavesToNone(left),
      ],
    );
  }

  /// What [line], each of its commits ready, lands (S806): each unit's
  /// entry, with its commit made again on the one before it, the first on
  /// the line's base, as your git commits, with its message, which GitHub's
  /// merge keeps. A unit read by mail lands the patch its commit holds.
  ///
  /// Throws [LandException] with git's words.
  Future<List<LandEntry>> _lineEntries(
    int teamId,
    String cwd,
    LandLine line,
  ) async {
    final entries = <LandEntry>[];
    var on = line.base;
    var from = line.base;
    for (final commit in line.commits) {
      final unit = _unitIn(teamId, commit.name);
      final kept = commit.byMail
          ? await files.keepCommit(
              teamId,
              newKey(),
              await landing.patchOf(cwd, from, commit.commit),
            )
          : (path: await _patchToLand(unit), sha: unit.patchSha ?? '');
      on = await landing.committedOn(cwd, commit.tree, on, commit.message!);
      from = commit.commit;
      entries.add(
        LandEntry(
          unit: unit.id,
          patch: kept.path,
          sha: kept.sha,
          message: commit.message!,
          flags: const [],
          readyAt: (unit.passedAt ?? _now()).toUtc(),
          made: on,
          readBy: commit.reader,
          byMail: commit.byMail ? true : null,
        ),
      );
    }
    return entries;
  }

  /// The pull request of coordinator [teamId]'s last line on [branch] of
  /// [repository] that didn't land (S806), which the next takes while it's
  /// open: its branch and its number; null for none, or once a line landed
  /// after it. Read from the lands' rows by those columns alone.
  Future<({String branch, int? number})?> _lastLineOf(
    int teamId,
    String branch,
    String? repository,
  ) async {
    final rows = await withSession(
      (session) => session.db.unsafeQuery(
        'SELECT "phase", json_extract("pullRequest", \'\$.branch\'), '
        'json_extract("pullRequest", \'\$.number\') '
        'FROM "unit_land" WHERE "coordinatorChatId" = @team '
        'AND "pullRequest" IS NOT NULL '
        'AND json_extract("pullRequest", \'\$.line\') IS NOT NULL '
        'AND json_extract("place", \'\$.branch\') = @branch '
        'AND json_extract("place", \'\$.repository\') IS @repository '
        'ORDER BY "id" DESC LIMIT 1',
        parameters: QueryParameters.named({
          'team': teamId,
          'branch': branch,
          'repository': repository,
        }),
      ),
    );
    return switch (rows.firstOrNull) {
      [final phase, final String of, final int? number]
          when phase == LandPhase.failed.name =>
        (branch: of, number: number),
      _ => null,
    };
  }

  /// Whether [land] is a line of units (S806; [landLine]).
  static bool _isLine(UnitLand land) => land.pullRequest?.line != null;

  /// Whether [land]'s pull request is checked on this PC, which tells GitHub
  /// what its checks came to (S885), as its project's settings said as it was
  /// called: a change of them takes from the next land on.
  static bool _isHere(UnitLand land) => land.pullRequest?.here ?? false;

  /// Whether [land] waits for a line of units on its branch to end (S806):
  /// the line merges only on the tip it was laid on, so none moves it
  /// meanwhile, and none is made that it would have made again.
  bool _waitsForLine(UnitLand land) =>
      !_isLine(land) &&
      _open.values.any(
        (other) =>
            _isLine(other) && other.movedAt == null && _sameBranch(other, land),
      );

  /// [land] as its wakes and its refusals name it: by its units, as `unit S80
  /// and S81`, `your commit`, or, for a line, by how many it holds (S806).
  String _landNamed(UnitLand land) => _isLine(land)
      ? 'the line of ${_unitsIn(land)}'
      : land.units.isEmpty
      ? 'your commit'
      : 'unit ${wordList(_landNames(land))}';

  /// How many units [land] holds: `1 unit`, `99 units`.
  static String _unitsIn(UnitLand land) =>
      '${land.units.length} ${land.units.length == 1 ? 'unit' : 'units'}';

  /// A line of units whose branch moved to [now] since it was laid (S806):
  /// it ends, nothing merged, as what would land there is no tree its team
  /// joined, nor one its checks ran on.
  static _LandEnds _lineMoved(UnitLand land, String now) => _LandEnds(
    'not landed: ${land.place.branch} moved from '
    '${land.tip!.substring(0, 7)}, which it was laid on, to '
    '${now.substring(0, 7)}, so nothing was merged: lay it again on '
    '${land.place.branch}',
  );

  /// Refuses to queue [entries], units' alone, once one of them lands in
  /// another land, or no longer as this one was called ([_landsAs]): git was
  /// read for it outside the units' lock, where any of that may come meanwhile,
  /// as a pass to go in with others does ([passIn], S1031).
  void _stillAsCalled(List<LandEntry> entries) {
    for (final entry in entries) {
      final unit = _units[entry.unit]!;
      if (_landsNow(unit.id!)) throw _invalid('${unit.name} lands now');
      if (_landsAs(entry)) continue;
      throw _goesIn(unit)
          ? _landsByLine(unit)
          : _invalid('${unit.name} is ${_statusOf(unit)} now');
    }
  }

  /// Whether [entry]'s unit lands still as its land was called with (S806):
  /// passed with that patch, and to go in with no others (S1031), or, read by
  /// mail in its line, whose reading is its pass, neither landed nor dropped.
  /// Your own commit always does.
  bool _landsAs(LandEntry entry, [TeamUnit? now]) {
    if (entry.unit == null) return true;
    final unit = now ?? _units[entry.unit];
    if (unit == null) return false;
    return entry.byMail ?? false
        ? !_isOver(unit)
        : unit.status == UnitStatus.passed &&
              !_goesIn(unit) &&
              unit.patchSha == entry.sha;
  }

  /// Refuses a land by pull request, asked with [asked], `--pr`, else by
  /// its place's `prs: true`, where no gh is (S425).
  ///
  /// Throws [AgentException] `invalid` with no gh.
  void _mayPull(bool asked) {
    if (landing.gh != null) return;
    throw _invalid(
      'gh isn\'t on this machine, so no land goes by pull request: '
      '${asked ? 'land without --pr' : 'take prs: true out of its project\'s settings'}',
    );
  }

  /// Why [units] don't land as asked where its place's `prs: true` lands
  /// each by pull request (S571; go-to-market/p2 A; lands.md, One unit a
  /// pull request), `--pr` too or not, in one sentence for each such
  /// refusal, so none advises a land that's refused in its turn: a unit
  /// at a time, [first] first, the one the queue would land first of
  /// several ([_readyOrder]), or the base one of them needs; and `--alone`
  /// for it while units of its team, neither landed nor dropped, are built
  /// over it, among [units] or not, as [_refuseUnder] refuses it without.
  String _oneAtATime(List<TeamUnit> units, {required TeamUnit first}) {
    final over = _builtOver(first);
    return '${_namesOf(units)} land${units.length == 1 ? 's' : ''} by pull '
        'request, as prs: true says, a unit at a time: land ${first.name} '
        'first${over.isEmpty ? '' : ', with --alone, as ${_namesOf(over)} '
                  '${over.length == 1 ? 'is' : 'are'} built over it'}';
  }

  /// Queues the caller's staged files to land as a commit of its own, with
  /// [message], as `ruddr unit commit` does (S227; patches/c5): what the
  /// index of the tree that has its project's branch stages now, against
  /// its HEAD, kept as a patch beside its units', lands in the queue as a
  /// unit does ([land]), checked by the parts it touches, going next when
  /// it touches none (S243), on the branch the lands before it moved, so
  /// no land meets a branch that moved. It takes what you staged and
  /// nothing else, however a land brings its own files there meanwhile
  /// (S689; [_stagedIn]). Once
  /// landed, those staged files are the commit's, and what you stage later
  /// stays staged. A check that fails wakes the caller, nothing committed,
  /// its files staged still. With [pr], `--pr`, or its place's
  /// `prs: true`, it lands by pull request, from `commit/<id>`, as a
  /// unit's does (S425), and one that fails has its pull request closed.
  /// Returns the
  /// CLI's line, as `your commit · queued to land on projects, behind
  /// S80`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, no message, a project the
  /// team's settings have no land for, a team they put where it can't be,
  /// a branch no worktree has checked out or one that isn't the caller's
  /// folder's, nothing staged, what's staged not applying on the branch, or
  /// lacking what a land that didn't end changed in it, or standing as
  /// before what landed ([_standsBefore]), or a land that
  /// still brings its files there past [bringsWait]; `unavailable` once
  /// the units close as it waits for one.
  Future<String> commit(
    String token, {
    required String message,
    bool pr = false,
  }) async {
    if (!_cleaned.isCompleted) await _cleaned.future;
    final caller = await _coordinator(token);
    final teamId = caller.id!;
    if (message.trim().isEmpty) {
      throw _invalid("give the commit's message: unit commit <<'MD'");
    }
    final place = await _placeOf(caller);
    final land = _landOf(place);
    final cwd = place.folder;
    final holder = await _checkedOutIn(cwd, land.branch);
    if (holder == null) {
      throw _invalid(
        'no worktree has ${land.branch} checked out, so your commit has no '
        'staged files to take',
      );
    }
    final tree = await Repositories.realPath(holder);
    final here = await Repositories.realPath(cwd);
    if (here != tree && !here.startsWith('$tree/')) {
      throw _invalid(
        '${land.branch} is checked out in $holder, not your folder $cwd: '
        'stage your commit there',
      );
    }
    final (patch: staged, :tip, :unbrought) = await _stagedIn(
      holder,
      land.branch,
    );
    if (staged.isEmpty) {
      if (unbrought == null) {
        throw _invalid(
          'nothing is staged in $holder: git add what your commit takes, '
          "then unit commit <<'MD'",
        );
      }
      final (land: failed, :files, left: _, back: _) = unbrought;
      final yours = await _changedBy(failed, holder);
      final (:how, :names) = _howToBring(
        tip,
        before: [
          for (final path in files)
            if (!yours.contains(path)) path,
        ],
        yours: [
          for (final path in files)
            if (yours.contains(path)) path,
        ],
        each: 'bring each',
      );
      throw _invalid(
        'nothing is staged in $holder but files as they were before '
        '${_landAndCommit(failed)}, which failed as it brought them there: '
        '${[...how, 'or take it back by a unit'].join(', ')}'
        '${names.isEmpty ? '' : ':\n${names.join('\n')}'}',
      );
    }
    await _standsBefore(holder, land.branch, tip, {
      ...?unbrought?.files,
      ...?unbrought?.left,
    });
    // By pull request with [pr], or its place's `prs: true` (S425).
    final byPull = pr || land.prs;
    if (byPull) _mayPull(pr);
    final id = newKey();
    final kept = await files.keepCommit(teamId, id, staged);
    final touched = <String>{};
    var lacking = const <String>[];
    final words = await _tried(
      cwd,
      [kept.path],
      tip,
      ReviewWorktrees.landOf(const []),
      touched,
      generators: _generatorsOf(place.project),
      onTrees: (trees) async {
        if (unbrought == null) return;
        lacking = [
          for (final path in await landing.stagedFrom(holder, trees.single))
            if (touched.contains(path)) path,
        ];
      },
    );
    if (words != null) {
      throw _invalid(
        'your staged files don\'t apply on ${land.branch}: $words',
      );
    }
    if (lacking.isNotEmpty) {
      throw _invalid(
        'your staged ${wordList(lacking)} '
        '${lacking.length == 1 ? 'lacks' : 'lack'} what '
        '${_landAndCommit(unbrought!.land)}, changed there: bring that in, '
        "stage it again, then unit commit <<'MD'",
      );
    }
    final parts = _partsTouched([
      for (final part in land.parts) (name: part.name, paths: part.paths),
    ], touched);
    final asked = await _queued(
      teamId,
      place,
      [
        LandEntry(
          patch: kept.path,
          sha: kept.sha,
          message: message.trim(),
          flags: const [],
          readyAt: _now().toUtc(),
        ),
      ],
      message.trim(),
      () {},
      parts: parts,
      next: parts.isEmpty,
      pullRequest: byPull
          ? LandPullRequest(
              branch: 'commit/$id',
              here: land.prsHere ? true : null,
            )
          : null,
    );
    return [
      'your commit',
      _placeLine(asked),
      if (unbrought case (
        :final land,
        :final left,
        files: _,
        back: _,
      ) when left.isNotEmpty)
        'without ${wordList(left)}, which ${_landAndCommit(land)}, never '
            'brought to your index',
      if (unbrought case (
        :final land,
        :final back,
        files: _,
        left: _,
      ) when back.isNotEmpty)
        'takes ${wordList(back)} back to before ${_landAndCommit(land)}',
    ].join(' · ');
  }

  /// Refuses your commit while [holder]'s index stages files that stand as
  /// before one of the last commits on [branch], at [tip], that the folder never
  /// got (S883): nobody changed them. One untouched since that commit is so
  /// ([Landing.leftBefore]); one that isn't there, in a folder touched since, is
  /// when that commit's files never came ([_cameTo]). Those [apart] are read
  /// against the land that left them ([_stagedIn]).
  ///
  /// Throws [AgentException]: `invalid`, naming each and its commit, with how
  /// to bring it, or take it back.
  Future<void> _standsBefore(
    String holder,
    String branch,
    String tip,
    Set<String> apart,
  ) async {
    final left = <({String path, String commit})>[];
    try {
      final (:before, :gone) = await landing.leftBefore(holder, tip);
      left.addAll(before.where((each) => !apart.contains(each.path)));
      final came = <String, bool>{};
      for (final each in gone) {
        if (apart.contains(each.path)) continue;
        final it = came[each.commit] ??= await _cameTo(
          holder,
          branch,
          tip,
          each.commit,
        );
        if (!it) left.add(each);
      }
    } on LandException catch (error) {
      throw _invalid('your staged files can\'t be read: ${error.message}');
    }
    if (left.isEmpty) return;
    left.sort((a, b) => a.path.compareTo(b.path));
    final one = left.length == 1;
    throw _invalid(
      'your commit would take back what landed: '
      '${one ? 'this file stands' : 'these files stand'} in $holder as before '
      'the commit beside ${one ? 'it' : 'each'}, which never came there. Bring '
      '${one ? 'it' : 'each'}, git restore -SW --source '
      '${tip.substring(0, 7)} -- <file>, then unit commit again, or take it '
      'back by a unit:\n'
      '${[for (final (:path, :commit) in left) '$path · ${commit.substring(0, 7)}'].join('\n')}',
    );
  }

  /// Whether [commit]'s files came to [holder], whose [branch] is at [tip]
  /// (S883), for a file of it that isn't there, which says nothing itself: by
  /// what moved the branch to it ([Landing.movedTo]). git there brought them
  /// with it, as did a land since S883 but one whose index didn't take them, as
  /// its row says; your own commit's were there before it. A land from before
  /// moved the branch without them, and what brought them after it, if anything
  /// did, wrote nothing down: they came if any of them shows there
  /// ([Landing.showsAny]).
  ///
  /// Throws [LandException] with git's words.
  Future<bool> _cameTo(
    String holder,
    String branch,
    String tip,
    String commit,
  ) async {
    final move = await landing.movedTo(holder, branch, commit);
    if (move == BranchMove.byGit) return true;
    final (entry, land) = await withSession((session) async {
      final entry = await LandEntryIndex.db.findFirstRow(
        session,
        where: (t) => t.commit.equals(commit),
      );
      return (
        entry,
        entry == null
            ? null
            : await UnitLand.db.findById(session, entry.landId),
      );
    });
    if (entry != null && entry.unit == null) return true;
    if (move == BranchMove.withFiles &&
        (land == null || land.syncedAt != null)) {
      return true;
    }
    return landing.showsAny(holder, commit, tip: tip);
  }

  /// The files of [land] you changed in [holder], where they never came
  /// (S883; [Landing.unbroughtOf]).
  ///
  /// Throws [AgentException], `invalid`, with git's words.
  Future<Set<String>> _changedBy(UnitLand land, String holder) async {
    try {
      final (before: _, :yours) = await landing.unbroughtOf(
        holder,
        await landing.indexOf(holder),
        from: land.tip!,
        to: land.commit!,
      );
      return yours.toSet();
    } on LandException catch (error) {
      throw _invalid('your staged files can\'t be read: ${error.message}');
    }
  }

  /// How to bring a commit's files that never came to a folder (S883), and the
  /// [names] its first way is for: those that stand there as [before] it,
  /// [each], by git, from [commit]; and [yours], changed there, by hand, as git
  /// would write over your changes.
  static ({List<String> how, List<String> names}) _howToBring(
    String commit, {
    required List<String> before,
    required List<String> yours,
    required String each,
  }) {
    final at = commit.substring(0, 7);
    return (
      how: [
        if (before.isNotEmpty) '$each, git restore -SW --source $at -- <file>',
        if (yours.isNotEmpty)
          'put what landed in ${wordList(yours)}, changed there, into yours '
              'by hand, git show $at -- <file>',
      ],
      names: before,
    );
  }

  /// How long your commit waits for a land that brings its files to the
  /// tree you staged in (S689; [_stagedIn]): less than its call waits for
  /// its line, so it's refused while its caller still reads it, never
  /// queued after.
  static const bringsWait = Duration(seconds: 90);

  /// What you staged in [holder], the tree that has [branch], as the patch
  /// your commit lands, and the branch's tip it's a change of (S689).
  ///
  /// A land moves the branch first, then gives the tree that has it its
  /// commit's files, and its index after them ([_landSynced]); its after-land
  /// script may bring more. Read in between, each file it changed
  /// reads as staged by you, back as it was, and so does one you stage by
  /// its folder before the script came to it. So a land of units that
  /// brings its files there is waited for till the index took them, and to
  /// its end while the index has any as it was before it: its script puts
  /// back one staged too early, and one still so is yours. Nothing moves
  /// the branch between the reads, or they're made again.
  ///
  /// [unbrought] is that land, or one that failed after it moved the branch
  /// there, at the index, its push or its script ([_unbroughtAt]), and its
  /// files that never came to the index: they're read against what they
  /// were before it, so one left as it was then is no change of yours, and
  /// one you changed is a change of that, which may lack the land's own.
  ///
  /// Your own commit's land is never waited for: its files were in the tree
  /// and its index before it, as you staged them.
  ///
  /// Throws [AgentException]: `invalid` for a branch gone, git that failed,
  /// or a land not done past [bringsWait]; `unavailable` once the units
  /// close.
  Future<({List<int> patch, String tip, _Unbrought? unbrought})> _stagedIn(
    String holder,
    String branch,
  ) async {
    final late = Completer<void>();
    Timer? limit;
    try {
      final repository = await worktrees.repositoryOf(holder);
      while (true) {
        // What someone else put there comes, its index with it ([_followed]).
        for (final (land: follows, :ended) in [..._branchMoves.values]) {
          if (!_commitsStarted(follows) &&
              follows.place.branch == branch &&
              follows.place.repository == repository) {
            await ended.future;
          }
        }
        final moves = _movesStarted;
        final land = _bringing(branch, repository);
        final lacking = land?.syncedAt == null
            ? null
            : await landing.lackingIn(
                holder,
                from: land!.tip!,
                to: land.commit!,
              );
        if (land != null && (lacking == null || lacking.before.isNotEmpty)) {
          if (late.isCompleted) {
            throw _invalid(
              '${_landAndCommit(land)}, still brings its files to $holder, so '
              'what you staged can\'t be told from them: unit commit again '
              'once it ended',
            );
          }
          // One stuck goes on, as a land called has it.
          if (_stuck) await _resumed();
          limit ??= _timer(bringsWait, late.complete);
          await Future.any([_changeOf(land), late.future, _closing.future]);
          if (_closed) {
            throw _restarting('your commit wasn\'t queued: commit it');
          }
          continue;
        }
        final tip =
            await landing.tipOf(holder, branch) ??
            (throw _invalid('$holder has no branch $branch to land on'));
        final _Unbrought? unbrought;
        if (land == null || lacking == null) {
          unbrought = await _unbroughtAt(tip, holder);
        } else {
          final files = [
            ...await _lackingOf(land, lacking.yours, holder),
            ...lacking.gone,
          ];
          unbrought = files.isEmpty
              ? null
              : (land: land, files: files, left: const [], back: const []);
        }
        final patch = await landing.patchOf(
          holder,
          unbrought == null
              ? tip
              : await landing.treeWith(
                  holder,
                  tip,
                  unbrought.land.tip!,
                  unbrought.files,
                ),
        );
        if (_movesStarted == moves &&
            _bringing(branch, repository)?.key == land?.key) {
          return (patch: patch, tip: tip, unbrought: unbrought);
        }
      }
    } on LandException catch (error) {
      throw _invalid('your staged files can\'t be read: ${error.message}');
    } finally {
      limit?.cancel();
    }
  }

  /// The land of units that moves [branch] of [repository], from the write
  /// before it does to its end (S689), as its row says it, so through a
  /// restart; null for none.
  UnitLand? _bringing(String branch, String? repository) => [
    for (final land in _open.values)
      if (land.moveStartedAt != null &&
          land.units.isNotEmpty &&
          land.place.branch == branch &&
          land.place.repository == repository)
        land,
  ].firstOrNull;

  /// Done once open [land]'s row was written since it was read, or it ended
  /// (S689).
  Future<void> _changeOf(UnitLand land) => identical(_open[land.key], land)
      ? (_landChanges[land.key] ??= Completer<void>()).future
      : Future<void>.value();

  /// The land of units that moved its branch to [tip] and failed after it,
  /// with those of its files your commit reads apart (S689; [_stagedIn]);
  /// null for none.
  ///
  /// Its row says which: the files its sync gave [holder]'s index are read
  /// as any other from then on, so one staged as it was before the land is
  /// yours to take back; an index its sync never came to has each of its
  /// files as before it. One you changed is read apart while it lacks the
  /// land's change ([Landing.lacksIn]), as one staged before the land, or
  /// from a tree its script never came to; once you settled the two, it's
  /// read as any other.
  ///
  /// Throws [LandException] with git's words.
  Future<_Unbrought?> _unbroughtAt(String tip, String holder) async {
    // By the index of the lands' entries (S597), then its one row.
    final land = await withSession((session) async {
      final entry = await LandEntryIndex.db.findFirstRow(
        session,
        where: (t) => t.commit.equals(tip),
      );
      return entry == null ? null : UnitLand.db.findById(session, entry.landId);
    });
    if (land == null ||
        land.phase != LandPhase.failed ||
        land.commit != tip ||
        land.units.isEmpty) {
      return null;
    }
    final from = land.tip!;
    final (:before, :yours, :gone) = await landing.lackingIn(
      holder,
      from: from,
      to: tip,
    );
    final synced = land.syncedAt != null;
    final unbrought = (
      land: land,
      files: [
        if (!synced) ...before,
        ...await _lackingOf(land, yours, holder),
        for (final path in gone)
          if (_neverHad(land, path)) path,
      ],
      left: synced ? const <String>[] : before,
      back: [
        if (synced) ...before,
        for (final path in gone)
          if (!_neverHad(land, path)) path,
      ],
    );
    return unbrought.files.isEmpty && unbrought.back.isEmpty ? null : unbrought;
  }

  /// Whether the index [land]'s sync gave its files never had [path] as it
  /// landed it (S689): the sync never came to it, or kept your change.
  bool _neverHad(UnitLand land, String path) =>
      land.syncedAt == null || (land.syncKept?.contains(path) ?? false);

  /// Those of [paths], changed in [holder]'s index, that lack what [land]'s
  /// commit changed in them ([Landing.lacksIn]; S689): one that isn't text
  /// does if the index never had it as it landed it.
  ///
  /// Throws [LandException] with git's words.
  Future<List<String>> _lackingOf(
    UnitLand land,
    List<String> paths,
    String holder,
  ) async => [
    for (final path in paths)
      if (await landing.lacksIn(
            holder,
            path,
            from: land.tip!,
            to: land.commit!,
          ) ??
          _neverHad(land, path))
        path,
  ];

  /// [land] by its units and its commit, as a refusal of your commit names
  /// it: `S80's land, 1a2b3c4`.
  String _landAndCommit(UnitLand land) =>
      '${wordList(_landNames(land))}\'s land, ${land.commit!.substring(0, 7)}';

  /// How [place]'s project lands, as the team's settings say.
  ///
  /// Throws [AgentException] `invalid` when they say nothing of it.
  ProjectLand _landOf(_Place place) =>
      place.land ??
      (throw _invalid(
        'the team\'s settings say nothing of how ${place.project ?? 'your '
                'chat\'s project'} lands: give it projects: '
        '${place.project ?? '<project>'}: branch: <branch>',
      ));

  /// Null when [patches] apply in order at [tip] in [cwd]'s repository,
  /// tried as [what] on a scratch index ([ReviewWorktrees.check]), else
  /// git's words; once they apply, the files they change there are added
  /// to [touched], as a land's check reads them ([Landing.stagedFrom],
  /// S243), those that [generators], its project's, write anew among them
  /// (S759), and [onTrees] is handed the tree each patch left, in their
  /// order (S373).
  ///
  /// Throws [AgentException] `invalid` when what they change can't be
  /// read, git's own failure among it (S703).
  Future<String?> _tried(
    String cwd,
    List<String> patches,
    String tip,
    FolderWorkView what,
    Set<String> touched, {
    required List<LandGenerator> generators,
    Future<void> Function(List<String> trees)? onTrees,
  }) async {
    try {
      // Its migration and its generated code sorted, never made again (S496;
      // S759): its land makes them. The generated files it conflicts in are
      // its change too.
      return await worktrees.check(
        cwd,
        patches,
        at: tip,
        what: what,
        migrations: MigrationRemake.sort,
        generators: generators,
        onApplied: (index, trees, generated) async {
          touched
            ..addAll(await landing.stagedFrom(cwd, tip, index: index))
            ..addAll(generated);
          await onTrees?.call(trees);
        },
      );
    } on LandException catch (error) {
      throw _invalid('what the patches change can\'t be read: $error');
    } on ReviewWorktreeException catch (error) {
      throw _invalid('what the patches change can\'t be read: $error');
    }
  }

  /// The names of [parts] that [paths] touch, in their order (S243;
  /// S280): a land that touches none runs the project's check alone, goes
  /// next, and goes to any checker.
  static List<String> _partsTouched(
    Iterable<({String name, List<String> paths})> parts,
    Iterable<String> paths,
  ) => [
    for (final part in parts)
      if (paths.any((path) => partHas(part.paths, path))) part.name,
  ];

  /// Queues team [teamId]'s [entries] to land at [place], [message] what
  /// they were called with, [parts] the parts they touch: its record,
  /// written before it returns, which the queue runs (S164), once [ready]
  /// holds within the units' lock, where a free checker takes it at once
  /// when it can (S280). It takes the last turn, and goes before the lands
  /// that don't go next with [next] ([_byTurn], S243), and before those
  /// that do too with no [parts] (S311). Unless called [first], a unit's
  /// whose last land went back from the queue keeps that land's place
  /// (S443; [TeamUnit.landsBefore]): after the nearest land before it that
  /// still waits, else first among those that wait, going next, the first
  /// such unit's of [entries]; each of its units' places is used up,
  /// written with it.
  /// With [pullRequest], it lands by pull request (S425): it's opened at
  /// once, and waits for its CI and its turn ([_readPulls]). [tip] is its
  /// branch's when what it lands is made on it already, a line's (S806).
  Future<UnitLand> _queued(
    int teamId,
    _Place place,
    List<LandEntry> entries,
    String message,
    void Function() ready, {
    required List<String> parts,
    required bool next,
    bool first = false,
    LandPullRequest? pullRequest,
    String? tip,
  }) async {
    final land = place.land!;
    // The repository its branch is of (S571), read before the queue's
    // lock, as nothing in it waits on git.
    final repository = await worktrees.repositoryOf(place.folder);
    final asked = await _locked(() async {
      ready();
      final last =
          _open.values.fold<int>(0, (last, each) => max(last, _turnOf(each))) +
          1;
      final key = newKey();
      // Its units' places in the queue, as their last land left it.
      final placed = [
        for (final entry in entries)
          if (_units[entry.unit] case final unit? when unit.landsBefore != null)
            unit,
      ];
      final kept = first ? null : placed.firstOrNull?.landsBefore;
      final (place: at, :shifted) = kept == null
          ? (place: (turn: last, next: next), shifted: const <UnitLand>[])
          : _landPlaceAfter(
              [
                for (final before in kept.reversed)
                  if (_open[before] case final each? when _waits(each) == 1)
                    each,
              ].firstOrNull,
              key,
              last,
            );
      final row = await withSession(
        (session) => session.db.transaction((transaction) async {
          final row = await UnitLand.db.insertRow(
            session,
            _withEntries(
              UnitLand(
                key: key,
                coordinatorChatId: teamId,
                units: const [],
                patches: const [],
                shas: const [],
                message: message,
                checks: const [],
                place: LandPlace(
                  project: place.project,
                  folder: place.folder,
                  branch: land.branch,
                  repository: repository,
                  push: land.push,
                  guard: land.guard,
                  after: land.after,
                  team: place.team?.name,
                  named: place.team?.named,
                  check: land.check,
                  teamCheck: place.team?.check,
                  parts: [
                    for (final part in land.parts)
                      LandPart(
                        name: part.name,
                        paths: part.paths,
                        check: part.check,
                        tests: part.tests,
                        rerun: part.rerun,
                        files: part.files,
                        after: part.after,
                        reads: part.reads.isEmpty ? null : part.reads,
                        guard: part.guard,
                      ),
                  ],
                ),
                phase: LandPhase.queued,
                queuedAt: _now().toUtc(),
                turn: at.turn,
                goesNext: at.next || next,
                parts: parts,
                tip: tip,
                pullRequest: pullRequest,
              ),
              entries,
            ),
            transaction: transaction,
          );
          await _indexed(session, row, transaction: transaction);
          // The turns behind it in one statement, and its units' places
          // in one batch, neither read back (S599).
          await _shiftTurns(session, shifted, transaction: transaction);
          await TeamUnit.db.update(
            session,
            [for (final unit in placed) unit.copyWith(landsBefore: null)],
            columns: (t) => [t.landsBefore],
            transaction: transaction,
            noReturn: true,
          );
          return row;
        }),
      );
      _shifted(shifted);
      for (final unit in placed) {
        _units[unit.id!] = _units[unit.id]!.copyWith(landsBefore: null);
      }
      _open[row.key] = row;
      _count(row);
      // A land called takes up lands stuck at one that couldn't be written.
      _stuck = false;
      _dispatched();
      return row;
    });
    _runCommits();
    return asked;
  }

  /// Where [land], just queued, stands, as its call prints it: landing
  /// now, once a checker took it, or behind what lands before it on its
  /// branch, or the lands before it, for a checker it shares (S280).
  String _placeLine(UnitLand land) {
    final before = [
      for (final each in _open.values.toList()..sort(_byTurn))
        if (each.key != land.key &&
            _sameBranch(each, land) &&
            _byTurn(each, land) < 0)
          each,
    ];
    final branch = land.place.branch;
    // By pull request, it waits for its CI and its turn (S425).
    final how = land.pullRequest == null ? '' : ' by pull request';
    // A checker took it at once (S280); one that none took waits, if only
    // for the checker another project's land holds.
    if (_taken.containsKey(land.key)) return 'landing on $branch$how now';
    if (land.pullRequest != null && before.isEmpty) {
      return 'landing on $branch$how';
    }
    final names = [
      for (final each in before) ...[
        for (final entry in _entriesOf(each))
          entry.unit == null
              ? 'your commit'
              : _units[entry.unit]?.name ?? '#${entry.unit}',
      ],
    ];
    return 'queued to land on $branch$how, behind '
        '${names.isEmpty ? 'the lands before it' : wordList(names)}';
  }

  /// [land]'s entries (S227): as its row keeps them, or, for a land from
  /// before S227, one for each of its units, with its message.
  static List<LandEntry> _entriesOf(UnitLand land) =>
      land.entries ??
      [
        for (final (at, id) in land.units.indexed)
          LandEntry(
            unit: id,
            patch: at < land.patches.length ? land.patches[at] : '',
            sha: at < land.shas.length ? land.shas[at] : '',
            message: land.message,
            flags: const [],
            readyAt: land.queuedAt,
            commit: land.commit,
          ),
      ];

  /// [land] with [entries], its units', patches' and shas' lists from
  /// them: each one's patch as it applies ([_appliedOf]), and the sha256
  /// of the one its pass named.
  static UnitLand _withEntries(UnitLand land, List<LandEntry> entries) =>
      land.copyWith(
        entries: entries,
        units: [for (final entry in entries) ?entry.unit],
        patches: [for (final entry in entries) _appliedOf(entry)],
        shas: [for (final entry in entries) entry.sha],
      );

  /// The patch [entry]'s land applies: the one its land kept with its
  /// migration (S496) or its generated code (S759) made again over its tip,
  /// else the one its pass named.
  static String _appliedOf(LandEntry entry) =>
      entry.remade?.patch ?? entry.patch;

  /// [land] with each entry's patch the one its pass named, none made again
  /// (S670; S496): one made again over a land that left follows a migration
  /// no tree holds from then on, so its migration is made anew where it's
  /// applied next. A land from before S227 keeps none made again.
  static UnitLand _asPassed(UnitLand land) => switch (land.entries) {
    final entries? => _withEntries(land, [
      for (final entry in entries) entry.copyWith(remade: null),
    ]),
    null => land,
  };

  /// The `definition.json` of migration [version] under [registry], from
  /// the repository's top, as the patch whose land made it again over
  /// holds it (S496): the land whose entry's `remade.replaced` names it,
  /// that entry's reviewed patch read for the file it adds; else as a round
  /// of a unit that an open one is built over does (S719), as when that one
  /// was handed in again with another migration; null for none.
  Future<String?> _replacedDefinition(String registry, String version) async {
    final path =
        '${registry.substring(0, registry.lastIndexOf('/') + 1)}'
        '$version/definition.json';
    // By the index of the lands' entries (S605), those made again alone,
    // never the lands' rows: the last land's first.
    final entries = await withSession((session) async {
      final remade = {
        for (final row in await session.db.unsafeQuery(
          'SELECT "id" FROM "land_entry_index" WHERE "remade" IS NOT NULL',
        ))
          row.first as int,
      };
      if (remade.isEmpty) return const <LandEntryIndex>[];
      return LandEntryIndex.db.find(
        session,
        where: (t) => t.id.inSet(remade),
        orderByList: (t) => [t.landId.desc(), t.entry],
      );
    });
    for (final entry in entries) {
      if (!(entry.remade?.replaced.contains(version) ?? false)) continue;
      if (await addedBy(entry.patch, path) case final text?) return text;
    }
    await whole;
    for (final base in _basesOfOpen()) {
      for (var round = base.round; round > 0; round--) {
        final patch = files.patchOf(base.coordinatorChatId, base.name, round);
        if (await addedBy(patch, path) case final text?) return text;
      }
    }
    return null;
  }

  /// The units that one neither landed nor dropped is built over, landed or
  /// not, those they're built over among them.
  List<TeamUnit> _basesOfOpen() {
    final found = <int, TeamUnit>{};
    for (final unit in _units.values) {
      if (_isOver(unit)) continue;
      var at = unit;
      while (at.overUnit != null) {
        final over = _named(at.coordinatorChatId, at.overUnit!);
        if (over == null || found.containsKey(over.id)) break;
        found[over.id!] = over;
        at = over;
      }
    }
    return [...found.values];
  }

  /// Whether [entries]' patches, each made again over its land's tip, hold
  /// nothing, as when a sibling's land made each one's whole change
  /// (S496): their commit, its message on the one before it, is empty.
  static bool _holdsNothing(List<LandEntry> entries) =>
      entries.isNotEmpty &&
      entries.every((entry) => entry.remade?.sha == _emptySha);

  /// The sha256 of an empty patch's (S496).
  static final _emptySha = sha256.convert(const <int>[]).toString();

  /// [land], whose own patches applied in [worktree] on [base] left
  /// [trees], in their order, and had [remade] made of them, with each one
  /// made again kept (S496; S759): what that patch changes there written
  /// beside the patch its pass named, as
  /// `<unit>.r<round>.migration-<version>.patch`, or as
  /// `<unit>.r<round>.generated-<tree>.patch`, by the tree it applied to, for
  /// one of its generated code alone, which its land applies from then on, so
  /// the tree checked is the tree committed, and the one a checker on another
  /// machine is shipped; its sha256, and what was made again, on its entry,
  /// the sha256 its pass named kept. One made again before, over an earlier
  /// tip, keeps what was made then and applied now: the migration that
  /// replaced its own, and its generated files. Saved once one was; else
  /// [land] as it is. A land from before S227, of no entries, keeps nothing.
  ///
  /// Throws [LandException] for one that can't be written.
  Future<UnitLand> _keptRemade(
    UnitLand land,
    List<String> names,
    String worktree,
    String base,
    List<String> trees,
    List<RemadePatch?> remade,
  ) async {
    final entries = land.entries;
    if (entries == null || !remade.any((each) => each?.made ?? false)) {
      return land;
    }
    final kept = [...entries];
    for (final (at, each) in remade.indexed) {
      if (each == null || !each.made) continue;
      if (at >= kept.length || at >= trees.length) break;
      final entry = kept[at];
      final from = at == 0 ? base : trees[at - 1];
      final bytes = await landing.patchOf(worktree, from, trees[at]);
      final named = entry.patch.endsWith('.patch')
          ? entry.patch.substring(0, entry.patch.length - '.patch'.length)
          : entry.patch;
      final migration = each.migration;
      final earlier = entry.remade;
      final generated = {...?earlier?.generated, ...each.generated};
      final path = migration == null
          ? '$named.generated-${from.substring(0, 12)}.patch'
          : '$named.migration-${migration.version ?? 'none'}.patch';
      await writeBytesWhole(path, bytes, makesFolder: false);
      kept[at] = entry.copyWith(
        remade: LandRemade(
          patch: path,
          sha: sha256.convert(bytes).toString(),
          generated: generated.isEmpty ? null : generated.toList(),
          migration: migration == null ? earlier?.migration : migration.version,
          follows: migration == null ? earlier?.follows : migration.follows,
          // Its own, as its pass had them, however often they're made again.
          replaced: switch (earlier?.replaced) {
            final own? when own.isNotEmpty => own,
            _ => migration?.replaced ?? const [],
          },
        ),
      );
      _log(
        'the land of ${names.join(' ')}: ${_entriesNamed([entry])}\'s '
        '${each.words}',
      );
    }
    return _saveLand(_withEntries(land, kept));
  }

  /// Completes once the lands called so far have ended, or the queue
  /// stopped at one it couldn't write (S80; S164): once no check and no
  /// commit runs (S280).
  Future<void> get lands => _idle?.future ?? Future<void>.value();

  /// Completes once the after-steps of the lands landed so far have ended,
  /// or their run stopped at one it couldn't write (S227).
  Future<void> get steps => _steps;

  /// Whether unit [id] lands now: an open land takes it (S164).
  bool _landsNow(int id) => _landOfUnit(id) != null;

  /// Whether unit [id]'s land committed and the rest of it, its index, its
  /// push and its after-land script, is still to end: a unit started after
  /// its land waits for them too (design page 10, The land).
  bool _landEnding(int id) => _open.values.any(
    (land) => land.commit != null && land.units.contains(id),
  );

  /// Counts [land] in its folder from now to its end (S129), which a
  /// rename of its project waits for.
  void _count(UnitLand land) {
    final ended = Completer<void>();
    _counted[land.key]?.complete();
    _counted[land.key] = ended;
    unawaited(
      worktrees.work.run(
        land.place.folder,
        ReviewWorktrees.landOf(_landNames(land)),
        () => ended.future,
      ),
    );
  }

  /// Ends land [id]'s count in its folder.
  void _uncount(String key) {
    _counted.remove(key)?.complete();
    _landChanges.remove(key)?.complete();
  }

  /// The names of [land]'s units, in the order they land.
  List<String> _landNames(UnitLand land) => _unitNames(land.units);

  /// The names of units [ids], `#<id>` for one not kept.
  List<String> _unitNames(List<int> ids) => [
    for (final id in ids) _units[id]?.name ?? '#$id',
  ];

  /// Runs [task] for the lands (S280), counted till it ends, so [lands]
  /// completes once none runs: a check, or the commits' run. Nothing is tidied
  /// beside it ([disk]).
  void _run(Future<void> Function() task) {
    _running++;
    _idle ??= Completer<void>();
    unawaited(() async {
      try {
        await disk.undisturbed(task);
      } on Object catch (error) {
        _log('a land\'s run stopped: $error');
      } finally {
        if (--_running == 0) {
          final idle = _idle;
          _idle = null;
          idle?.complete();
        }
      }
    }());
  }

  /// Takes up the open lands (S164; S280), as the server starts, the lands
  /// stuck no more: each check a stop left under way waits for its runner
  /// again, on the checker that took it, and each land checked goes on to
  /// commit, off the checkers (S456; [_dispatched]).
  Future<void> _resumed() => _locked(() async {
    _stuck = false;
    _dispatched();
  });

  /// Hands the open lands on, within the units' lock (S280; SPEC §19,
  /// Checkers, a pool): first the lands checked over one that left go
  /// back without it ([_overLeft]), and each failure that waited for the
  /// lands its check was over is told once they passed, or one left
  /// ([_failureWaits]); then each land that no checker holds though it's
  /// under way, as a start or a land stuck leaves it, goes on: its check to
  /// the checker that took it, its runner waited for again, or its commit
  /// to the commits' run, off the checkers (S456); then each land whose
  /// check holds no part's, in a pool whose parts check, goes to the commits'
  /// run, whose commit runs its project's check, taking no checker (S489;
  /// [_checksInCommit]); then, in each pool ([_poolOf]), each free checker
  /// its settings list ([_checkersOf]), in their order, takes the land it
  /// picks ([_pick]), with the lands it's checked over ([_overFor]), and
  /// its check starts. A checker is free
  /// while no land it took checks: it takes none from its land's check to
  /// its pass, or its way back to the queue. A land whose coordinator's
  /// chat was deleted is let go, whatever would take it. Nothing is handed
  /// on once the units close, or while the lands are stuck.
  ///
  /// The head of one by pull request checked here (S885; [_isToCheckHere])
  /// goes to a free checker as any land does, in the same order, while the
  /// land itself stays where it is; one a stop left under way is waited for
  /// again on the checker that took it.
  void _dispatched() {
    if (_closed || _stuck) return;
    _overLeft();
    _failureWaits();
    final open = _open.values.toList()..sort(_byTurn);
    for (final land in open) {
      if (land.phase == LandPhase.queued || _taken.containsKey(land.key)) {
        continue;
      }
      // One by pull request under way is GitHub's (S425): its CI's run
      // again, read on, or its commit, in the commits' run.
      if (land.pullRequest != null) {
        _taken[land.key] = _onGitHub;
        continue;
      }
      if (land.phase == LandPhase.committing) {
        _taken[land.key] = _toCommitNow;
        continue;
      }
      _taken[land.key] = land.checker ?? _checkersOf(land).first.name;
      if (land.phase == LandPhase.checking) _run(() => _checkRun(land));
    }
    final waiting = <String, List<UnitLand>>{};
    for (final land in open) {
      if (_isToCheckHere(land)) {
        if (land.pullRequest!.startedAt != null) {
          _checksHead(land, land.checker ?? checkerHere.name);
        } else if (!_waitsForLine(land)) {
          (waiting[_poolOf(land)] ??= []).add(land);
        }
        continue;
      }
      if (land.phase != LandPhase.queued ||
          _taken.containsKey(land.key) ||
          _pullChecks.containsKey(land.key)) {
        continue;
      }
      if (_isForgotten(land)) {
        _taken[land.key] = '';
        _run(() => _checkRun(land));
        continue;
      }
      // No checker takes one by pull request: its turn comes below.
      if (land.pullRequest != null) continue;
      // Nor one whose check holds no part's, in a pool whose parts check: its
      // commit runs its project's check (S489).
      if (_checksInCommit(land)) {
        if (_mayTake(land)) {
          _taken[land.key] = _toCommitNow;
          _run(() => _handedToCommit(land.key));
        }
        continue;
      }
      (waiting[_poolOf(land)] ??= []).add(land);
    }
    for (final MapEntry(key: pool, value: lands) in waiting.entries) {
      for (final checker in _checkersOf(lands.first)) {
        final busy =
            _taken.entries.any(
              (taken) =>
                  taken.value == checker.name &&
                  _open[taken.key] != null &&
                  _poolOf(_open[taken.key]!) == pool,
            ) ||
            _pullChecks.values.any(
              (check) => check.checker == checker.name && check.pool == pool,
            );
        if (busy || _folderBusy(checker)) continue;
        final picked = _pick(checker, lands);
        if (picked == null ||
            !_hostTakes(
              checker,
              picked.place.guard,
              pool,
              picked.coordinatorChatId,
            )) {
          continue;
        }
        lands.remove(picked);
        if (picked.pullRequest != null) {
          _checksHead(picked, checker.name);
          continue;
        }
        // The lands it's checked over, as it's taken (S456): those under
        // way now, which were taken before it.
        final taken = _open[picked.key] = picked.copyWith(
          checksOver: [for (final each in _overFor(picked)) each.key],
        );
        _taken[picked.key] = checker.name;
        _unread.add(picked.key);
        _run(() => _checkRun(taken));
      }
    }
    _pullTurns(open);
    _readPulls();
    _runCommits();
  }

  /// [_dispatched], under the units' lock.
  Future<void> _dispatch() => _locked(() async => _dispatched());

  /// Whether [checker] checks on another machine, in a folder there that a
  /// land under way checks in now (S281), its checker another of this
  /// pool's, or of another's: one folder takes one check at a time, as
  /// each check there resets it and stops the one before it.
  bool _folderBusy(LandChecker checker) {
    final host = checker.host;
    if (host == null) return false;
    final key = _hostKey(host);
    return _taken.entries.any(
      (taken) => switch (_open[taken.key]) {
        // One checked, waiting to commit, or whose failure waits, holds
        // no folder there (S456).
        final land? when _isChecker(taken.value) => switch (_checkerOf(
          land,
        ).host) {
          final other? => _hostKey(other) == key,
          null => false,
        },
        _ => false,
      },
    );
  }

  /// Whether [checker], free, with a land to take, takes it now (S281;
  /// SPEC §19, Checkers, a pool): one here always; one on another machine
  /// when its host, asked within [hostAskEvery], said it takes one, an
  /// answer that goes with that land. Else it's skipped, and its host is
  /// asked, by its rule, its checks under [guard], its project's guard
  /// words, unless they're its own ([LandChecker.guard]), unless it's
  /// asked now, or its answer that it takes none still holds; [pool] is
  /// the pool it checks in ([_poolOf]), and coordinator chat [chatId] the
  /// one whose land it would take, told should it never fit its host
  /// (S438). Within the units' lock.
  bool _hostTakes(LandChecker checker, String? guard, String pool, int chatId) {
    if (checker.host == null) return true;
    final key = _askKey(pool, checker);
    final last = _hostSaid[key];
    final holds = last != null && _now().difference(last.at) < hostAskEvery;
    if (holds && last.said.takes) {
      _hostSaid.remove(key);
      return true;
    }
    if (!holds && _hostsAsked.add(key)) {
      _run(() => _askHost(checker, checker.guard ?? guard, key, chatId));
    }
    return false;
  }

  /// Asks [checker]'s host, [key] naming the checker ([_askKey]), whether
  /// it takes a land, by the checker's rule, its
  /// checks under [guard] (S281; [Landing.askHost]); then keeps its answer,
  /// logs it when its answer changed ([_heardFrom]), has it asked again once
  /// [hostAskEvery] passed when it takes none, and hands the lands on. One
  /// whose checks never fit its host by its settings wakes coordinator chat
  /// [chatId] too, once for those figures (S438; [_misfitLine]): a log
  /// alone told nobody for 12 days.
  Future<void> _askHost(
    LandChecker checker,
    String? guard,
    String key,
    int chatId,
  ) async {
    HostSaid said;
    try {
      said = guard == null
          // Its idle rule reads its guard's history and settings, as the
          // team's settings ask of a checker on another machine.
          ? (
              answer: HostAnswer.unguarded,
              words: 'its checks have no guard words to tell what they expect',
              misfit: null,
            )
          : await landing.askHost(checker.host!, guard, stop: _closing.future);
    } on Object catch (error) {
      said = (
        answer: HostAnswer.away,
        words: 'it couldn\'t be asked: $error',
        misfit: null,
      );
    }
    await _locked(() async {
      _hostsAsked.remove(key);
      if (_closed) return;
      _heardFrom(checker, key, said);
      if (said.misfit case final misfit?) {
        await _owedWake(chatId, _misfitLine(checker, misfit), once: true);
      }
      _dispatched();
    });
  }

  /// The line that wakes the coordinator of a land [checker] would take,
  /// its host's checks never fitting it by their figures [misfit] (S438):
  /// what never fits, and what in the team's settings sizes it.
  static String _misfitLine(LandChecker checker, HostMisfit misfit) =>
      'checker ${checker.name}, on ${checker.host!.address}, never takes a '
      'land: the ${misfit.expects} MB its checks expect and the '
      '${misfit.keeps} MB its guard keeps free come to '
      '${misfit.expects + misfit.keeps} MB, not under its ${misfit.total} MB '
      '· size its guard words in team.yaml to fit it: MAX_MEMORY, what its '
      'checks expect with no runs there yet, and MIN_AVAILABLE_MB, what its '
      'guard keeps free';

  /// Keeps what [checker]'s host [said] (S281), [key] naming the checker
  /// ([_askKey]), logged once its answer changed: whether it takes a land,
  /// or why it takes none (S438; [HostAnswer]), as a host busy, then away,
  /// says each; one that takes none is asked
  /// again once [hostAskEvery] passed, its answer dropped as the lands are
  /// handed on again.
  void _heardFrom(LandChecker checker, String key, HostSaid said) {
    _hostSaid[key] = (said: said, at: _now());
    if (_hostAnswered[key] != said.answer) {
      _hostAnswered[key] = said.answer;
      _log(
        'checker ${checker.name}, on ${checker.host!.address}, '
        '${said.takes ? 'takes lands' : 'takes no land'}: ${said.words}',
      );
    }
    _hostAgain.remove(key)?.cancel();
    if (!said.takes && !_closed) {
      _hostAgain[key] = _timer(hostAskEvery, () {
        _hostAgain.remove(key);
        // Its answer holds no more: the lands handed on ask it again.
        _hostSaid.remove(key);
        unawaited(_dispatch());
      });
    }
  }

  /// What names [host]'s folder among the folders checks run in (S281):
  /// its address and its folder there, as two checkers may share one
  /// machine, or one folder.
  static String _hostKey(LandHost host) => '${host.address}\n${host.folder}';

  /// What names [checker], on another machine, of [pool], among those
  /// whose hosts are asked (S281): its pool, its name and its host's
  /// folder ([_hostKey]), as each has its rule.
  static String _askKey(String pool, LandChecker checker) =>
      '$pool\n${checker.name}\n${_hostKey(checker.host!)}';

  /// The land [checker], free, takes of [waiting], its project [pool]'s
  /// lands that wait, in their turn (S280; S456; SPEC §19, Checkers, a
  /// pool): of those it takes ([_takes]) that may be taken now
  /// ([_mayTake]), a land that checks again first, as it keeps its place;
  /// else the first. None gives way to a land under way: it's checked
  /// over those that share its parts ([_overFor]), so none checks twice.
  /// Null for none.
  UnitLand? _pick(LandChecker checker, List<UnitLand> waiting) {
    final takes = [
      for (final land in waiting)
        if (_takes(checker, land) && _mayTake(land)) land,
    ];
    for (final land in takes) {
      if ((land.rechecks ?? 0) > 0) return land;
    }
    return takes.firstOrNull;
  }

  /// Whether [land], waiting in the queue, may be taken now, by a checker
  /// or by the commits' run (S280; S456; S489): a split's half once the
  /// halves before it ended ([_halfWaits]), none whose patches wait for
  /// the lands ahead they don't apply over ([_waitsOver]), and none on a
  /// branch a land's commit moved till the lands that wait there were
  /// tried on its new tip ([_moving]).
  bool _mayTake(UnitLand land) =>
      !_halfWaits(land) &&
      !_waitsOver(land) &&
      !_moving.values.any((moving) => _sameBranch(moving, land));

  /// Whether [land], whose patches apply on its branch's tip but not over
  /// the lands under way ahead of it, waits for them in the queue,
  /// unchecked (S456; the coordinator's answer to S456's question): till
  /// each ended, landed or not. Once one lands, its try on their tip finds
  /// what it conflicts with, within that land's commits ([_triedOn]), or,
  /// for one its checker had still then, its own try as it's taken again
  /// ([_triesItself]); else it's checked as any other.
  bool _waitsOver(UnitLand land) {
    final waits = _waitsFor[land.key];
    if (waits == null) return false;
    if (waits.keys.any(_open.containsKey)) return true;
    _waitsFor.remove(land.key);
    // Its checker may have had it still as one of them moved its branch,
    // which S443's try passes by: it tries itself on the tip it reads.
    _triesItself[land.key] = waits.tip;
    return false;
  }

  /// Whether [land] is under way (S456): taken by a checker, checking, or
  /// passed and waiting to commit ([_mayBeUnder]). One whose check starts
  /// again is none: it's checked over those under way when it's taken
  /// again.
  bool _underWay(UnitLand land) =>
      _mayBeUnder(land) &&
      !_restarts.contains(land.key) &&
      switch (_taken[land.key]) {
        null => land.phase != LandPhase.queued,
        _ => true,
      };

  /// Whether a land may be checked over [land] (S456): open, not on its
  /// branch yet, nor moving it, left by none; none whose failure waits
  /// ([_failureWaits]), as it lands as it was checked never, nor one tried
  /// on a new tip, nor one let go.
  bool _mayBeUnder(UnitLand land) =>
      _open.containsKey(land.key) &&
      land.movedAt == null &&
      land.moveStartedAt == null &&
      !_left.containsKey(land.key) &&
      switch (_taken[land.key]) {
        _triedNow || _failsOver || '' => false,
        _ => true,
      };

  /// The lands [land], taken, is checked over (S456; SPEC §19, Checkers, a
  /// pool), in the order their patches apply: of the lands on its branch,
  /// each under way that shares one of its parts ([_shares]), and each
  /// that passed and waits for nothing but the committer, whatever its
  /// parts, as it commits before [land] (the coordinator's answer to
  /// S456's third question), so no project's check runs again for it;
  /// each under way that shares one with those, and each that one of those
  /// was checked over and may still be ([UnitLand.checksOver];
  /// [_mayBeUnder]), so its check holds all that lands before it. None that
  /// waits for it to commit, as it was checked over it, or over one that
  /// was ([_overIt]): those land after it. Each comes after the lands it
  /// was checked over, the rest in the queue's order ([_byPlace]).
  ///
  /// One by pull request is made over those by pull request ahead of it in
  /// the queue's order, and no other land is over them, as GitHub checks
  /// both (S670; lands.md): over each it shares a part with alone
  /// ([_pullRunsAgain]), never over those that one shares one with, as its
  /// head carries what's under it, which GitHub's squash would merge too, so
  /// one that left would have it run again for a part it doesn't share. What
  /// it didn't have under it is a move at its turn, as any other
  /// ([_pullRebased]). Where one under it was made again over
  /// others, its migration (S496) or its generated code (S759), they come
  /// under it too, as its patch is made on them. It passes by one whose own
  /// failure waits, and one that waits for the lands it doesn't apply over.
  List<UnitLand> _overFor(UnitLand land) {
    final after = _overIt(land);
    final byPull = land.pullRequest != null;
    final open = [
      for (final each in _open.values.toList()..sort(_byPlace))
        if (each.key != land.key &&
            !after.contains(each.key) &&
            _sameBranch(each, land) &&
            _mayBeUnder(each) &&
            (each.pullRequest != null) == byPull &&
            (!byPull ||
                _byPlace(each, land) < 0 &&
                    !_pullsFailing.contains(each.key) &&
                    !_waitsFor.containsKey(each.key)))
          each,
    ];
    bool isUnder(UnitLand from, UnitLand each) => from.key == land.key
        ? _pullRunsAgain(land, _partsOf(each).toSet())
        : (from.checksOver?.contains(each.key) ?? false) &&
              _entriesOf(from).any((entry) => entry.remade != null);
    final over = <String, UnitLand>{};
    final reached = [land];
    while (reached.isNotEmpty) {
      final from = reached.removeLast();
      for (final each in open) {
        if (over.containsKey(each.key)) continue;
        if (byPull
            ? isUnder(from, each)
            : (_underWay(each) && _shares(from, each)) ||
                  (from.key == land.key && _passedToCommit(each)) ||
                  (from.key != land.key &&
                      (from.checksOver?.contains(each.key) ?? false))) {
          over[each.key] = each;
          reached.add(each);
        }
      }
    }
    final ordered = <UnitLand>[];
    void place(UnitLand each) {
      if (ordered.any((placed) => placed.key == each.key)) return;
      for (final key in each.checksOver ?? const <String>[]) {
        if (over[key] case final before?) place(before);
      }
      ordered.add(each);
    }

    for (final each in open) {
      if (over.containsKey(each.key)) place(each);
    }
    return ordered;
  }

  /// Whether [land] passed and waits for nothing but the committer (S456;
  /// [_overFor]): its check passed, and each land it was checked over is
  /// on its branch.
  bool _passedToCommit(UnitLand land) =>
      land.phase == LandPhase.committing &&
      _taken[land.key] == _toCommitNow &&
      _overOpen(land) == null;

  /// The keys of the open lands that wait for [land] to commit (S456): each
  /// checked over it, or over one of those, so none of them is ever
  /// checked under it.
  Set<String> _overIt(UnitLand land) {
    final after = <String>{};
    var grew = true;
    while (grew) {
      grew = false;
      for (final each in _open.values) {
        if (each.key == land.key || after.contains(each.key)) continue;
        if (each.checksOver?.any(
              (key) => key == land.key || after.contains(key),
            ) ??
            false) {
          after.add(each.key);
          grew = true;
        }
      }
    }
    return after;
  }

  /// The pool [land] is checked in (S280; the coordinator's answer to
  /// S280's first round): its project's, by its name, when its settings
  /// list its checkers; else the one the lands of all projects that list
  /// none share, as one land ran at a time before ([checkerHere]).
  String _poolOf(UnitLand land) {
    final project = land.place.project;
    final listed = settings.current.projects[project]?.checkers ?? const [];
    return listed.isEmpty || project == null ? '' : project;
  }

  /// The checkers of [land]'s project, as the team's settings list them
  /// now (S280): one here when they list none ([checkerHere]).
  List<LandChecker> _checkersOf(UnitLand land) {
    final listed =
        settings.current.projects[land.place.project]?.checkers ?? const [];
    return listed.isEmpty ? const [checkerHere] : listed;
  }

  /// What writes the files of [project] that no patch's are merged into, as
  /// the team's settings list it now (S759); none for a project they don't
  /// name.
  List<LandGenerator> _generatorsOf(String? project) =>
      settings.current.projects[project]?.generators ?? const [];

  /// The checker [land]'s checker took it as ([_taken]), as the settings
  /// list it now; one with nothing of its own when they list it no more
  /// (S280). Once its check passed, or while its failure waits, the one
  /// that checked it ([UnitLand.checker]; S456).
  LandChecker _checkerOf(UnitLand land) {
    final taken = _taken[land.key];
    final name = _isChecker(taken) ? taken! : land.checker ?? checkerHere.name;
    return _checkersOf(land).where((each) => each.name == name).firstOrNull ??
        (
          name: name,
          cores: null,
          jobs: null,
          parts: null,
          guard: null,
          host: null,
          prepare: null,
        );
  }

  /// Whether [checker] takes [land] (S280): it takes all parts, or each
  /// part [land] touches; one that touches none goes to any. A land that
  /// touches a part its project's settings name no more, as an edit
  /// renamed it, goes to one that takes all their parts now, which they
  /// always list ([parseTeamWorkflow]). One whose check on another machine
  /// didn't end there goes to a checker here, while its pool has one that
  /// takes its parts, else to one on another machine again (S438;
  /// [UnitLand.checksHere]). One by pull request goes to one here alone, as
  /// GitHub is told it was checked here (S885).
  bool _takes(LandChecker checker, UnitLand land) =>
      _takesParts(checker, land) &&
      !(checker.host != null && _isHere(land)) &&
      !(checker.host != null &&
          (land.checksHere ?? false) &&
          _checkersOf(
            land,
          ).any((each) => each.host == null && _takesParts(each, land)));

  /// Whether [checker] takes the parts [land] touches (S280; [_takes]).
  bool _takesParts(LandChecker checker, UnitLand land) {
    final taken = checker.parts;
    if (taken == null) return true;
    final named = {
      for (final part
          in settings.current.projects[land.place.project]?.parts ??
              const <LandPartSetting>[])
        part.name,
    };
    final touched = _partsOf(land);
    return touched.every(named.contains)
        ? touched.every(taken.contains)
        : named.every(taken.contains);
  }

  /// The parts [land]'s patches touch (S280), by their names: all its
  /// project's for a land from before S280.
  static List<String> _partsOf(UnitLand land) =>
      land.parts ??
      [for (final part in land.place.parts ?? const <LandPart>[]) part.name];

  /// Whether [land], a split's half, waits for the halves before it to end
  /// (S227; S280): its halves check in turn, the first first, as their
  /// split's wake says.
  bool _halfWaits(UnitLand land) {
    final (half, root) = (land.half, land.splitOf);
    if (half == null || root == null) return false;
    return _open.values.any(
      (other) =>
          other.key != land.key &&
          other.splitOf == root &&
          other.half != null &&
          other.half!.compareTo(half) < 0,
    );
  }

  /// The parts of [land] it checks again once a commit touching [moved],
  /// parts by their names, lands on its branch after its check (S280;
  /// the coordinator's default, and its answer to S280's map): each it
  /// touches, with a check or tests (S469), that's among them or reads one
  /// of them.
  static Set<String> _rechecked(UnitLand land, Set<String> moved) {
    final touched = _partsOf(land);
    return {
      for (final part in land.place.parts ?? const <LandPart>[])
        if (touched.contains(part.name) &&
            _partChecks(part) &&
            (moved.contains(part.name) ||
                (part.reads ?? const <String>[]).any(moved.contains)))
          part.name,
    };
  }

  /// Whether [part] checks, with a check or tests of its own (S469).
  static bool _partChecks(LandPart part) =>
      (part.check?.trim().isNotEmpty ?? false) ||
      (part.tests?.trim().isNotEmpty ?? false);

  /// Whether [land], by pull request, runs its CI again at its turn once
  /// commits touching [moved], parts by their names, merged on its branch
  /// since its run (S620; lands.md; SPEC §19: two units green alone never
  /// land broken together): when they touch a part of its own, one that
  /// part reads, or one that reads it, both ways, as the lands this
  /// machine checks share them ([_sharedWith]), since its CI checks the
  /// parts its patch touches with those they read, and a part's check may
  /// read those that read it, as the client's analyzes the app; in a
  /// project none of whose parts checks, whatever they touch, as its CI is
  /// then its whole check. Else it merges as its run passed.
  static bool _pullRunsAgain(UnitLand land, Set<String> moved) =>
      !(land.place.parts ?? const <LandPart>[]).any(_partChecks) ||
      _sharedWith(land, moved).isNotEmpty;

  /// The parts [land] touches that it shares with a land touching
  /// [other], parts by their names (S456; SPEC §19, Checkers, a pool):
  /// each among them, or reading one of them, or read by one of them,
  /// whether it has a check of its own or not, as its project's check
  /// checks it too.
  static Set<String> _sharedWith(UnitLand land, Set<String> other) {
    final parts = land.place.parts ?? const <LandPart>[];
    final readByOther = {
      for (final part in parts)
        if (other.contains(part.name)) ...?part.reads,
    };
    final touched = _partsOf(land);
    return {
      for (final part in parts)
        if (touched.contains(part.name) &&
            (other.contains(part.name) ||
                (part.reads ?? const <String>[]).any(other.contains) ||
                readByOther.contains(part.name)))
          part.name,
    };
  }

  /// Whether [a] and [b] share a part (S280; S456; SPEC §19, Checkers, a
  /// pool): on one branch ([_sameBranch]), one touches a part the other
  /// touches or reads ([_sharedWith]).
  static bool _shares(UnitLand a, UnitLand b) =>
      _sameBranch(a, b) && _sharedWith(a, _partsOf(b).toSet()).isNotEmpty;

  /// Whether [a] and [b] land on one branch (S280): by its name, in one
  /// repository (S571), as a team's in another repository has a branch of
  /// that name of its own; for a land from before it, which names none, of
  /// one project, by its name, as its coordinators may each start in a
  /// folder of their own within it, and of one folder for a land of none.
  static bool _sameBranch(UnitLand a, UnitLand b) =>
      a.place.branch == b.place.branch &&
      switch ((a.place.repository, b.place.repository)) {
        (final one?, final other?) => one == other,
        _ => switch ((a.place.project, b.place.project)) {
          (final one?, final other?) => one == other,
          _ => a.place.folder == b.place.folder,
        },
      };

  /// Checks [first], which its checker took ([_taken]), from where it
  /// stands (S280): its check ([_landChecked]), on to the commits' run once
  /// it passed, where it waits to commit off the checkers, its checker
  /// free at its pass (S456; SPEC §19, Checkers, a pool); one that fails
  /// ends there ([_landStage]), and its checker is free. Then the free
  /// checkers take the lands that wait. One that can't be written stops
  /// the lands ([_stuck]).
  Future<void> _checkRun(UnitLand first) async {
    var ran = false;
    try {
      ran = await _landStage(first, (land, names) async {
        await _landChecked(land, names, _checkerOf(land));
        return true;
      });
    } finally {
      _unread.remove(first.key);
      _triesItself.remove(first.key);
      final now = _open[first.key];
      if (!ran || now == null || now.phase == LandPhase.queued) {
        _taken.remove(first.key);
      } else if (now.phase == LandPhase.committing) {
        _taken[first.key] = _toCommitNow;
        // Passed as a land it was over left: it checks again instead
        // ([_overLeft]).
        _restarts.remove(first.key);
      }
      if (!ran) _stuck = true;
      await _dispatch();
    }
  }

  /// Sends back each open land checked over one that ended without
  /// landing (S456; SPEC §19, Checkers, a pool; [_left]), without it,
  /// within the units' lock: one still checking, or made ready to, or
  /// whose failure waits ([_failureWaits]), has its check stopped, and it
  /// starts again at the queue's front ([_restarts]); one that passed and
  /// waits to commit checks again what changed under it
  /// ([_checksAgainWithout]); one back in the queue already is checked over
  /// the lands under way when a checker takes it again. One by pull request
  /// is made again without it, its run going or passed (S670;
  /// [_pullWithout]).
  void _overLeft() {
    if (_left.isEmpty) return;
    for (final land in _open.values.toList()) {
      final gone = [
        for (final key in land.checksOver ?? const <String>[]) ?_left[key],
      ];
      if (gone.isEmpty || land.movedAt != null || _commitsStarted(land)) {
        continue;
      }
      final goneNames = [for (final left in gone) ...left.names];
      // One by pull request is made again without it once its read ended
      // (S670).
      if (land.pullRequest != null) {
        if (_pullsRead.add(land.key)) {
          _run(() => _pullWithout(land, goneNames));
        }
        continue;
      }
      final taken = _taken[land.key];
      final names = _landNames(land).join(' ');
      if (land.phase == LandPhase.committing) {
        // None takes it yet as the lands are first handed on after a
        // start, when it's next taken to commit ([_dispatched]).
        if ((taken == null || taken == _toCommitNow) &&
            land.key != _committingNow &&
            _sendingBack.add(land.key)) {
          _run(
            () => _locked(
              () => _checksAgainWithout(land.key, goneNames, {
                for (final left in gone) ...left.parts,
              }),
            ),
          );
        }
        continue;
      }
      if (land.phase == LandPhase.queued &&
          !_isChecker(taken) &&
          !_failing.containsKey(land.key)) {
        continue;
      }
      if (!_restarts.add(land.key)) continue;
      _log(
        'the land of $names starts its check again at the queue\'s front: '
        '${wordList(goneNames)}, which it was checked over, left the queue',
      );
      _failing.remove(land.key)?.complete();
      if (land.phase == LandPhase.checking &&
          land.checks.isNotEmpty &&
          land.worktree != null) {
        _stops[land.key] = landing.stop(_checkFiles(land).run).catchError((
          Object error,
        ) {
          _log('the check of $names couldn\'t be stopped: $error');
        });
      }
    }
    _left.removeWhere(
      (key, _) =>
          !_open.values.any((each) => each.checksOver?.contains(key) ?? false),
    );
  }

  /// [key]'s land, checked and waiting to commit, back to the queue to
  /// check again what changed under it, as lands it was checked over,
  /// [gone], which touched [goneParts], left (S456; SPEC §19, Checkers, a
  /// pool), ahead of the lands that wait, as a land whose branch moved goes
  /// back ([_rebased]): the checks of the parts it shares with them, both
  /// ways ([_sharedWith]), and once it's taken, those of the parts the
  /// trees it was checked on and is checked on next tell apart, and its
  /// project's ([_chosenAfter]). One that shares with them no part that
  /// checks, with a check or tests of its own, in a pool whose parts
  /// check, stays to commit, without them, unless its team names its own
  /// check (S582; [_choosesNoPart]): its commit checks what changed under
  /// it, its project's check there (S489; [_rebased]). One whose
  /// commits run now is left to them: its move finds what changed. Within
  /// the units' lock.
  Future<void> _checksAgainWithout(
    String key,
    List<String> gone,
    Set<String> goneParts,
  ) async {
    try {
      final land = _open[key];
      if (land == null ||
          land.phase != LandPhase.committing ||
          _commitsStarted(land) ||
          key == _committingNow ||
          _taken[key] != _toCommitNow) {
        return;
      }
      final shared = _sharedWith(land, goneParts);
      if (_choosesNoPart(land, shared)) {
        // Its check is its commit's now, on its own patches alone, over
        // what moved since the tree it was checked on, which it keeps; it
        // hasn't passed till that check does ([_checksInItsCommit]).
        await _saveLand(
          land.copyWith(
            checksOver: [
              for (final each in land.checksOver ?? const <String>[])
                if (!_left.containsKey(each)) each,
            ],
            checker: null,
          ),
        );
        _log(
          'the land of ${_landNames(land).join(' ')} checks what changed '
          'under it in its commit: ${wordList(gone)}, which it was checked '
          'over, left the queue',
        );
      } else {
        await _saveLand(
          land.copyWith(
            phase: LandPhase.queued,
            checks: const [],
            againParts: shared.toList(),
            againProject: false,
            rechecks: (land.rechecks ?? 0) + 1,
          ),
        );
        _taken.remove(key);
        _log(
          'the land of ${_landNames(land).join(' ')} checks again what '
          'changed under it: ${wordList(gone)}, which it was checked over, '
          'left the queue',
        );
      }
    } finally {
      _sendingBack.remove(key);
    }
    _dispatched();
  }

  /// Tells each land whose check failed over lands that hadn't passed yet
  /// its failure's wait is over (S456; the coordinator's answer to S456's
  /// question; [_failing]): once each of those passed, its failure its
  /// own, or one left, which starts its check again ([_overLeft]).
  void _failureWaits() {
    for (final MapEntry(:key, value: waits) in _failing.entries.toList()) {
      final land = _open[key];
      if (land == null ||
          _restarts.contains(key) ||
          _overUnpassed(land).isEmpty) {
        _failing.remove(key);
        waits.complete();
      }
    }
  }

  /// The lands [land] was checked over whose checks haven't passed yet
  /// (S456): open, not on its branch, and not waiting to commit, as one
  /// that passed and checks again, as a land it was over left, hasn't
  /// passed till its check again does; nor waiting to commit with its
  /// check its commit's to run, which hasn't passed till that check does
  /// (S489; [_checksInItsCommit]). One by pull request passed once its CI
  /// did (S670).
  List<UnitLand> _overUnpassed(UnitLand land) => [
    for (final key in land.checksOver ?? const <String>[])
      if (_open[key] case final over?
          when over.movedAt == null &&
              (over.pullRequest == null
                  ? over.phase != LandPhase.committing ||
                        _checksInItsCommit(over)
                  : over.pullRequest!.greenAt == null) &&
              !_left.containsKey(key))
        over,
  ];

  /// Runs the commits of the lands checked, one at a time, unless they run
  /// now (S280; SPEC §19, Checkers, a pool): in the order their checks
  /// first passed, but for one that waits for the lands it was checked
  /// over (S456; [_overOpen]), or is held back by a land that checks again
  /// ([_heldBack]), each from where it stands to its end ([_commitRun]).
  /// They stop once the units close, or at one that can't be written.
  void _runCommits() {
    if (_commitsRun || _closed || _stuck) return;
    _commitsRun = true;
    _run(() async {
      try {
        while (!_closed && !_stuck) {
          final next = _toCommit();
          if (next == null || !await _commitRun(next)) break;
        }
      } finally {
        _commitsRun = false;
      }
    });
  }

  /// The land to commit next (S280): of the lands checked, waiting to
  /// commit or by pull request, the one whose commits started, as a stop
  /// leaves it, to end first; else the first whose check passed, but for
  /// one that waits for a land it was checked over to commit (S456;
  /// [_overOpen]), one that goes back to check again without a land it was
  /// checked over, which left ([_left]), those held back ([_heldBack]), and
  /// those after one whose merge GitHub refused, on its branch (S885;
  /// [_mergeRefused]); null for none.
  UnitLand? _toCommit() {
    final checked = [
      for (final land in _open.values)
        if (land.phase == LandPhase.committing && _taken.containsKey(land.key))
          land,
    ]..sort(_byPassed);
    if (checked.where(_commitsStarted).firstOrNull case final started?) {
      // A merge read again in a minute holds the commits till then (S425).
      return _mergeUnread.contains(started.key) ? null : started;
    }
    _held.retainAll(_open.keys);
    final refused = <UnitLand>[];
    for (final land in checked) {
      // One GitHub refused to merge is asked again in a minute, its branch
      // its own till it merges or leaves, with a pull request or none (S885).
      if (_mergeUnread.contains(land.key)) {
        refused.add(land);
        continue;
      }
      if (refused.where((each) => _sameBranch(each, land)).firstOrNull
          case final first?) {
        if (_held.add(land.key)) {
          _log(
            'the land of ${_landNames(land).join(' ')} waits to commit: '
            'GitHub refuses the merge of ${_namesOrCommit(first)}, which goes '
            'first on ${land.place.branch}',
          );
        }
        continue;
      }
      if (_waitsForLine(land)) {
        if (_held.add(land.key)) {
          _log(
            'the land of ${_landNames(land).join(' ')} waits to commit: a '
            'line of units lands on ${land.place.branch} first',
          );
        }
        continue;
      }
      if (land.checksOver?.any(_left.containsKey) ?? false) continue;
      if (_overOpen(land) case final over?) {
        if (_held.add(land.key)) {
          _log(
            'the land of ${_landNames(land).join(' ')} waits to commit: '
            'it was checked over ${_landNames(over).join(' ')}, which '
            'commits first',
          );
        }
        continue;
      }
      final by = _heldBack(land);
      if (by == null) return land;
      if (_held.add(land.key)) {
        _log(
          'the land of ${_landNames(land).join(' ')} waits to commit: '
          '${_landNames(by).join(' ')}, checked before it, '
          '${by.pullRequest == null
              ? 'checks ${wordList(_rechecked(by, _partsOf(land).toSet()).toList())}'
              : _isHere(by)
              ? 'is checked here'
              : 'runs its CI on GitHub'} '
          'again',
        );
      }
    }
    return null;
  }

  /// The first of the lands [land] was checked over that's still open and
  /// not on its branch (S456; [UnitLand.checksOver]): [land] commits right
  /// after them, in the order their checks started, with no second check;
  /// null for none.
  UnitLand? _overOpen(UnitLand land) => [
    for (final key in land.checksOver ?? const <String>[])
      if (_open[key] case final over? when over.movedAt == null) over,
  ].firstOrNull;

  /// Whether [land]'s commits started (S280): their start written, or its
  /// branch moved.
  static bool _commitsStarted(UnitLand land) =>
      land.commitStartedAt != null || land.movedAt != null;

  /// The order checked lands commit in (S280): by when their checks first
  /// passed, a land that checks again keeping its place.
  static int _byPassed(UnitLand a, UnitLand b) {
    for (final order in [
      (a.committingAt ?? a.queuedAt).compareTo(b.committingAt ?? b.queuedAt),
      (a.id ?? 0).compareTo(b.id ?? 0),
    ]) {
      if (order != 0) return order;
    }
    return 0;
  }

  /// The land [land], checked, waits to commit for (S280; the
  /// coordinator's answer to S280's map): one that checks again, on its
  /// branch, whose check passed before [land]'s, and that [land]'s commit
  /// would send back again, as it touches a part that land checks again,
  /// or one that part reads ([_rechecked]); null for none. Else a stream
  /// of lands of one part could send one back for ever.
  ///
  /// One by pull request whose CI runs again at its turn (S425) holds back
  /// so each land on its branch it passed before whose commit would have
  /// it run again once more ([_pullRunsAgain]; S620): a land that shares
  /// none of its parts, either way, commits meanwhile.
  ///
  /// One checked over [land] holds none (S456): it waits for [land] to
  /// commit ([_overOpen]).
  UnitLand? _heldBack(UnitLand land) => _open.values
      .where(
        (other) =>
            other.key != land.key &&
            !(other.checksOver?.contains(land.key) ?? false) &&
            (other.rechecks ?? 0) > 0 &&
            other.phase != LandPhase.committing &&
            _byPassed(other, land) < 0 &&
            _sameBranch(other, land) &&
            (other.pullRequest != null
                ? _pullRunsAgain(other, _partsOf(land).toSet())
                : _rechecked(other, _partsOf(land).toSet()).isNotEmpty),
      )
      .firstOrNull;

  /// Commits [first], checked, from where it stands to its end (S280;
  /// S164): on its branch's tip now ([_rebased]), or back to the queue to
  /// check again; then its commits, the branch moved, the index of the
  /// tree that has it, the push and the after-land script, as before
  /// ([_landStage]). It waits off the checkers from its pass (S456), and
  /// leaves [_taken] once it ended or went back; then the free checkers
  /// take the lands that wait. Returns whether the
  /// commits go on: false once the units close, or at one that can't be
  /// written, which stops the lands ([_stuck]).
  Future<bool> _commitRun(UnitLand first) async {
    var ran = false;
    _committingNow = first.key;
    try {
      ran = await _landStage(first, (land, names) async {
        final rebased = land.pullRequest == null
            ? await _rebased(land, names)
            : await _pullRebased(land, names);
        if (rebased == null) return true;
        UnitLand at;
        try {
          at = await _landCommitted(rebased, names);
          // The lands that wait on its branch, tried on its new tip (S443).
          await _triedOn(at);
        } finally {
          // Then a checker takes the next on its branch (S456; [_pick]).
          if (_moving.remove(rebased.key) != null) _run(_dispatch);
        }
        at = await _landSynced(at);
        await _landCleared(at, names);
        at = await _landPushed(at);
        await _landAfter(at, names);
        return false;
      });
    } finally {
      _committingNow = null;
      // One by pull request whose CI runs again, or whose merge is read
      // again, stays GitHub's (S425).
      if (_open[first.key] case final now?
          when now.pullRequest != null &&
              (now.phase == LandPhase.checking ||
                  _mergeUnread.contains(now.key))) {
      } else {
        _taken.remove(first.key);
      }
      if (!ran) _stuck = true;
      await _dispatch();
    }
    return ran;
  }

  /// What [_taken] holds for a land that waits, tried on a new tip, while
  /// it goes back (S443; [_triedOn]): no checker's name.
  static const _triedNow = 'tried on a new tip';

  /// What [_taken] holds for a land whose check passed, as it waits to
  /// commit, off the checkers (S456; SPEC §19, Checkers, a pool): its
  /// checker is free at its pass.
  static const _toCommitNow = 'waits to commit';

  /// What [_taken] holds for a land whose check failed over lands that
  /// hadn't passed yet, as its failure waits for them, off the checkers
  /// (S456; [_failureWaits]).
  static const _failsOver = 'its failure waits for the lands it was over';

  /// Whether [taken], what [_taken] holds for a land, names a checker that
  /// checks it now (S456): none of what it holds for a land GitHub checks,
  /// one tried on a new tip, one waiting to commit, one whose failure
  /// waits, or one let go.
  static bool _isChecker(String? taken) => switch (taken) {
    null || '' || _onGitHub || _triedNow || _toCommitNow || _failsOver => false,
    _ => true,
  };

  /// Tries each land that waits on [landed]'s branch on the tip its
  /// commits left (S443; SPEC §19, The land queue), in the queue's order:
  /// its patches in their order, each three-way on a scratch index, as its
  /// own check will apply them ([ReviewWorktrees.conflictOf]). One that
  /// doesn't apply goes back at once, as it would at its turn
  /// ([_landStage], [_givenBack]), keeping its place for its next land;
  /// its findings name the files it conflicts in, and the landed commits
  /// that changed each since its base ([_stoppedApplying]). One that
  /// applies stays as it was. A land by pull request is tried as any
  /// other, as its turn would rebase it (S425): one whose pull request is
  /// read just then, as a minute's reads run, goes back once its read
  /// ends ([_goesBack]). A land under way isn't tried, nor one of several
  /// groups of entries, which its check splits ([_split]). It runs within
  /// [landed]'s commits, before a checker takes the next land on its
  /// branch ([_moving]), and takes each land that goes back as a checker
  /// would, so none starts its check meanwhile; one a checker took before
  /// the move is left to its check, which tries it on the tip it reads, as
  /// this would ([_triesItself]). What can't be read is logged, and the
  /// land stays.
  Future<void> _triedOn(UnitLand landed) async {
    final place = landed.place;
    final tip = await landing.tipOf(place.folder, place.branch);
    if (tip == null) return;
    final waiting = [
      for (final each in _open.values.toList()..sort(_byTurn))
        if (_waits(each) == 1 &&
            _sameBranch(each, landed) &&
            // A line isn't applied: it stands on its tip, or ends (S806).
            !_isLine(each) &&
            _groupsOf(_entriesOf(each)).length == 1 &&
            // One by pull request over a land still open is made on more
            // than this tip: its turn says whether it applies (S670).
            _overOpen(each) == null)
          each,
    ];
    for (final land in waiting) {
      if (_closed || _stuck) return;
      final failure = await _stoppedOn(
        land,
        _landNames(land),
        tip: tip,
        since: landed.tip,
      );
      if (failure != null) await _goesBack(land.key, failure, tip);
    }
  }

  /// What [land], [names], fails with, tried on [tip], its branch moved
  /// there from [since] (S443; [_triedOn], [_triedItself]): its patches in
  /// their order, each three-way on a scratch index, as its own check will
  /// apply them ([ReviewWorktrees.conflictOf]); for patches that don't
  /// apply, the files they conflict in and the commits that changed them
  /// ([_stoppedApplying]); null for patches that apply, or a try that
  /// couldn't be read, which is logged.
  Future<_CheckFails?> _stoppedOn(
    UnitLand land,
    List<String> names, {
    required String tip,
    required String? since,
  }) async {
    try {
      // One that conflicts in nothing but its migration registry and its
      // generated code stays, sorted by the verdict kept for it, no
      // generator run: its land makes them again (S496; S759).
      final conflict = await worktrees.conflictOf(
        land.place.folder,
        land.patches,
        at: tip,
        what: ReviewWorktrees.landOf(names),
        migrations: MigrationRemake.sort,
        generators: _generatorsOf(land.place.project),
      );
      if (conflict == null) return null;
      // Git's own failure, no patch's (S703).
      if (conflict.patch == null) throw conflict;
      return await _stoppedApplying(land, conflict, since: since, tip: tip);
    } on Object catch (error) {
      _log(
        'the land of ${names.join(' ')} couldn\'t be tried on '
        '${land.place.branch} at ${tip.substring(0, 7)}: $error',
      );
      return null;
    }
  }

  /// The lands by pull request that a new tip found not applying while
  /// their pull request was read, by their keys, each with why and that
  /// tip (S443; [_goesBack]): each goes back once its read ends
  /// ([_pullRead]).
  final _backAfterRead = <String, ({_CheckFails failure, String tip})>{};

  /// Sends the land whose key is [key] back from the queue, as [failure]
  /// says, its patches not applying on [tip] (S443; [_triedOn]): taken as
  /// a checker takes a land, then given back as at its turn
  /// ([_landStage]). One under way or ended since stays as it is. One by
  /// pull request whose pull request is read now goes back once its read
  /// ends ([_backAfterRead]), [read] then, and none is read while one
  /// goes back ([_pullsRead]).
  Future<void> _goesBack(
    String key,
    _CheckFails failure,
    String tip, {
    bool read = false,
  }) async {
    UnitLand? taken;
    try {
      taken = await _locked(() async {
        final now = _open[key];
        if (now == null || _waits(now) == 0) return null;
        if (now.pullRequest != null && !read && !_pullsRead.add(key)) {
          _backAfterRead[key] = (failure: failure, tip: tip);
          return null;
        }
        _taken[key] = _triedNow;
        // The tip it doesn't apply on, as a check's land names it.
        return _open[key] = now.copyWith(tip: tip);
      });
      if (taken == null) return;
      // Its head's check here ends first (S885).
      if (_isHere(taken)) await _pullRunCancelled(taken);
      var ran = false;
      try {
        ran = await _landStage(taken, (_, _) async => throw failure);
      } finally {
        _taken.remove(key);
        if (!ran) _stuck = true;
      }
    } finally {
      if (read || taken?.pullRequest != null) _pullsRead.remove(key);
    }
  }

  /// [land]'s failure as it waits, its patches not applying on [tip] as
  /// [conflict] says (S443): the files it conflicts in, then each with
  /// the landed commits that changed it from its unit's base, the commit
  /// its last done was checked on (S131), else from [since], the tip it
  /// applied on last, to [tip], each by its commit and its subject; one
  /// whose commits can't be read is named in the conflict alone.
  Future<_CheckFails> _stoppedApplying(
    UnitLand land,
    ReviewWorktreeException conflict, {
    required String? since,
    required String tip,
  }) async {
    final entries = _entriesOf(land);
    final faulty =
        entries
            .where((entry) => _appliedOf(entry) == conflict.patch)
            .firstOrNull ??
        entries.first;
    final unit = _units[faulty.unit];
    final base = unit == null
        ? null
        : (await _lastStep(unit, UnitStepKind.done))?.base;
    final from = base ?? since;
    final changes = <String>[];
    if (from != null) {
      for (final file in conflict.files) {
        final List<({String commit, String subject})> commits;
        try {
          commits = await landing.commitsOf(land.place.folder, from, tip, file);
        } on LandException catch (error) {
          // Its conflict goes back still, named alone.
          _log('the commits that changed $file can\'t be read: $error');
          continue;
        }
        if (commits.isEmpty) continue;
        changes.add(
          '$file changed since ${base == null ? '' : 'its base '}'
          '${from.substring(0, 7)} in ${wordList([for (final (:commit, :subject) in commits) '${commit.substring(0, 7)} ($subject)'])}',
        );
      }
    }
    final lines = [conflict.message, ...changes].join('\n');
    return _CheckFails(
      entries.length > 1
          ? 'their patches don\'t apply'
          : 'its patch doesn\'t apply',
      tail: lines,
      lines: lines,
      patch: conflict.patch,
    );
  }

  /// The order lands run in (S227; S243): the checks under way first, as a
  /// start finds them, a split's halves and the lands that check again
  /// with them, where the lands they split stood, the first half first;
  /// then the lands that touch no part, then the rest that go next, then
  /// the rest, each by its turn ([_turnOf], [_byPlace]).
  int _byTurn(UnitLand a, UnitLand b) {
    final waits = _waits(a).compareTo(_waits(b));
    return waits != 0 ? waits : _byPlace(a, b);
  }

  /// The queue's order of [a] and [b], under way or not ([_byTurn]; L299):
  /// the lands whose patches touch no part, ahead of those moved or called
  /// first (S311; SPEC §19, Lands: "One that touches no part goes next"),
  /// then the rest that go next, then the rest, each by its turn
  /// ([_turnOf]), a split's first half first; before them all, a line of
  /// units, for which they wait ([_waitsForLine], S806).
  static int _byPlace(UnitLand a, UnitLand b) {
    int next(UnitLand land) => switch ((_partsOf(land), land.goesNext)) {
      _ when _isLine(land) => -1,
      ([], _) => 0,
      (_, true) => 1,
      _ => 2,
    };
    for (final order in [
      next(a).compareTo(next(b)),
      _turnOf(a).compareTo(_turnOf(b)),
      (a.half ?? '').compareTo(b.half ?? ''),
      (a.id ?? 0).compareTo(b.id ?? 0),
    ]) {
      if (order != 0) return order;
    }
    return 0;
  }

  /// 1 for [land] waiting its turn (S243): queued, of a call's, not taken
  /// by a checker ([_taken]), which a move may move; 0 for one under way,
  /// from the moment a checker took it, its split's halves and a land that
  /// checks again too (S280).
  int _waits(UnitLand land) =>
      land.phase == LandPhase.queued &&
          land.half == null &&
          (land.rechecks ?? 0) == 0 &&
          !_taken.containsKey(land.key)
      ? 1
      : 0;

  /// The order landed lands' after-steps run in (S243): the order they
  /// landed, by when their branch moved, which the queue's lands do one
  /// after another, whatever their turns were.
  static int _byLanded(UnitLand a, UnitLand b) {
    for (final order in [
      (a.movedAt ?? a.queuedAt).compareTo(b.movedAt ?? b.queuedAt),
      (a.id ?? 0).compareTo(b.id ?? 0),
    ]) {
      if (order != 0) return order;
    }
    return 0;
  }

  /// [land]'s turn ([UnitLand.turn]); on a land from before S243, its
  /// split's id, or its own.
  static int _turnOf(UnitLand land) =>
      land.turn ?? land.splitOf ?? land.id ?? 0;

  /// Where [coordinator]'s team's units are checked and land, as the
  /// team's settings say ([_Place]): its project's name, null for none;
  /// how they land, null when the settings say nothing of it; the folder
  /// whose HEAD a done is checked at, a review made at and a land made
  /// from, where its after-land script runs, and those words of it. Its
  /// coordinator's folder and its project's land, unless the project's
  /// `teams:` name its chat (S134; team/p12 A): then the worktree there,
  /// `<parent>/<worktree>` beside the repository, by its real path
  /// ([Repositories.realPath]), on its branch, the project's when it names
  /// none, with its check, the project's when it names none, under the
  /// project's guard. A team on its project's branch is in the project's
  /// own folder when it names no worktree; one on a branch of its own
  /// names its worktree, of its project's repository or of another, whose
  /// own repository holds its branch, its review worktrees, its lands'
  /// worktrees, their commits and their push (S571), and pushes and runs
  /// after its land only what it names, its after-land script in its
  /// worktree, and its project's parts' checks, none of their after-steps
  /// (S227). Without [checked], it isn't refused.
  ///
  /// Throws [AgentException] `invalid` for a team on its project's branch
  /// in a worktree that isn't the project's, one on a branch of its own
  /// that names no worktree, or a worktree that isn't on its branch;
  /// `failed` when git can't say who has it (S703).
  Future<_Place> _placeOf(Chat coordinator, {bool checked = true}) async {
    final projectId = coordinator.projectId;
    final project = projectId == null
        ? null
        : await withSession(
            (session) => Project.db.findById(session, projectId),
          );
    final land = project == null
        ? null
        : settings.current.projects[project.name];
    final name = coordinator.name;
    final team = name == null ? null : land?.teams[name];
    if (project == null || land == null || name == null || team == null) {
      return (
        project: project?.name,
        land: land,
        folder: coordinator.cwd,
        head: 'the coordinator\'s HEAD',
        team: null,
      );
    }
    final home = await Repositories.realPath(project.folder);
    final parent = home.substring(0, home.lastIndexOf('/'));
    final named = team.worktree ?? home.substring(parent.length + 1);
    final worktree = await Repositories.realPath('$parent/$named');
    final branch = team.branch ?? land.branch;
    final placed = (name: name, named: named, branch: branch);
    // A branch of its own: another name, or one of another repository,
    // which may have a branch of the project's name too (S571).
    final own =
        branch != land.branch ||
        (worktree != home &&
            await Directory(worktree).exists() &&
            await worktrees.repositoryOf(worktree) !=
                await worktrees.repositoryOf(home));
    if (checked && !own && worktree != home) {
      throw _invalid(
        'team $name lands on ${land.branch}, ${project.name}\'s own branch, '
        'so its worktree is ${project.name}\'s, not $named: give it a branch '
        'of its own, or no worktree',
      );
    }
    if (checked && own && team.worktree == null) {
      final holder = await _checkedOutIn(home, branch);
      throw _invalid(
        'team $name lands on $branch, a branch of its own, so it names its '
        'worktree: '
        '${holder == null ? 'no worktree has $branch checked out' : '$branch is checked out in $holder'}',
      );
    }
    if (checked) {
      // The worktree's own repository says who has its branch: one of a
      // branch of its own may be another's than its project's (S571); the
      // project's, as before, when the worktree isn't there.
      if (await _offBranch(
            placed,
            worktree,
            await _checkedOutIn(
              await Directory(worktree).exists() ? worktree : home,
              branch,
            ),
          )
          case final words?) {
        throw _invalid(words);
      }
    }
    return (
      project: project.name,
      land: (
        branch: branch,
        push: team.push ?? (own ? const <String>[] : land.push),
        guard: land.guard,
        check: team.check ?? land.check,
        after: team.after ?? (own ? null : land.after),
        teams: const <String, TeamLand>{},
        // Its parts' checks, and their after-steps only on the project's
        // own branch, as its after-land script (S227).
        parts: [
          for (final part in land.parts)
            own
                ? (
                    name: part.name,
                    paths: part.paths,
                    check: part.check,
                    tests: part.tests,
                    rerun: part.rerun,
                    files: part.files,
                    after: null,
                    reads: part.reads,
                    guard: part.guard,
                  )
                : part,
        ],
        generators: land.generators,
        // Its project's checkers check its lands (S280).
        checkers: land.checkers,
        // By pull request on its project's own branch alone (S425), as
        // its push.
        prs: !own && land.prs,
        prsAtOnce: land.prsAtOnce,
        prsHere: land.prsHere,
        // A team's lands have no nightly of their own: its project's
        // runs at the project's branch (S473).
        nightly: null,
        // On GitHub for its project's own repository's branch alone, as by
        // pull request (S679).
        tries: own ? null : land.tries,
      ),
      folder: worktree,
      head: '$branch\'s HEAD in $named',
      team: (
        name: name,
        named: named,
        branch: branch,
        check: team.check != null,
      ),
    );
  }

  /// The worktree of [folder]'s repository that has [branch] checked out,
  /// as [Landing.holderOf] finds it, for an agent's verb; null for none.
  ///
  /// Throws [AgentException] `failed` with git's words when it can't tell.
  Future<String?> _checkedOutIn(String folder, String branch) async {
    try {
      return await landing.holderOf(folder, branch);
    } on LandException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'git can\'t list the worktrees of $folder: ${error.message}',
        says: 'The project\'s worktrees couldn\'t be listed. Try again.',
      );
    }
  }

  /// Why [team]'s worktree, at [worktree], isn't where its units land
  /// (S134): it isn't on its branch, which [holder] has checked out, or no
  /// worktree has, as `git worktree list` says, [now] when it was before;
  /// null when it is, by their real paths.
  static Future<String?> _offBranch(
    ({String name, String named, String branch}) team,
    String worktree,
    String? holder, {
    bool now = false,
  }) async {
    if (holder != null && await Repositories.realPath(holder) == worktree) {
      return null;
    }
    return 'team ${team.name}\'s worktree ${team.named} isn\'t on its branch '
        '${team.branch}${now ? ' now' : ''}, '
        '${holder == null ? 'which no worktree has' : 'which $holder has'} '
        'checked out';
  }

  /// Team [teamId]'s units [names], each passed and landing in no land now,
  /// in the order they land: each after the units it's built over, which
  /// must land with it; under [prs], `prs: true`, which lands a unit at a
  /// time, that base first, `--alone` ([_oneAtATime], S571).
  List<TeamUnit> _toLand(
    int teamId,
    List<String> names, {
    required bool prs,
  }) {
    final named = <TeamUnit>[];
    for (final name in names) {
      final unit = _unitIn(teamId, name);
      if (named.any((each) => each.id == unit.id)) continue;
      if (_landsNow(unit.id!)) throw _invalid('${unit.name} lands now');
      if (unit.status != UnitStatus.passed) {
        throw _invalid(
          '${unit.name} is ${_statusOf(unit)}: a land takes passed units',
        );
      }
      if (_goesIn(unit)) throw _landsByLine(unit);
      named.add(unit);
    }
    final ordered = <TeamUnit>[];
    void place(TeamUnit unit) {
      if (ordered.any((each) => each.id == unit.id)) return;
      for (final over in _overChain(unit)) {
        final taken = named.where((each) => each.id == over.id).firstOrNull;
        if (taken == null) {
          throw _invalid(
            prs
                ? _oneAtATime(named, first: over)
                : '${unit.name} is built over ${over.name}, not landed: '
                      'land them together, ruddr unit land ${over.name} '
                      '${unit.name}',
          );
        }
        place(taken);
      }
      ordered.add(unit);
    }

    named.forEach(place);
    return ordered;
  }

  /// The refusal of a land of its own to [unit], which goes in with others
  /// ([passIn], S1031).
  static AgentException _landsByLine(TeamUnit unit) => _invalid(
    '${unit.name} goes in with ${unit.goesInWith}: the line it was joined '
    'into lands it, ruddr unit land --line <commit>',
  );

  /// The units of [base]'s team, neither landed nor dropped, that name it
  /// as the unit they're built over, or name one that reported since, itself
  /// built over it (S794), by their ids' order.
  List<TeamUnit> _builtOver(TeamUnit base) => [
    for (final unit in _units.openIn(base.coordinatorChatId))
      if (_standsOn(unit, base)) unit,
  ];

  /// Whether [unit] is built over [base], those that reported between them
  /// passed over, as they left nothing to land ([_builtOver]).
  bool _standsOn(TeamUnit unit, TeamUnit base) {
    final seen = {unit.id};
    var at = unit;
    while (at.overUnit != null) {
      final over = _named(at.coordinatorChatId, at.overUnit!);
      if (over == null || !seen.add(over.id)) return false;
      if (over.id == base.id) return true;
      if (over.status != UnitStatus.landed || !UnitRows.isReport(over)) {
        return false;
      }
      at = over;
    }
    return false;
  }

  /// Refuses to land [units], a team's, while a unit neither landed
  /// nor dropped is built over one of them and isn't among them (L276):
  /// it needs its base, and the base, as a rule, what it adds, as a new
  /// value of an enum the unit over takes. `--alone` says the base stands
  /// on its own. [_toLand]'s rule, from the base's side; under [prs], `prs:
  /// true`, a unit at a time, the base first, `--alone`
  /// ([_oneAtATime], S571).
  ///
  /// Throws [AgentException] `invalid`, naming the first such unit.
  void _refuseUnder(List<TeamUnit> units, {required bool prs}) {
    for (final base in units) {
      for (final over in _builtOver(base)) {
        if (units.any((each) => each.id == over.id)) continue;
        final together = [for (final each in units) each.name, over.name];
        throw _invalid(
          prs
              ? _oneAtATime(units, first: base)
              : '${over.name} is built over ${base.name}: land them '
                    'together, ruddr unit land ${together.join(' ')}, or '
                    'pass --alone if ${base.name} stands without it',
        );
      }
    }
  }

  /// Runs [stage] of [first], an open land, from where it stands (S164;
  /// S80; S280): its check ([_checkRun]) or its commits ([_commitRun]),
  /// each step's start written before it runs and its end after, so the
  /// server, started again, runs no step again that started unless it's
  /// safe to repeat. [stage] says whether the land goes on beyond it, to
  /// its commits or back to the queue; one that doesn't landed. A check
  /// that fails is split ([_split]), or, of one group of entries
  /// ([_groupsOf], S361), gives it back ([_givenBack]); what else fails
  /// wakes the coordinator, and once committed, holds the units that
  /// start after its land. Returns
  /// whether it ran: false once the units close, or when even its end
  /// can't be written, which leaves it open for the next land or start to
  /// take up. One whose coordinator's chat was deleted is let go
  /// ([_letGo]), as ended: before its check starts, or at its next step
  /// once what runs for it ended.
  Future<bool> _landStage(
    UnitLand first,
    Future<bool> Function(UnitLand land, List<String> names) stage,
  ) async {
    final land = first;
    final names = _landNames(land);
    if (land.phase == LandPhase.queued && _isForgotten(land)) {
      await _letGo(land, names);
      return true;
    }
    // What failed, for the coordinator: its words and its last lines.
    ({String words, String tail})? failed;
    // A check that failed, for its split or its entry's way back.
    _CheckFails? refused;
    try {
      if (await stage(land, names)) return true;
    } on _Stopped {
      return false;
    } on RemakeStopped {
      // The server's stop ended its migration's make, not its patch: it
      // goes on from here once the server is back (L540).
      return false;
    } on _Ended {
      return true;
    } on _MergeUnread {
      return true;
    } on _Forgotten {
      await _letGo(land, names);
      return true;
    } on _CheckFails catch (error) {
      refused = error;
    } on _LandEnds catch (error) {
      failed = (words: error.words, tail: error.tail);
    } on LandException catch (error) {
      final now = _open[land.key] ?? land;
      failed = (
        words: now.movedAt == null
            ? 'not landed: ${error.message}'
            : 'landed as ${now.commit!.substring(0, 7)}, then ${error.message}',
        tail: '',
      );
    } on Object catch (error) {
      // What its chat's delete took, as its units' rows, fails it so.
      if (_isForgotten(land)) {
        await _letGo(land, names);
        return true;
      }
      _log(
        'the land of ${names.join(' ')} in ${land.place.project} stopped: '
        '$error',
      );
      final now = _open[land.key] ?? land;
      failed = (
        words: now.movedAt == null
            ? 'not landed: $error'
            : 'landed as ${now.commit!.substring(0, 7)}, then $error',
        tail: '',
      );
    }
    // One by pull request that ended while its pull request was read, its
    // unit no longer passed, or taken out of the queue, ends no more
    // (S425).
    if (land.pullRequest != null && !_open.containsKey(land.key)) {
      return true;
    }
    try {
      final now = _open[land.key] ?? land;
      if (refused != null && !_stillPassed(now)) {
        // A unit of it dropped, or given back, while it checked: it ends
        // as a check that fails did before S227, nothing given back.
        await _landEnded(now, (
          words:
              'not landed: ${refused.words}, so nothing was committed'
              '${_whereOf(now, refused).isEmpty ? '' : ' · ${_whereOf(now, refused)}'}',
          tail: refused.tail,
        ));
      } else if (refused == null) {
        await _landEnded(now, failed);
      } else if (_isLine(now)) {
        // None of it merges, and each unit stays passed (S806).
        await _landEnded(now, (
          words:
              'not landed: ${refused.words}, so nothing was merged'
              '${refused.log == null ? '' : ' · its log ${refused.log}'}',
          tail: refused.lines,
        ));
      } else if (_groupsOf(_entriesOf(now)).length > 1) {
        await _split(now, refused);
      } else {
        await _givenBack(now, refused);
      }
      await _halfEnded(now);
      await _closeFailedCommit(now);
      return true;
    } on _Stopped {
      return false;
    } on _Forgotten {
      // Its row went as it ended, as a land by pull request taken out of
      // the queue while its pull request was read (S425).
      await _letGo(land, names);
      return true;
    } on Object catch (error) {
      if (_isForgotten(land)) {
        await _letGo(land, names);
        return true;
      }
      _log('the land of ${names.join(' ')} couldn\'t end: $error');
      return false;
    }
  }

  /// [entries] in the order they land (S227): the first ready first, as
  /// its unit passed or its commit was asked, each unit after the units
  /// among them it's built over ([_readyOrder]).
  List<LandEntry> _inOrder(List<LandEntry> entries) => _readyOrder(
    entries,
    readyAt: (entry) => entry.readyAt,
    unitOf: (entry) => entry.unit,
  );

  /// [items], each of the unit [unitOf] gives, none for your own commit's,
  /// in the order they land, as [_inOrder] lands a land's entries: the
  /// first ready by [readyAt] first, the order given between equals, each
  /// after the units among them it's built over; a land's units so before
  /// it has entries (S571).
  List<T> _readyOrder<T extends Object>(
    List<T> items, {
    required DateTime Function(T item) readyAt,
    required int? Function(T item) unitOf,
  }) {
    final ready = [...items.indexed]
      ..sort(
        (a, b) => switch (readyAt(a.$2).compareTo(readyAt(b.$2))) {
          0 => a.$1.compareTo(b.$1),
          final order => order,
        },
      );
    final ordered = <T>[];
    void place(T item) {
      if (ordered.any((each) => identical(each, item))) return;
      if (_units[unitOf(item)] case final unit?) {
        for (final over in _overChain(unit)) {
          for (final (_, base) in ready) {
            if (unitOf(base) == over.id) place(base);
          }
        }
      }
      ordered.add(item);
    }

    for (final (_, item) in ready) {
      place(item);
    }
    return ordered;
  }

  /// [entries]' groups (S361), which a split never parts, so none of them
  /// is checked apart from the others: each unit with the units among
  /// them it's built over ([_overChain]) and those built over it, by the
  /// base of its chain among them; your own commit a group of its own.
  /// Each keeps its entries' order, and they go by their first entries'.
  List<List<LandEntry>> _groupsOf(List<LandEntry> entries) {
    final groups = <int, List<LandEntry>>{};
    for (final (at, entry) in entries.indexed) {
      final chain = switch (_units[entry.unit]) {
        final unit? => [..._overChain(unit), unit],
        null => const <TeamUnit>[],
      };
      final base = [
        for (final unit in chain)
          if (entries.indexWhere((each) => each.unit == unit.id)
              case final found when found >= 0)
            found,
      ].firstOrNull;
      (groups[base ?? at] ??= []).add(entry);
    }
    return groups.values.toList();
  }

  /// Splits [land], whose check [failure] failed, into two lands of its
  /// entries' halves, the first half first, which take its place in the
  /// queue and are checked as they are, the lands called after it waiting
  /// till they ended (S227), each of whole groups ([_groupsOf], S361), its
  /// entries in their order: its row ends split in the same transaction
  /// as theirs are written, with its coordinator's wake, which names them
  /// and says what failed, its failing lines and where its log is (S240).
  /// What it made for its check stays till both its halves ended
  /// ([_halfEnded]).
  ///
  /// Throws [_Stopped] once the units close, and [_Forgotten] once its
  /// chat's delete began, or once its row went.
  Future<void> _split(UnitLand land, _CheckFails failure) async {
    if (_closed) throw const _Stopped();
    if (_isForgotten(land)) throw const _Forgotten();
    final names = _landNames(land);
    final entries = _entriesOf(land);
    final groups = _groupsOf(entries);
    final firsts = [
      for (final group in groups.take(groups.length ~/ 2)) ...group,
    ];
    bool inFirst(LandEntry entry) =>
        firsts.any((each) => identical(each, entry));
    final (first, second) = (
      [
        for (final entry in entries)
          if (inFirst(entry)) entry,
      ],
      [
        for (final entry in entries)
          if (!inFirst(entry)) entry,
      ],
    );
    UnitLand half(List<LandEntry> theirs, String which) => _withEntries(
      UnitLand(
        key: newKey(),
        coordinatorChatId: land.coordinatorChatId,
        units: const [],
        patches: const [],
        shas: const [],
        message: land.message,
        checks: const [],
        place: land.place,
        phase: LandPhase.queued,
        half: '${land.half ?? ''}$which',
        splitOf: land.splitOf ?? land.id,
        queuedAt: land.queuedAt,
        turn: land.turn,
        goesNext: land.goesNext,
        // Its own read again as its check starts (S280).
        parts: land.parts,
      ),
      theirs,
    );
    final halves = [half(first, '0'), half(second, '1')];
    final at = _now().toUtc();
    final ended = land.copyWith(
      phase: LandPhase.split,
      endedAt: at,
      words: 'split: ${failure.words}',
    );
    final where = _whereOf(land, failure);
    final wake = (
      chatId: land.coordinatorChatId,
      line:
          '${entries.any((entry) => entry.unit != null) ? 'unit ' : ''}'
          '${_entriesNamed(entries)} split: ${failure.words}'
          '${where.isEmpty ? '' : ' · $where'}'
          ' · its halves check in turn: '
          '${_entriesNamed(first)}, then ${_entriesNamed(second)}'
          '${failure.lines.isEmpty ? '' : '\n${failure.lines}'}',
      wakes: true,
    );
    final made = await withSession(
      (session) => session.db.transaction((transaction) async {
        if (await _writeByKey(session, ended, transaction: transaction) ==
            null) {
          return null;
        }
        return (
          halves: [
            for (final each in halves)
              await _indexedRow(
                session,
                await UnitLand.db.insertRow(
                  session,
                  each,
                  transaction: transaction,
                ),
                transaction: transaction,
              ),
          ],
          owed: [
            await _insertLine(
              session,
              _lineRow(ended, wake, at),
              transaction: transaction,
            ),
          ],
        );
      }),
    );
    if (made == null) throw const _Forgotten();
    _open.remove(land.key);
    _uncount(land.key);
    for (final each in made.halves) {
      _open[each.key] = each;
      _count(each);
    }
    _keep(made.owed);
    _log(
      'the check of ${names.join(' ')} failed: ${failure.words}; split into '
      '${wordList([for (final each in made.halves) _landNames(each).join(' ')])}',
    );
  }

  /// What split land [land]'s parent made for its check goes once [land],
  /// one of its halves, ended and so did its other half (S240): till then
  /// its log stays, for you to read as its halves check. What fails is
  /// logged, and left for the next start ([_isLeftover]).
  Future<void> _halfEnded(UnitLand land) async {
    final (which, root) = (land.half, land.splitOf);
    if (which == null || root == null) return;
    final over = which.substring(0, which.length - 1);
    try {
      final rows = await withSession(
        (session) => UnitLand.db.find(
          session,
          where: (t) => t.id.equals(root) | t.splitOf.equals(root),
        ),
      );
      final split = rows
          .where(
            (each) => over.isEmpty
                ? each.id == root
                : each.splitOf == root && each.half == over,
          )
          .firstOrNull;
      if (split == null ||
          split.phase != LandPhase.split ||
          !_halvesEnded(_rowOf(split), rows.map(_rowOf))) {
        return;
      }
      await _removeLand(split, _landNames(split));
    } on Object catch (error) {
      _log(
        'could not clear what the split of ${_landNames(land).join(' ')} '
        'made: $error',
      );
    }
  }

  /// Whether both halves of [split], a land whose check split, ended,
  /// among [rows], the lands of its first land's split: a half no row
  /// holds went with it.
  static bool _halvesEnded(_LandRow split, Iterable<_LandRow> rows) {
    final root = split.splitOf ?? split.id;
    final over = split.half ?? '';
    return rows.every(
      (each) =>
          each.splitOf != root ||
          each.half == null ||
          each.half!.length != over.length + 1 ||
          !each.half!.startsWith(over) ||
          each.endedAt != null,
    );
  }

  /// Ends [land], of one group of entries ([_groupsOf]), whose check
  /// [failure] failed, which commits nothing (S227): its unit goes back to
  /// its member with why, as findings do, the failing lines its findings,
  /// round on, its row ended in the same transaction, and its coordinator
  /// is woken; your own commit wakes you, its files staged still. Of units
  /// built one over another (S361), the first whose patch doesn't apply
  /// after those before it goes back so, alone, its wake naming the
  /// others, which stay passed, out of the queue, to land with its next
  /// round ([_outOfQueue]); for their check that failed, each goes back
  /// so, the first with the land's row and the failing lines' tail. Its
  /// worktree and its log stay till one of its units lands or is dropped
  /// ([_isCleared]). Each of its units keeps its place in its branch's
  /// queue for its next land (S443; [TeamUnit.landsBefore]): the lands
  /// before it in the queue's order ([_byPlace]), under way or not.
  Future<void> _givenBack(UnitLand land, _CheckFails failure) async {
    if (_closed) throw const _Stopped();
    if (_isForgotten(land)) throw const _Forgotten();
    final entries = _entriesOf(land);
    final before = [
      for (final each in _open.values.toList()..sort(_byPlace))
        if (each.key != land.key &&
            _sameBranch(each, land) &&
            _byPlace(each, land) < 0)
          each.key,
    ];
    final short = land.tip?.substring(0, 7);
    final where = _whereOf(land, failure);
    // The unit whose patch doesn't apply, of several, or that its own
    // words name (S373).
    final faulty = switch (failure.patch) {
      final patch? when entries.length > 1 =>
        entries.where((entry) => _appliedOf(entry) == patch).firstOrNull,
      _ => null,
    };
    // Its unit's words, and the land's.
    final (why, landWhy) = faulty == null || failure.itsOwn
        ? (failure.words, failure.words)
        : (
            'its patch doesn\'t apply',
            '${_entriesNamed([faulty])}\'s patch doesn\'t apply',
          );
    final words =
        'not landed: $landWhy, so nothing was committed'
        '${where.isEmpty ? '' : ' · $where'}';
    final ended = land.copyWith(
      phase: LandPhase.failed,
      endedAt: _now().toUtc(),
      words: words,
    );
    final entry = entries.first;
    final unit = _units[entry.unit];
    if (entries.length == 1 && (entry.unit == null || unit == null)) {
      final first = entry.message.split('\n').first;
      await _endedWith(ended, [
        (
          chatId: land.coordinatorChatId,
          line:
              'your commit "$first" $words · its files stay staged'
              '${failure.tail.isEmpty ? '' : '\n${failure.tail}'}',
          wakes: true,
        ),
      ]);
      return;
    }
    final back = faulty == null ? entries : [faulty];
    final going = [for (final each in back) ?_units[each.unit]];
    final stay = [
      for (final each in entries)
        if (!back.any((gone) => identical(gone, each))) each,
    ];
    final stays = stay.isEmpty
        ? ''
        : ' · ${_entriesNamed(stay)} stay${stay.length == 1 ? 's' : ''} '
              'passed, out of the queue: land '
              '${stay.length == 1 ? 'it' : 'them'} with '
              '${_entriesNamed(back)}\'s next round';
    await _locked(() async {
      for (final (at, gone) in going.indexed) {
        final current = _units[gone.id] ?? gone;
        final text = [
          'blocker: $why on ${land.place.branch}'
              '${short == null ? '' : ' at $short'}'
              '${where.isEmpty ? '' : ' · $where'}',
          if (failure.lines.isNotEmpty) failure.lines,
        ].join('\n');
        final saved = await _write(
          current.copyWith(
            status: UnitStatus.fixing,
            handedAt: _now().toUtc(),
            landFailed: words,
            landsBefore: before,
          ),
          steps: [_stepOf(UnitStepKind.findings, 'ruddr', text: text)],
          lines: [
            ?_findingsTo(current, 'ruddr', text),
            _wakeOf(
              current,
              'unit ${current.name} went back to ${current.member}, round '
              '${current.round}: $why'
              '${where.isEmpty ? '' : ' · $where'}'
              '${at > 0 ? '' : stays}'
              '${at > 0 || failure.tail.isEmpty ? '' : '\n${failure.tail}'}',
            ),
          ],
          // The land's row ends with the first, each of its units keeping
          // its words, their asks to be woken fired.
          landEnds: at > 0
              ? null
              : (
                  units: [for (final entry in entries) ?entry.unit],
                  words: words,
                  failed: true,
                ),
          land: at > 0 ? null : ended,
        );
        if (at == 0) {
          _open.remove(land.key);
          _uncount(land.key);
        }
        _changed(saved);
      }
      await _outOfQueue(
        [for (final each in stay) ?each.unit],
        'ruddr',
        landsBefore: before,
      );
    });
  }

  /// [land]'s failure when its patches don't apply, as [error] says; with
  /// what the tool that couldn't make a migration again printed kept as its
  /// log, as its check's output is, when one failed (L540).
  ///
  /// Throws [LandException] with git's words for a failure of git's own
  /// (S703): the land ends with nothing said of its patches, its units
  /// still passed.
  Future<_CheckFails> _unapplied(
    UnitLand land,
    ReviewWorktreeException error,
  ) async {
    if (error.patch == null) {
      throw LandException('its worktree can\'t be made: ${error.message}');
    }
    final output = error.output;
    final log = output == null ? null : _checkFiles(land).log;
    if (log != null) await File(log).writeAsString(output!, flush: true);
    return _CheckFails(
      land.patches.length > 1
          ? 'their patches don\'t apply'
          : 'its patch doesn\'t apply',
      tail: error.message,
      lines: error.message,
      log: log,
      patch: error.patch,
    );
  }

  /// What names the log kept of [error], that [unit]'s patch doesn't apply
  /// (L540; [UnitFiles.keepLog]), after its words: ` · its log <path>`,
  /// empty when no tool failed.
  Future<String> _logNamed(
    TeamUnit unit,
    ReviewWorktreeException? error,
  ) async {
    final output = error?.output;
    if (output == null) return '';
    final log = await files.keepLog(unit.coordinatorChatId, unit.name, output);
    return ' · its log $log';
  }

  /// Where [land]'s check that [failure] failed keeps what it left: its
  /// log, when it ran, and its worktree.
  static String _whereOf(UnitLand land, _CheckFails failure) => [
    ?failure.log == null ? null : 'its log ${failure.log}',
    ?land.worktree == null ? null : 'its worktree ${land.worktree}',
  ].join(' · ');

  /// Whether each unit [land] lands is still passed with the patch it was
  /// called with, as its commit needs.
  bool _stillPassed(UnitLand land) => _entriesOf(land).every(_landsAs);

  /// Writes [ended], a land's row, with [lines], owed on no unit's step, in
  /// one transaction, so they go once (S227): as a land of your own commit
  /// alone ends; it leaves the queue.
  ///
  /// Throws [_Stopped] once the units close, and [_Forgotten] once its
  /// chat's delete began.
  Future<void> _endedWith(UnitLand ended, List<_Line> lines) async {
    if (_closed) throw const _Stopped();
    if (_isForgotten(ended)) throw const _Forgotten();
    final at = _now().toUtc();
    final owed = await withSession(
      (session) => session.db.transaction((transaction) async {
        final row = await _writeByKey(session, ended, transaction: transaction);
        if (row == null) return const <UnitLine>[];
        return _insertLines(session, [
          for (final line in lines) _lineRow(ended, line, at),
        ], transaction: transaction);
      }),
    );
    _open.remove(ended.key);
    _uncount(ended.key);
    _keep(owed);
  }

  /// Inserts [lines], owed, each under a number no line had: what gives an
  /// agent its lines says which went in by it, past the end of a wake that
  /// another took the place of (S978; [given]).
  static Future<List<UnitLine>> _insertLines(
    Session session,
    List<UnitLine> lines, {
    Transaction? transaction,
  }) => NumberedRows.insert(
    session,
    lines,
    numbered: (line, id) => line.copyWith(id: id),
    transaction: transaction,
  );

  /// Inserts [line], as [_insertLines] does.
  static Future<UnitLine> _insertLine(
    Session session,
    UnitLine line, {
    Transaction? transaction,
  }) => NumberedRows.insertRow(
    session,
    line,
    numbered: (line, id) => line.copyWith(id: id),
    transaction: transaction,
  );

  /// [line]'s row, owed at [at] as [land] ends, on its first unit.
  UnitLine _lineRow(UnitLand land, _Line line, DateTime at) => UnitLine(
    chatId: line.chatId,
    unitId: _units[land.units.firstOrNull]?.id,
    at: at,
    line: line.line,
    wakes: line.wakes,
  );

  /// Whether [land]'s coordinator's chat was deleted (S164): the agents
  /// hold its row no more from its delete's start, before its units' rows
  /// go.
  bool _isForgotten(UnitLand land) => _chatForgotten(land.coordinatorChatId);

  /// [_isForgotten] for a land of coordinator chat [chatId].
  bool _chatForgotten(int chatId) =>
      agents.isLoaded && agents.chat(chatId) == null;

  /// Lets [land] go, its coordinator's chat deleted (S164): it writes
  /// nothing more, and what it did stands. It leaves the queue and its
  /// count first, by its key; then it's deleted with what it made
  /// ([_deleteLand]), as nothing runs in it by then; and the lands after it
  /// go on.
  Future<void> _letGo(UnitLand land, List<String> names) async {
    // As it last stood, its worktree named.
    final stood = _open.remove(land.key) ?? _stepping.remove(land.key) ?? land;
    _uncount(land.key);
    _log(
      'the land of ${names.join(' ')} in ${land.place.project} went with '
      '${_isForgotten(land) ? 'its coordinator\'s chat' : 'its row'}',
    );
    await _deleteLand(stood, names);
  }

  /// Deletes [land], of units [names], with what it made (S164), as
  /// [_deleteByKey] does.
  Future<void> _deleteLand(UnitLand land, List<String> names) => _deleteByKey(
    land.key,
    land.place.folder,
    names,
    marked: land.deletedAt != null,
  );

  /// Deletes the land of key [key], of units [names], whose worktree is in
  /// [folder]'s repository, with what it made (S164): its delete written
  /// first, unless [marked] says it is, then its worktree and every file of
  /// its key removed, then its row, so a stop between finishes it at the
  /// next start ([_deleteGone]). What fails is logged, and left for that
  /// start.
  Future<void> _deleteByKey(
    String key,
    String folder,
    List<String> names, {
    required bool marked,
  }) async {
    try {
      if (!marked) {
        final at = _now().toUtc();
        await withSession(
          (session) => session.db.transaction(
            (transaction) =>
                _markDeleted(session, [key], at, transaction: transaction),
          ),
        );
      }
      await worktrees.forgetLand(folder, key, names);
      // The row its key finds, never one that took its id, and its
      // entries in the index of what landed (S597).
      await withSession(
        (session) => session.db.transaction((transaction) async {
          final gone = await UnitLand.db.deleteWhere(
            session,
            where: (t) => t.key.equals(key),
            transaction: transaction,
          );
          if (gone.isEmpty) return;
          await LandEntryIndex.db.deleteWhere(
            session,
            where: (t) => t.landId.inSet({for (final row in gone) row.id!}),
            transaction: transaction,
          );
        }),
      );
    } on Object catch (error) {
      _log('could not delete land $key of ${names.join(' ')}: $error');
    }
  }

  /// Writes the delete of each land whose key [keys] holds, at [at], in
  /// [transaction], in one statement by their keys, a land deleted already
  /// keeping its own (S613; [_writeByKey]).
  static Future<void> _markDeleted(
    Session session,
    List<String> keys,
    DateTime at, {
    required Transaction transaction,
  }) async {
    if (keys.isEmpty) return;
    final t = UnitLand.t;
    await session.db.unsafeExecute(
      'UPDATE "${t.tableName}" SET ${_columnOf(t.deletedAt)} = @at '
      'WHERE ${_columnOf(t.key)} IN '
      '(${[for (var n = 0; n < keys.length; n++) '@key$n'].join(', ')}) '
      'AND ${_columnOf(t.deletedAt)} IS NULL',
      parameters: QueryParameters.named({
        'at': _parameterOf(t.deletedAt, at),
        for (final (n, key) in keys.indexed) 'key$n': key,
      }),
      transaction: transaction,
    );
  }

  /// The lands' rows, each as [_LandRow] holds it, in their ids' order
  /// (S613): those [where], an SQL condition on their columns whose values
  /// [parameters] binds, or all of them; only the columns it holds, none
  /// decoded whole.
  static Future<List<_LandRow>> _landRows(
    Session session, {
    String? where,
    Map<String, Object?> parameters = const {},
  }) async {
    final t = UnitLand.t;
    final rows = await session.db.unsafeQuery(
      'SELECT ${<Column<Object?>>[t.id, t.key, t.coordinatorChatId].map(_columnOf).join(', ')}, '
      'json_extract(${_columnOf(t.place)}, \'\$.folder\'), '
      '${<Column<Object?>>[t.units, t.phase, t.endedAt, t.splitOf, t.half].map(_columnOf).join(', ')}, '
      '${_columnOf(t.deletedAt)} IS NOT NULL '
      'FROM "${t.tableName}"${where == null ? '' : ' WHERE $where'} '
      'ORDER BY ${_columnOf(t.id)}',
      parameters: QueryParameters.named(parameters),
    );
    return [
      for (final [
            id as int,
            key as String,
            chatId as int,
            folder as String,
            units,
            phase as String,
            endedAt,
            splitOf as int?,
            half as String?,
            deleted as int,
          ]
          in rows)
        (
          id: id,
          key: key,
          coordinatorChatId: chatId,
          folder: folder,
          units: [
            for (final unit in _valueOf(t.units, units) as List) unit as int,
          ],
          phase: LandPhase.fromJson(phase),
          endedAt: _valueOf(t.endedAt, endedAt) as DateTime?,
          splitOf: splitOf,
          half: half,
          deleted: deleted != 0,
        ),
    ];
  }

  /// [land] as [_LandRow] holds it.
  static _LandRow _rowOf(UnitLand land) => (
    id: land.id!,
    key: land.key,
    coordinatorChatId: land.coordinatorChatId,
    folder: land.place.folder,
    units: land.units,
    phase: land.phase,
    endedAt: land.endedAt,
    splitOf: land.splitOf,
    half: land.half,
    deleted: land.deletedAt != null,
  );

  /// Deletes, as the units start, each land whose coordinator's chat was
  /// deleted, or whose delete was written (S164), with what it made
  /// ([_deleteLand]): one that ended, or whose delete was written, there
  /// and then; an open one whose runner may still run is its run's to let
  /// go, at its next write, once what runs for it ended. Then what Ruddr
  /// left in the repositories the teams use goes too, by the rule that
  /// takes it as they run ([_isLeftover], S177).
  Future<void> _deleteGone() async {
    // Out of the queue before anything is awaited, so no run reaches them.
    for (final land in [..._open.values, ..._stepping.values]) {
      if (land.deletedAt != null) {
        _open.remove(land.key);
        _stepping.remove(land.key);
      }
    }
    // The columns it reads alone, none decoded whole (S613).
    final List<_LandRow> rows;
    try {
      rows = await withSession(_landRows);
    } on Object catch (error) {
      _log('could not read the lands to delete: $error');
      return;
    }
    final kept = <String>{};
    for (final land in rows) {
      if (!land.deleted &&
          (!_chatForgotten(land.coordinatorChatId) ||
              _open.containsKey(land.key) ||
              _stepping.containsKey(land.key))) {
        kept.add(land.key);
        continue;
      }
      await _deleteByKey(
        land.key,
        land.folder,
        _unitNames(land.units),
        marked: land.deleted,
      );
    }
    final unitsIn = await _unitsByRepository();
    final repositories = {
      ...unitsIn.keys,
      for (final folder in {
        for (final land in rows) land.folder,
        ...await _landFolders(),
      })
        ?await worktrees.repositoryOf(folder),
    };
    final byKey = {for (final land in rows) land.key: land};
    for (final repository in repositories) {
      final units = unitsIn[repository] ?? const <TeamUnit>[];
      try {
        // A land called meanwhile keeps what it makes: the sweep's git
        // work and its worktree's are one at a time.
        await worktrees.sweep(
          repository,
          (name) => _isLeftover(name, kept, byKey, units),
        );
      } on Object catch (error) {
        _log('could not sweep the leftovers in $repository: $error');
      }
    }
  }

  /// Whether [name], in a repository's `.ruddr/`, is what Ruddr left there
  /// that nothing reads any more (S177), as the start finds it, [kept]
  /// holding the keys of the lands whose rows stay, [lands] their rows,
  /// and [units] the units of the teams working in that repository:
  ///
  /// - what a land made whose key no row holds, as it went with its row
  ///   (S164);
  /// - what an ended land made for its check, its after-land script's
  ///   left, once it landed, or once it failed and one of its units landed
  ///   or was dropped, as the land that lands it clears it
  ///   ([_landCleared]), or once it split and both its halves ended, as
  ///   the second to end clears it ([_halfEnded], S240);
  /// - what a land made before S164, named by its units, once each is
  ///   landed or dropped;
  /// - a unit's review worktree, once the units of its name there are
  ///   landed or dropped, as their land or drop takes it ([_markLanded],
  ///   [_clearOf]).
  ///
  /// A land open now keeps all it makes.
  bool _isLeftover(
    String name,
    Set<String> kept,
    Map<String, _LandRow> lands,
    List<TeamUnit> units,
  ) {
    if (ReviewWorktrees.landKeyOf(name) case final key?) {
      if (_open.containsKey(key) || _stepping.containsKey(key)) return false;
      final land = lands[key];
      if (land == null || !kept.contains(key)) return true;
      return !name.startsWith('after-') &&
          land.endedAt != null &&
          (land.phase == LandPhase.split
              ? _halvesEnded(land, lands.values)
              : _clearedAs(land.phase, land.units));
    }
    if (ReviewWorktrees.landUnitsOf(name) case final named?) {
      return named.every((unit) => _isOverByName(unit, units));
    }
    if (ReviewWorktrees.reviewUnitOf(name) case final unit?) {
      return _isOverByName(unit, units);
    }
    return false;
  }

  /// Whether what ended land [land] made for its check goes: it landed,
  /// or it failed and one of its units landed or was dropped since. A
  /// split's goes once both its halves ended ([_halvesEnded], S240).
  bool _isCleared(UnitLand land) => _clearedAs(land.phase, land.units);

  /// [_isCleared] for a land in [phase] of [units].
  bool _clearedAs(LandPhase phase, List<int> units) =>
      phase == LandPhase.landed ||
      (phase == LandPhase.failed &&
          units.any((id) => _units[id] != null && _isOver(_units[id]!)));

  /// Whether there are units named [name], in lower case, among [units],
  /// and each is landed or dropped.
  static bool _isOverByName(String name, List<TeamUnit> units) {
    final named = [
      for (final unit in units)
        if (unit.name.toLowerCase() == name) unit,
    ];
    return named.isNotEmpty && named.every(_isOver);
  }

  /// The teams' units by the repository their coordinator works in
  /// (S177), which holds their review worktrees and their lands'.
  Future<Map<String, List<TeamUnit>>> _unitsByRepository() async {
    await whole;
    final units = <String, List<TeamUnit>>{};
    final teams = <int, List<TeamUnit>>{};
    for (final unit in _units.values) {
      (teams[unit.coordinatorChatId] ??= []).add(unit);
    }
    for (final MapEntry(key: chatId, value: theirs) in teams.entries) {
      final coordinator = agents.chat(chatId);
      if (coordinator == null) continue;
      try {
        final folder = (await _placeOf(coordinator, checked: false)).folder;
        if (await worktrees.repositoryOf(folder) case final repository?) {
          (units[repository] ??= []).addAll(theirs);
        }
      } on Object catch (error) {
        _log('could not find where chat $chatId\'s team works: $error');
      }
    }
    return units;
  }

  /// The folders of the projects the team's settings land (S164), whose
  /// repositories hold what their lands make.
  Future<Set<String>> _landFolders() async {
    final names = settings.current.projects.keys.toSet();
    if (names.isEmpty) return const {};
    final projects = await withSession(
      (session) => Project.db.find(session, where: (t) => t.name.inSet(names)),
    );
    return {for (final project in projects) project.folder};
  }

  /// Writes [land]'s row as it is now (S164), unless the units closed or
  /// its coordinator's chat was deleted, and keeps it: the row its key
  /// finds, in the same transaction ([_writeByKey]).
  ///
  /// Throws [_Stopped] once the units close, and [_Forgotten] once its
  /// chat's delete began, or once its row went.
  Future<UnitLand> _saveLand(UnitLand land) async {
    if (_closed) throw const _Stopped();
    if (_isForgotten(land)) throw const _Forgotten();
    final saved = await withSession(
      (session) => session.db.transaction(
        (transaction) => _writeByKey(session, land, transaction: transaction),
      ),
    );
    if (saved == null) throw const _Forgotten();
    if (_open.containsKey(saved.key)) _open[saved.key] = saved;
    _landChanges.remove(saved.key)?.complete();
    if (_stepping.containsKey(saved.key)) _stepping[saved.key] = saved;
    if (_closed) throw const _Stopped();
    return saved;
  }

  /// Writes [land] into the row its key finds, in [transaction] (S164): a
  /// land is known by its key alone, so a row that took its old id after
  /// its delete is never written. One statement by its key, [columns] of
  /// it or all of it, each value bound as Serverpod's own updates bind it
  /// ([_parameterOf], S613), never written into the statement's text, so a
  /// NUL in a land's message or words is kept as any other character; only
  /// its id given back: no read before it, and no row decoded while the
  /// transaction holds the database's writer (S599). Serverpod's
  /// `updateWhere` gives back no id with `noReturn`, and reads the ids,
  /// then decodes the rows, without. Returns [land] as written, with that
  /// id; null when no row holds its key: the land was deleted.
  static Future<UnitLand?> _writeByKey(
    Session session,
    UnitLand land, {
    required Transaction transaction,
    ColumnSelections<UnitLandTable>? columns,
  }) async {
    final t = UnitLand.t;
    final values = land.toJsonForDatabase() as Map<String, dynamic>;
    final written = [
      for (final column in columns?.call(t) ?? t.managedColumns)
        if (column.columnName != t.id.columnName) column,
    ];
    final found = await session.db.unsafeQuery(
      'UPDATE "${t.tableName}" '
      'SET ${[for (final (at, column) in written.indexed) '${_columnOf(column)} = ${_slotOf(column, 'v$at')}'].join(', ')} '
      'WHERE ${_columnOf(t.key)} = @key '
      'RETURNING ${_columnOf(t.id)}',
      parameters: QueryParameters.named({
        for (final (at, column) in written.indexed)
          'v$at': _parameterOf(column, values[column.columnName]),
        'key': land.key,
      }),
      transaction: transaction,
    );
    if (found.isEmpty) return null;
    final row = land.copyWith(id: found.first.first as int);
    // Its entries in the index of what landed, as [land] holds them, once
    // the write takes any (S597).
    if (columns == null || _indexedIn(columns(UnitLand.t))) {
      await _indexed(session, row, transaction: transaction);
    }
    return row;
  }

  /// Moves each of [shifted], lands that wait, one turn later than it
  /// stands ([_turnOf]), in one statement by their keys, in [transaction]
  /// (S599): as a move, or a land queued where its units' last one stood,
  /// makes room before them ([_landPlaceAfter]). Serverpod's updates set a
  /// value given for each row, so the turn each row holds, one later, is
  /// SQL's.
  static Future<void> _shiftTurns(
    Session session,
    List<UnitLand> shifted, {
    required Transaction transaction,
  }) async {
    if (shifted.isEmpty) return;
    final t = UnitLand.t;
    final turn = _columnOf(t.turn);
    await session.db.unsafeExecute(
      'UPDATE "${t.tableName}" SET $turn = '
      'COALESCE($turn, ${_columnOf(t.splitOf)}, ${_columnOf(t.id)}) + 1 '
      'WHERE ${_columnOf(t.key)} IN '
      '(${[for (var at = 0; at < shifted.length; at++) '@key$at'].join(', ')})',
      parameters: QueryParameters.named({
        for (final (at, each) in shifted.indexed) 'key$at': each.key,
      }),
      transaction: transaction,
    );
  }

  /// Whether [columns] write what the index of the lands' entries keeps
  /// of a land ([_indexOf]).
  static bool _indexedIn(List<Column> columns) {
    final t = UnitLand.t;
    final kept = {t.entries, t.units, t.patches, t.commit};
    return columns.any(kept.contains);
  }

  /// [land]'s entries as the index of what landed keeps them (S597;
  /// [LandEntryIndex]): each entry, by its place, with the patch its land
  /// made again, and its commit once its land's own is written, as a land
  /// still committing its entries has landed none of them; for a land from
  /// before S227, which has none, each of its units with its patch, the
  /// land's commit theirs.
  static List<LandEntryIndex> _indexOf(UnitLand land) => switch (land.entries) {
    final entries? => [
      for (final (at, entry) in entries.indexed)
        LandEntryIndex(
          landId: land.id!,
          entry: at,
          unit: entry.unit,
          patch: entry.patch,
          commit: land.commit == null ? null : entry.commit,
          remade: entry.remade,
        ),
    ],
    null => [
      for (final (at, unit) in land.units.indexed)
        LandEntryIndex(
          landId: land.id!,
          unit: unit,
          patch: at < land.patches.length ? land.patches[at] : '',
          commit: land.commit,
        ),
    ],
  };

  /// [land], a row just written, once its entries are in the index of what
  /// landed ([_indexed]).
  static Future<UnitLand> _indexedRow(
    Session session,
    UnitLand land, {
    required Transaction transaction,
  }) async {
    await _indexed(session, land, transaction: transaction);
    return land;
  }

  /// [column]'s name, quoted, as SQL names it.
  static String _columnOf(Column<Object?> column) => column.quoted;

  /// Where [column]'s value, bound as [name], goes in a statement, as
  /// Serverpod's own update writes it (S613): a structured column's as
  /// SQLite's binary JSON, any other's as it's bound.
  static String _slotOf(Column<Object?> column, String name) =>
      column.held('@$name');

  /// [value], [column]'s as a row's `toJsonForDatabase` gives it, as
  /// Serverpod's own update binds it (S613): its encoder's parameter.
  static Object? _parameterOf(Column<Object?> column, Object? value) =>
      column.bound(value);

  /// [value], [column]'s as the database gives it, as Serverpod reads it
  /// into a row (S613): a date's, a list's.
  static Object? _valueOf(Column<Object?> column, Object? value) =>
      column.read(value);

  /// Keeps the turns of [shifted], written by [_shiftTurns], in the open
  /// lands still holding them.
  void _shifted(List<UnitLand> shifted) {
    for (final each in shifted) {
      if (_open[each.key] case final open?) {
        _open[each.key] = open.copyWith(turn: each.turn);
      }
    }
  }

  /// Keeps [land]'s entries in the index of what landed, in [transaction]
  /// ([_indexOf]): its rows there written again, a few for a land's
  /// entries, so nothing of its row before is read.
  static Future<void> _indexed(
    Session session,
    UnitLand land, {
    required Transaction transaction,
  }) async {
    final now = _indexOf(land);
    await LandEntryIndex.db.deleteWhere(
      session,
      where: (t) => t.landId.equals(land.id!),
      transaction: transaction,
    );
    if (now.isEmpty) return;
    await LandEntryIndex.db.insert(session, now, transaction: transaction);
  }

  /// The units whose last step asks or blocks ([_asking]), as the start
  /// reads them: in SQL, so no step's words are read or decoded for it
  /// (S723; 23 MB of 17,976 steps, for a list of a few ids).
  static final _askingLast =
      'SELECT s."unitId" FROM "unit_step" s INDEXED BY "unit_step_kind_idx" '
      "WHERE s.\"kind\" IN ('${UnitStepKind.asked.name}', "
      "'${UnitStepKind.blocked.name}') AND s.\"id\" = "
      '(SELECT max("id") FROM "unit_step" WHERE "unitId" = s."unitId")';

  /// The ids of the lines that told a member idle, of the steps that parked a
  /// unit, of the lands not ended and of those with after-steps
  /// begun, as the start finds each (S730). Each names its index: by what it
  /// knows of a table, SQLite reads the whole of it for these few, a land's
  /// row at tens of KB, which a start after the PC's own waits on the disk
  /// for.
  static const _idleLines =
      'SELECT "id" FROM "unit_line" INDEXED BY "unit_line_idle_idx" '
      'WHERE "idleChatId" IS NOT NULL';

  static final _parkedSteps =
      'SELECT "id" FROM "unit_step" INDEXED BY "unit_step_kind_idx" '
      "WHERE \"kind\" = '${UnitStepKind.parked.name}'";

  /// Each landed unit and what its landed step says, the later after the
  /// earlier ([_landedAs]).
  static final _landedSteps =
      'SELECT "unitId", "text" FROM "unit_step" '
      'INDEXED BY "unit_step_kind_idx" '
      "WHERE \"kind\" = '${UnitStepKind.landed.name}' "
      'AND "text" IS NOT NULL ORDER BY "id"';

  static final _openLands =
      'SELECT "id" FROM "unit_land" INDEXED BY "unit_land_phase_idx" '
      "WHERE \"phase\" IN ('${LandPhase.queued.name}', "
      "'${LandPhase.checking.name}', '${LandPhase.committing.name}')";

  static const _steppingLands =
      'SELECT "id" FROM "unit_land" INDEXED BY "unit_land_steps_idx" '
      'WHERE "stepsRun" IS NOT NULL';

  /// The ids [sql] finds, for a read of those rows alone.
  static Future<Set<int>> _idsBy(
    Session session,
    String sql, {
    Transaction? transaction,
  }) async => {
    for (final row in await session.db.unsafeQuery(
      sql,
      transaction: transaction,
    ))
      row.first! as int,
  };

  /// The lands whose entries in the index of what landed a server from
  /// before it left behind (S597; S730), as the indexes alone tell: a land
  /// with none, one landed with an entry that has no commit yet, and one
  /// deleted whose entries stand. Every write since takes both at once
  /// ([_indexed]), so there's none after a server's own stop.
  static final _leftBehind =
      'SELECT "id" FROM "unit_land" INDEXED BY "unit_land_phase_idx" '
      'WHERE "id" NOT IN (SELECT "landId" FROM "land_entry_index") '
      'UNION SELECT "landId" FROM "land_entry_index" '
      'WHERE "commit" IS NULL AND "landId" IN '
      '(SELECT "id" FROM "unit_land" INDEXED BY "unit_land_phase_idx" '
      "WHERE \"phase\" = '${LandPhase.landed.name}') "
      'UNION SELECT * FROM (SELECT "landId" FROM "land_entry_index" EXCEPT '
      'SELECT "id" FROM "unit_land" INDEXED BY "unit_land_phase_idx")';

  /// Makes the entries of the lands [_leftBehind] again from their rows, as
  /// the units start, and no other land's.
  static Future<void> _mendIndex(
    Session session, {
    required Transaction transaction,
  }) async {
    final left = await _idsBy(session, _leftBehind, transaction: transaction);
    if (left.isEmpty) return;
    final lands = QueryParameters.positional([
      jsonEncode([...left]),
    ]);
    for (final statement in _indexAgain) {
      await session.db.unsafeExecute(
        statement,
        parameters: lands,
        transaction: transaction,
      );
    }
  }

  /// The entries of the lands \$1 lists, made again from their rows (S597;
  /// S730): in SQL, where the rows are, so none of them is decoded here
  /// (0.06 s for 2,184 entries, as at the first start after its migration,
  /// which finds none). Each entry of a land, its place among them, its
  /// commit once its land's is written ([_indexOf]); each unit of a land
  /// from before S227, with its patch, its commit the land's.
  static const _indexAgain = [
    'DELETE FROM "land_entry_index" '
        'WHERE "landId" IN (SELECT "value" FROM json_each(\$1))',
    'INSERT INTO "land_entry_index" '
        '("landId", "entry", "unit", "patch", "commit", "remade") '
        'SELECT l."id", e."key", json_extract(e."value", \'\$.unit\'), '
        'json_extract(e."value", \'\$.patch\'), '
        'CASE WHEN l."commit" IS NULL THEN NULL '
        'ELSE json_extract(e."value", \'\$.commit\') END, '
        'json_extract(e."value", \'\$.remade\') '
        'FROM "unit_land" l, json_each(l."entries") e '
        'WHERE l."entries" IS NOT NULL '
        'AND l."id" IN (SELECT "value" FROM json_each(\$1)) '
        'ORDER BY l."id", e."key"',
    'INSERT INTO "land_entry_index" '
        '("landId", "entry", "unit", "patch", "commit", "remade") '
        'SELECT l."id", NULL, u."value", coalesce(p."value", \'\'), '
        'l."commit", NULL '
        'FROM "unit_land" l, json_each(l."units") u '
        'LEFT JOIN json_each(l."patches") p ON p."key" = u."key" '
        'WHERE l."entries" IS NULL '
        'AND l."id" IN (SELECT "value" FROM json_each(\$1)) '
        'ORDER BY l."id", u."key"',
  ];

  /// [waited], unless the units close first.
  ///
  /// Throws [_Stopped] once they close.
  Future<T> _unlessClosed<T>(Future<T> waited) async {
    const stopped = _Stopped();
    final first = await Future.any<Object?>([
      waited,
      _closing.future.then((_) => stopped),
    ]);
    if (identical(first, stopped)) throw stopped;
    return first as T;
  }

  /// Where [land]'s check keeps its log, and what its runner keeps
  /// (S164): beside its worktree, named by its key, the command's output
  /// its log, each of its steps' guards' words among it (S537), or on
  /// another machine, whose log comes back apart from what reached it
  /// (S281), what its runner said.
  ({String log, LandFiles run}) _checkFiles(UnitLand land) {
    final worktree = land.worktree!;
    final log = '$worktree.log';
    final apart = _checkerOf(land).host != null;
    return (
      log: log,
      run: (
        lock: '$worktree.lock',
        status: '$worktree.exit',
        output: apart ? '$worktree.out' : log,
      ),
    );
  }

  /// Where [land]'s after-land script's runner keeps its lock, its status
  /// and its log for its commit [at], beside its worktree, named by its
  /// key: `after-land-<key>.log` for its first, as before S227, and
  /// `after-land-<key>.2.log` on for those after it.
  LandFiles _afterFiles(UnitLand land, int at) =>
      _filesBeside(land, at == 0 ? '' : '.${at + 1}');

  /// Where [land]'s after-step [step], a part's, keeps its lock, its
  /// status and its log (S227), named by its key and its part:
  /// `after-land-<key>.server.log`.
  LandFiles _stepFiles(UnitLand land, LandPart step) =>
      _filesBeside(land, '.${step.name}');

  /// The files of [land]'s after-land runs beside its worktree, named
  /// `after-land-<key><named>`.
  static LandFiles _filesBeside(UnitLand land, String named) {
    final worktree = land.worktree!;
    final folder = worktree.substring(0, worktree.lastIndexOf('/'));
    final name = '$folder/after-land-${land.key}$named';
    return (lock: '$name.lock', status: '$name.exit', output: '$name.log');
  }

  /// [land]'s branch's tip, which its check is made on, read outside the
  /// units' lock, then, within it, what its check takes as of that read
  /// (S599): the lands it's checked over, and whether it tries itself on
  /// that tip, from the one a land's commit moved it from (S456). A read
  /// that a land's commits on that branch may have moved it before or
  /// after, under way then or started since, is made again once they
  /// ended, as when its tip was read within the lock that held them.
  ///
  /// Throws [LandException] for a branch gone.
  Future<({String tip, List<UnitLand> over, bool tries, String? since})>
  _tipRead(UnitLand land) async {
    final place = land.place;
    while (true) {
      final moves = _movesStarted;
      final tip =
          await landing.tipOf(place.folder, place.branch) ??
          (throw LandException(
            '${place.folder} has no branch ${place.branch} now',
          ));
      final read = await _locked(() async {
        if (_movesStarted != moves || _branchMoveOf(land) != null) {
          return null;
        }
        _unread.remove(land.key);
        return (
          tip: tip,
          over: _overNow(land),
          tries: _triesItself.containsKey(land.key),
          since: _triesItself.remove(land.key),
        );
      });
      if (read != null) return read;
      await _branchMoveOf(land);
    }
  }

  /// What's done once the commits under way now on [land]'s branch ended
  /// (S599; [_branchMoves]); null for none.
  Future<void>? _branchMoveOf(UnitLand land) => [
    for (final (land: moving, :ended) in _branchMoves.values)
      if (_sameBranch(moving, land)) ended.future,
  ].firstOrNull;

  /// [land] checked on [checker] (S280): queued, it's made in its worktree
  /// at its branch's tip, the two written before the worktree is made,
  /// with its checker and the lands it's checked over (S456;
  /// [UnitLand.checksOver]), so a delete that comes meanwhile finds it:
  /// the tip and those lands read together within the units' lock, which
  /// a commit moves its branch in, those on their branch, or under way no
  /// more, left out ([_overNow]). A runner a check before it left running
  /// ends first. Their patches apply first, in their order, then its own,
  /// each as it stands, else three-way, as its entries keep, which a check
  /// that fails names (S298); the tree theirs leave is the one its own are
  /// read on ([UnitLand.checkedOn]), never the whole tree: its checks
  /// chosen by what its own patches touch there ([_checksOf], S227), the
  /// parts they touch written, and the pinned tests its own change read
  /// there ([_refusePinned]). One that passed before checks again those it
  /// went back with, and what changed under it since the tree its last
  /// check was on ([_chosenAfter]). A status a check before it left goes,
  /// and its check starts there, each of its steps under its part's guard
  /// words, else its checker's, else its project's (S281; S537), capped at
  /// its checker's cores, its checker's test
  /// jobs handed on ([_checkEnvironment]), or, for a checker on another
  /// machine, there, its base and patch shipped, which holds the lands
  /// it's checked over ([Landing.startOn]); then its check's outcome,
  /// waited for while its runner runs, after a restart too. Returns it
  /// committing, when its check first passed kept; queued at the queue's
  /// front for a check that didn't run to its end on another machine
  /// ([_wentAway]), or one that starts again, as a land it was checked over
  /// left (S456; [_startsAgain]); queued, unchecked, for patches that apply
  /// on the tip but not over the lands it's checked over, which it waits
  /// for in the queue ([_waitsOver]).
  ///
  /// A check that fails over lands that haven't passed yet waits for them,
  /// off the checkers (S456; the coordinator's answer to S456's question;
  /// [_failsOverWait]): it fails once each of them passed, as its failure
  /// is its own then, and starts again once one of them left.
  ///
  /// Throws [_CheckFails] for a check that failed, or patches that don't
  /// apply on the tip now; [_LandEnds] for a check that was lost, or that its
  /// coordinator stopped (S905).
  Future<UnitLand> _landChecked(
    UnitLand land,
    List<String> names,
    LandChecker checker,
  ) async {
    final place = land.place;
    if (land.phase == LandPhase.queued) {
      // What its last check, passed, was on, for what changed under it.
      final last = land.checkedOn ?? land.tip;
      final ({String path, GitHome home}) placed;
      try {
        placed = await worktrees.landPathOf(place.folder, land.key);
      } on ReviewWorktreeException catch (error) {
        throw LandException(error.message);
      }
      final (:tip, :over, :tries, :since) = await _tipRead(land);
      // Taken before a land's commit moved its branch, it's tried on the
      // new tip as S443 tries the lands that wait there.
      if (tries) await _triedItself(land, names, tip: tip, since: since);
      land = await _saveLand(
        land.copyWith(
          tip: tip,
          worktree: placed.path,
          checker: checker.name,
          checksOver: [for (final each in over) each.key],
        ),
      );
      // One a stop between a stop and its way back left running (S456).
      await _unlessClosed(landing.stop(_checkFiles(land).run));
      final ahead = [for (final each in over) ...each.patches];
      final String worktree;
      final String base;
      final String head;
      final List<String> trees;
      try {
        final prepared = await worktrees.prepareLand(
          place.folder,
          placed.path,
          names,
          tip,
          [...ahead, ...land.patches],
          home: placed.home,
          generators: _generatorsOf(place.project),
        );
        worktree = prepared.path;
        base = ahead.isEmpty ? tip : prepared.trees[ahead.length - 1];
        // The lands it's checked over, committed on no branch as its
        // worktree's HEAD, so its check finds its own patches alone staged
        // against HEAD, as on the bare tip (S456).
        head = ahead.isEmpty
            ? tip
            : await landing.committedOver(worktree, base, tip);
        trees = prepared.trees.sublist(ahead.length);
        land = _appliedThreeWay(land, [
          for (final patch in prepared.threeWay)
            if (land.patches.contains(patch)) patch,
        ]);
        land = await _keptRemade(
          land,
          names,
          worktree,
          base,
          trees,
          prepared.remade.sublist(ahead.length),
        );
      } on ReviewWorktreeException catch (error) {
        if (error.patch != null &&
            over.isNotEmpty &&
            await worktrees.conflictOf(
                  place.folder,
                  land.patches,
                  at: tip,
                  what: ReviewWorktrees.landOf(names),
                  migrations: MigrationRemake.sort,
                  generators: _generatorsOf(place.project),
                ) ==
                null) {
          return _waitsOverThem(land, names, over);
        }
        throw await _unapplied(land, error);
      }
      if (_restarts.remove(land.key)) return _startsAgain(land);
      // The tests each changes as it lands (S373; checks.md, check 5), read
      // over the lands ahead: a refusal over lands that haven't passed yet,
      // whose pin one of them may add, waits for them as a failing check
      // does (S456; [_failsOverWait]).
      try {
        await _refusePinned(land, worktree, base, trees);
      } on _CheckFails {
        if (_overUnpassed(land).isNotEmpty) {
          await _failsOverWait(land, names);
          if (_restarts.remove(land.key)) return _startsAgain(land);
        }
        rethrow;
      }
      final staged = await landing.stagedFrom(worktree, base);
      // Before S227, its checks as it was called; once checked, those it
      // checks again (S280), and what changed under it (S456), their
      // steps chosen by both (S469).
      final again = land.committingAt == null
          ? null
          : _bothChosen(
              _chosenOf(land),
              last == null ? _noneChosen : await _chosenAfter(land, last, base),
            );
      final checks = again == null
          ? land.checks.isNotEmpty
                ? land.checks
                : _checksOf(place, staged, land.key)
          : _checksOf(
              place,
              staged,
              land.key,
              only: again.parts,
              project: again.project,
            );
      // Its check's status is this check's alone, never one before it.
      await _deleteIfThere(_checkFiles(land).run.status);
      land = await _saveLand(
        land.copyWith(
          phase: LandPhase.checking,
          checkingAt: _now().toUtc(),
          worktree: worktree,
          checks: checks,
          parts: _partsTouched(_partPaths(place), staged),
          checkedOn: base,
          againParts: again?.parts?.toList(),
          againProject: again?.project,
        ),
      );
      if (land.checks.isNotEmpty) {
        final (:log, :run) = _checkFiles(land);
        final command = _commandOf(land.checks);
        // Why a check before it left its host, or was stopped for this
        // machine's room, for this one's alone.
        await _deleteIfThere(_awayFile(land));
        await _deleteIfThere(_roomFile(land));
        if (checker.host case final host?) {
          await landing.startOn(
            host,
            worktree: worktree,
            tip: head,
            command: command,
            prepare: checker.prepare,
            environment: _checkEnvironment(checker, place),
            ship: '$worktree.ship',
            log: log,
            away: _awayFile(land),
            files: run,
          );
        } else {
          await _startHere(worktree, command, run, {
            ..._checkEnvironment(
              checker,
              place,
              checkout: await _checkoutOf(place),
            ),
            landRoomVariable: _roomFile(land),
          });
        }
        // One a land it's over left as it started (S456; [_overLeft]).
        if (_restarts.contains(land.key)) {
          await _unlessClosed(landing.stop(run));
        }
      }
    }
    if (land.phase != LandPhase.checking) return land;
    if (land.checks.isNotEmpty) {
      final (:log, :run) = _checkFiles(land);
      final (:ran, :stopped) = await _checkEnded(
        land,
        here: checker.host == null,
      );
      if (stopped) throw _checkStopped(land);
      if (_restarts.remove(land.key)) return _startsAgain(land);
      if (await _awayWords(land) case final words?) {
        return _wentAway(land, names, checker, words);
      }
      if (await _roomWords(land) case final words?) {
        return _wentAway(land, names, checker, words);
      }
      if (ran == null) {
        throw _LandEnds(
          'not landed: its check was lost in a restart, so nothing was '
          'committed · its log $log · its worktree ${land.worktree}',
        );
      }
      // Its steps, as its log says them (S469).
      final steps = LandStepsRan.read(await _logText(log), land.key);
      land = await _withFlakes(land, names, steps, log);
      if (ran.exit != 0) {
        final failure = await _checkFailure(land, steps, ran, log, run);
        if (_overUnpassed(land).isNotEmpty) {
          await _failsOverWait(land, names);
        }
        // One a land it's over left as its log was read checks again: its
        // failure may be that land's (S510).
        if (_restarts.remove(land.key)) return _startsAgain(land);
        throw failure;
      }
    } else if (_restarts.remove(land.key)) {
      return _startsAgain(land);
    }
    return _saveLand(
      land.copyWith(
        phase: LandPhase.committing,
        committingAt: land.committingAt ?? _now().toUtc(),
      ),
    );
  }

  /// Why [land]'s check here, its [steps] as its [log] says them, failed, as
  /// [ran] says it ended, its runner's files [run]: what gives its unit back,
  /// with its tests that failed, their first run and their rerun.
  Future<_CheckFails> _checkFailure(
    UnitLand land,
    LandStepsRan steps,
    LandRun ran,
    String log,
    LandFiles run,
  ) async {
    final rerun = steps.rerunOfFailed;
    final lines = await _failingLines(
      log,
      run,
      land.key,
      logged: rerun?.output.toString(),
    );
    return _CheckFails(
      '${_failedWords(land.place, steps, ran.exit)}'
      '${_threeWayWords(land)}',
      tail: withoutStepLines(ran.tail, land.key),
      lines: rerun == null
          ? lines
          : [
              'its first run:',
              for (final test in rerun.failing)
                switch (rerun.failureOf(test)) {
                  '' => '${test.file} ${test.name}'.trim(),
                  final failure => failure,
                },
              'its rerun:',
              lines,
            ].join('\n'),
      log: log,
    );
  }

  /// The lands [land], taken, is checked over as it's made ready (S456):
  /// those it was taken over ([_overFor]) that it may still be
  /// ([_mayBeUnder]), none on its branch or moving it. Within the units'
  /// lock, with its branch's tip read.
  List<UnitLand> _overNow(UnitLand land) => [
    for (final key in land.checksOver ?? const <String>[])
      if (_open[key] case final over? when _mayBeUnder(over)) over,
  ];

  /// Tries [land], which a checker took before a land's commit moved its
  /// branch from [since] to [tip] (S456; [_triesItself]), as S443 tries
  /// the lands that wait there ([_triedOn]): one whose patches don't apply
  /// on [tip] fails as S443's try says, the commits that changed its files
  /// named ([_stoppedApplying]), unchecked. One that applies, or isn't
  /// one S443 tries, a split's half or a land that checks again, or of
  /// several groups of entries, goes on to its check, as does one that
  /// can't be tried, which is logged.
  Future<void> _triedItself(
    UnitLand land,
    List<String> names, {
    required String tip,
    required String? since,
  }) async {
    if (land.half != null ||
        (land.rechecks ?? 0) > 0 ||
        _groupsOf(_entriesOf(land)).length != 1) {
      return;
    }
    final failure = await _stoppedOn(land, names, tip: tip, since: since);
    if (failure == null) return;
    // The tip it doesn't apply on, as a check's land names it.
    await _saveLand(land.copyWith(tip: tip));
    throw failure;
  }

  /// [land], whose patches apply on its branch's tip but not over [over],
  /// the lands under way ahead of it, back to the queue as it was before a
  /// checker took it, unchecked, its worktree gone, to wait for them (S456;
  /// the coordinator's answer to S456's question; [_waitsOver]), so its
  /// try on their tip, once one lands, says what it would at its turn.
  Future<UnitLand> _waitsOverThem(
    UnitLand land,
    List<String> names,
    List<UnitLand> over,
  ) async {
    _waitsFor[land.key] = (
      keys: {for (final each in over) each.key},
      tip: land.tip,
    );
    _log(
      'the land of ${names.join(' ')} waits in the queue, unchecked: '
      '${land.patches.length > 1 ? 'their patches apply' : 'its patch applies'} '
      'on ${land.place.branch} but not over '
      '${wordList([for (final each in over) ..._landNames(each)])}, under '
      'way ahead of it',
    );
    try {
      await worktrees.removeLand(land.place.folder, land.key, names);
    } on ReviewWorktreeException catch (error) {
      throw LandException(error.message);
    }
    UnitLand waits(UnitLand now) => now.copyWith(
      checksOver: const [],
      tip: null,
      worktree: null,
      checker: null,
    );
    return land.pullRequest == null
        ? _saveLand(waits(land))
        : _pullSaved(land, waits);
  }

  /// [land], whose check stopped as a land it was checked over left (S456;
  /// [_overLeft]), back to the queue's front once its stop ended, to start
  /// again over the lands under way then: one never passed with its checks
  /// chosen again, one that passed with those it went back with.
  Future<UnitLand> _startsAgain(UnitLand land) async {
    if (_stops.remove(land.key) case final stop?) await _unlessClosed(stop);
    final passed = land.committingAt != null;
    return _saveLand(
      land.copyWith(
        phase: LandPhase.queued,
        goesNext: passed ? land.goesNext : true,
        checks: passed ? land.checks : const [],
      ),
    );
  }

  /// Waits, off the checkers, while the lands [land] was checked over
  /// haven't all passed, its check failed (S456; [_failureWaits]): till
  /// they have, or one of them left.
  ///
  /// Throws [_Stopped] once the units close.
  Future<void> _failsOverWait(UnitLand land, List<String> names) async {
    final waits = Completer<void>();
    await _locked(() async {
      _failing[land.key] = waits;
      _taken[land.key] = _failsOver;
      _log(
        'the check of ${names.join(' ')} failed over '
        '${wordList([for (final each in _overUnpassed(land)) ..._landNames(each)])}, '
        'whose checks haven\'t passed yet: its failure waits for them',
      );
      _dispatched();
    });
    await _unlessClosed(waits.future);
  }

  /// What [land] checks again for what changed from [from] to [to], trees
  /// or commits of its repository (S456; S469; [_chosenFor]).
  ///
  /// Throws [LandException] with git's words.
  Future<_Chosen> _chosenAfter(UnitLand land, String from, String to) async =>
      from == to
      ? _noneChosen
      : _chosenFor(land, await landing.changed(land.place.folder, from, to));

  /// What [land] checks again once [changed] changed under it (S280;
  /// S456; S469): its project's check, for any change, as it checks the
  /// whole tree, and each of its parts that touches one of them, or reads
  /// one that does ([_rechecked]).
  static _Chosen _chosenFor(UnitLand land, List<String> changed) => (
    project:
        (land.place.check?.trim().isNotEmpty ?? false) && changed.isNotEmpty,
    parts: _rechecked(
      land,
      _partsTouched(_partPaths(land.place), changed).toSet(),
    ),
  );

  /// Whether a check of [parts], parts of [land]'s project by their
  /// names, holds no part that checks, with a check or tests of its own,
  /// in a project whose settings list its checkers ([_poolOf]) and some of
  /// whose parts check (S489, the coordinator's answer to its second
  /// question; S469): its project's check alone, the pre-check before its
  /// parts', or none, which its commit runs ([_rebased]), off the
  /// checkers. In a project whose parts check none, its own check is the
  /// whole check, and a checker takes it, as it does a team's that names
  /// its own check, its whole check whatever its patches touch (S582;
  /// [LandPlace.teamCheck]), its first check, its check again once its
  /// branch moved under it, and once a land it was checked over left; in
  /// one that lists no checkers, its one checker keeps the queue's order
  /// (S311), a land that touches no part going next, after the check
  /// under way.
  bool _choosesNoPart(UnitLand land, Set<String> parts) {
    if (_poolOf(land).isEmpty) return false;
    if (land.place.teamCheck ?? false) return false;
    final checking = {
      for (final part in land.place.parts ?? const <LandPart>[])
        if (_partChecks(part)) part.name,
    };
    return checking.isNotEmpty && !parts.any(checking.contains);
  }

  /// Whether [land], waiting in the queue, is checked in its commit, no
  /// checker taking it (S489; [_choosesNoPart]): a land whose first check
  /// holds the parts it touches ([_partsOf]), or one back to check again
  /// with the parts it keeps ([_chosenOf]), those it touches for each
  /// (S469), holding none that checks, as a land of docs alone, or the
  /// version's commit after an install, its check its project's, never
  /// its team's own (S582; [_choosesNoPart]). One called with checks of
  /// its own, from before S227, keeps them, on a checker.
  bool _checksInCommit(UnitLand land) => land.committingAt == null
      ? land.checks.isEmpty && _choosesNoPart(land, _partsOf(land).toSet())
      : _choosesNoPart(land, _chosenOf(land).parts ?? _partsOf(land).toSet());

  /// Whether [land]'s check is its commit's to run, and hasn't passed till
  /// its commit runs it (S489): no checker's, as a land handed to the
  /// commits' run, never checked ([_handedToCommit]), one kept to commit
  /// as a land it was checked over left ([_checksAgainWithout]), or one
  /// whose commit checks it now ([_checkedInCommit]). The tree a land kept
  /// so was checked on stays, so its commit checks what moved since, its
  /// parts too ([_rebased]). One by pull request is GitHub's to check
  /// (S425).
  static bool _checksInItsCommit(UnitLand land) =>
      land.pullRequest == null && land.checker == null;

  /// Hands the land [key] names, waiting in the queue, to the commits'
  /// run, as one that waits to commit, no checker taking it (S489;
  /// [_checksInCommit]): its commit runs its project's check
  /// ([_rebased]), in its turn, and it hasn't passed till that check does
  /// ([_checksInItsCommit]). One taken meanwhile, or gone, is left.
  /// Within the units' lock.
  Future<void> _handedToCommit(String key) => _locked(() async {
    final land = _open[key];
    if (land == null ||
        land.phase != LandPhase.queued ||
        _taken[key] != _toCommitNow) {
      return;
    }
    // Its commit applies its patches on the tip it reads, as a try would.
    _triesItself.remove(key);
    try {
      await _saveLand(
        land.copyWith(
          phase: LandPhase.committing,
          checker: null,
          // A tree it never passed on, as a check stopped left it, isn't
          // one it was checked on ([_startsAgain], [_waitsOverThem]).
          checkedOn: land.committingAt == null ? null : land.checkedOn,
        ),
      );
    } on Object {
      _taken.remove(key);
      rethrow;
    }
    _log(
      'the land of ${_landNames(land).join(' ')} takes no checker: its '
      'check holds no part\'s, so its commit checks its project\'s check',
    );
    _dispatched();
  });

  /// What [land]'s check again checks as it went back (S469; S456): its
  /// parts and its project's check as [UnitLand.againParts] and
  /// [UnitLand.againProject] keep them; all of them for a land from before
  /// S469.
  static _Chosen _chosenOf(UnitLand land) =>
      (project: land.againProject ?? true, parts: land.againParts?.toSet());

  /// What [one] and [other] check, together (S456; S469): every part, when
  /// either checks every part.
  static _Chosen _bothChosen(_Chosen one, _Chosen other) => (
    project: one.project || other.project,
    parts: switch ((one.parts, other.parts)) {
      (final a?, final b?) => {...a, ...b},
      _ => null,
    },
  );

  /// Whether [chosen] checks nothing again (S469).
  static bool _choosesNone(_Chosen chosen) =>
      !chosen.project && (chosen.parts?.isEmpty ?? false);

  /// [land] with its entries whose patches are among [threeWay] marked as
  /// applied three-way on its tip, the rest unmarked (S298); one from
  /// before S227, of no entries, as it is.
  static UnitLand _appliedThreeWay(UnitLand land, List<String> threeWay) =>
      switch (land.entries) {
        null => land,
        final entries => land.copyWith(
          entries: [
            for (final entry in entries)
              entry.copyWith(
                threeWay: threeWay.contains(_appliedOf(entry)) ? true : null,
              ),
          ],
        ),
      };

  /// What a failed check of [land] says of its patches that applied
  /// three-way on its tip (S298), so you know what it checked: `, its
  /// patch applied three-way`, or of several entries, `, S81 applied
  /// three-way`; nothing for none.
  String _threeWayWords(UnitLand land) {
    final entries = _entriesOf(land);
    final merged = [
      for (final entry in entries)
        if (entry.threeWay ?? false) entry,
    ];
    if (merged.isEmpty) return '';
    if (entries.length == 1) return ', its patch applied three-way';
    return ', ${_entriesNamed(merged)} applied three-way';
  }

  /// Where [land]'s check on another machine writes why it didn't run to
  /// its end there (S281; [remoteRun]): beside its worktree, named by its
  /// key, so it goes with the land's other files.
  static String _awayFile(UnitLand land) => '${land.worktree}.away';

  /// Why [land]'s check on another machine didn't run to its end there
  /// (S281), as its away file says; null for one that did, or ran here.
  static Future<String?> _awayWords(UnitLand land) async {
    try {
      return (await File(_awayFile(land)).readAsString()).trim();
    } on FileSystemException {
      return null;
    }
  }

  /// The file the guards of [land]'s check here say a stop for this
  /// machine's room in (L483; [landRoomVariable]).
  static String _roomFile(UnitLand land) => '${land.worktree}.room';

  /// The file [land]'s check here writes what it ran in, as its last act
  /// (S885; [landRecordAt]).
  static String _recordFile(UnitLand land) => '${land.worktree}.ran';

  /// Which check [land]'s here is, as its record names it (S885): by the head
  /// of its pull request that it checks, and when it started, or [startedAt],
  /// so an earlier one of the same head never stands for it.
  static String _recordOf(UnitLand land, {DateTime? startedAt}) {
    final pr = land.pullRequest!;
    return '${pr.head} ${(startedAt ?? pr.startedAt)?.millisecondsSinceEpoch}';
  }

  /// Why the guard of a step of [land]'s check here stopped it for this
  /// machine's room, its memory, the disk or the drive (L483), as its room
  /// file says; null for one it didn't stop so.
  static Future<String?> _roomWords(UnitLand land) async {
    try {
      final words = (await File(_roomFile(land)).readAsString()).trim();
      return words.isEmpty ? null : words;
    } on FileSystemException {
      return null;
    }
  }

  /// [land], whose check on [checker] didn't run to its end for the reason
  /// [words] gives, back to the queue's front (S281; SPEC §19, Checkers, a
  /// pool): it goes next, its checks the same, never failing or splitting
  /// its units. One on another machine checks on a checker here while its
  /// pool has one (S438; [UnitLand.checksHere]), as a check its host's
  /// guard stopped never fails its unit, and [checker]'s host takes no land
  /// till it's asked again; one here its guard stopped for this machine's
  /// room (L483; [_roomWords]) checks again on any, its guard waiting for
  /// room before it starts it.
  Future<UnitLand> _wentAway(
    UnitLand land,
    List<String> names,
    LandChecker checker,
    String words,
  ) async {
    if (checker.host != null) {
      _heardFrom(checker, _askKey(_poolOf(land), checker), (
        answer: HostAnswer.dropped,
        words: words,
        misfit: null,
      ));
    }
    _log(
      checker.host == null
          ? 'the land of ${names.join(' ')} goes back to the queue\'s front: '
                'its guard on ${checker.name} stopped its check for this '
                'machine\'s room: $words'
          : 'the land of ${names.join(' ')} goes back to the queue\'s front: '
                'its check on ${checker.name} didn\'t end there: $words',
    );
    return _saveLand(
      land.copyWith(
        phase: LandPhase.queued,
        goesNext: true,
        checksHere: checker.host != null || (land.checksHere ?? false),
      ),
    );
  }

  /// [checks] run as one, each in a subshell of its own, the next only
  /// once the one before passed (S227).
  static String _commandOf(List<String> checks) =>
      [for (final each in checks) '(\n$each\n)'].join(' && ');

  /// Starts [command], a land's checks ([_commandOf]), here, in [worktree],
  /// its runner's files [run], its output the check's log, with
  /// [environment] beside the server's (S164; S280). Each of its steps runs
  /// under its own guard ([landStepsScript]; S537), never the check whole.
  Future<void> _startHere(
    String worktree,
    String command,
    LandFiles run,
    Map<String, String> environment,
  ) => landing.start(
    worktree,
    command,
    const [],
    run,
    environment: environment,
    stops: true,
  );

  /// What [checker]'s checks at [place] run with beside the server's
  /// environment (S280; SPEC §19, Checkers, a pool): its cores as
  /// `MAX_CPUS`, the guard's cap, and its test jobs as `RUDDR_TEST_JOBS`,
  /// which the settings' checks read, each when it names it; and the guard
  /// words of their steps whose part names none, its own, else its
  /// project's, empty for none, so none the server was started with counts
  /// (S281; S537; [_guardEnvironment]). Here, its [checkout], its
  /// project's own, runs their guard ([guardFrom]; L481); on its host, its
  /// folder there does.
  static Map<String, String> _checkEnvironment(
    LandChecker checker,
    LandPlace place, {
    String? checkout,
  }) => {
    if (checker.cores case final cores?) 'MAX_CPUS': '$cores',
    if (checker.jobs case final jobs?) 'RUDDR_TEST_JOBS': '$jobs',
    ..._guardEnvironment(
      checkout == null
          ? checker.guard ?? place.guard
          : guardFrom(checker.guard ?? place.guard, checkout),
    ),
  };

  /// [place]'s project's own checkout, by its real path, whose guard its
  /// checks here run (L481; [guardFrom]): the project's folder, whichever
  /// worktree its team lands in; null for a land of no project.
  Future<String?> _checkoutOf(LandPlace place) async {
    final name = place.project;
    if (name == null) return null;
    final project = await withSession(
      (session) => Project.db.findFirstRow(
        session,
        where: (t) => t.name.equals(name),
      ),
    );
    return project == null ? null : Repositories.realPath(project.folder);
  }

  /// A check's script's guard words, [guard], for its steps whose part
  /// names none (S537; landGuardVariable): the script keeps its parts'
  /// alone, as a land keeps it from one checker to the next.
  static Map<String, String> _guardEnvironment(String? guard) => {
    landGuardVariable: guard ?? '',
  };

  /// [place]'s parts, each its name and its paths (S280).
  static List<({String name, List<String> paths})> _partPaths(
    LandPlace place,
  ) => [
    for (final part in place.parts ?? const <LandPart>[])
      (name: part.name, paths: part.paths),
  ];

  /// [land], checked, on its branch's tip now, before its commits (S280;
  /// the coordinator's default in SPEC §19, Checkers, a pool, and its
  /// answer to S280's first round; S456): as it stands, when its branch
  /// didn't move from the tree its check was on ([UnitLand.checkedOn]),
  /// which no land was checked under, or its commits started. Else what
  /// the branch holds now that that tree doesn't is what moved under it,
  /// so the commits of the lands it was checked over never count. When
  /// that touches one of its parts, or one they read ([_rechecked]), it
  /// goes back to the queue, before the lands that wait, to check those
  /// parts, and its project's check, on the new tip, and null; so does
  /// any change at all in a project whose parts check none, as its
  /// project's check is its whole check, or that lists no checkers, whose
  /// one checker keeps the queue's order, and in a team that names its own
  /// check, its whole check (S582; [_choosesNoPart]). Else its
  /// own patches applied on the new tip,
  /// which its commits go on, written once they apply, so a start between
  /// applies them again; for any change, its project's check runs on them
  /// first, there, off the checkers, as it checks the whole tree (S489;
  /// [_checkedInCommit]). One whose check is its commit's to run
  /// ([_checksInItsCommit]), as one no checker took, its check holding no
  /// part's ([_checksInCommit]), runs its project's check so on its own
  /// patches alone, its tip and its worktree written as they're made.
  ///
  /// Throws [_CheckFails] for patches that don't apply on the new tip, or
  /// a check that fails there, so the land goes back as a check that fails
  /// does; [LandException] for a branch gone.
  Future<UnitLand?> _rebased(UnitLand land, List<String> names) async {
    if (_commitsStarted(land)) return land;
    final place = land.place;
    final now =
        await landing.tipOf(place.folder, place.branch) ??
        (throw LandException(
          '${place.folder} has no branch ${place.branch} now',
        ));
    final own = place.check?.trim().isNotEmpty ?? false;
    // Its first check its commit's ([_handedToCommit]), or its check again
    // ([_checksAgainWithout], [_checkedInCommit]): it hasn't passed yet.
    final unchecked = land.checkedOn == null && _checksInItsCommit(land);
    final again = !unchecked && _checksInItsCommit(land);
    final tip = land.tip ?? now;
    // Its worktree holds the patches it was checked over, its tree then no
    // commit's: it's made again on the new tip with its own alone (S456).
    final checked = land.checkedOn ?? tip;
    if (!unchecked && !again && now == tip && checked == tip) return land;
    final changed = checked == now
        ? const <String>[]
        : await landing.changed(place.folder, checked, now);
    final chosen = unchecked
        ? (project: own, parts: <String>{})
        : again
        ? _bothChosen(
            (project: own, parts: <String>{}),
            _chosenFor(land, changed),
          )
        : _chosenFor(land, changed);
    if (!_choosesNone(chosen) &&
        !_choosesNoPart(land, chosen.parts ?? _partsOf(land).toSet())) {
      await _saveLand(
        land.copyWith(
          phase: LandPhase.queued,
          checks: const [],
          againParts: chosen.parts?.toList(),
          againProject: chosen.project,
          rechecks: (land.rechecks ?? 0) + 1,
        ),
      );
      _log(
        'the land of ${names.join(' ')} checks '
        '${wordList([if (chosen.project) 'its project\'s check', ...?chosen.parts])} '
        'again: ${place.branch} moved since its check, from '
        '${tip.substring(0, 7)} to ${now.substring(0, 7)}',
      );
      return null;
    }
    var at = land;
    GitHome? home;
    // One never checked, or whose worktree went as it waited
    // ([_waitsOverThem]), has its worktree made here.
    final placing = unchecked || land.worktree == null;
    if (placing) {
      final ({String path, GitHome home}) placed;
      try {
        placed = await worktrees.landPathOf(place.folder, land.key);
      } on ReviewWorktreeException catch (error) {
        throw LandException(error.message);
      }
      home = placed.home;
      at = await _saveLand(land.copyWith(tip: now, worktree: placed.path));
    }
    final ({
      String path,
      List<String> threeWay,
      List<String> trees,
      List<RemadePatch?> remade,
    })
    prepared;
    try {
      // In the worktree its row names: as it was made, for one under way
      // as S538 renamed lands' worktrees.
      prepared = await worktrees.prepareLand(
        place.folder,
        at.worktree!,
        names,
        now,
        land.patches,
        home: home,
        generators: _generatorsOf(place.project),
      );
    } on ReviewWorktreeException catch (error) {
      throw await _unapplied(await _saveLand(at.copyWith(tip: now)), error);
    }
    // What was made again on the new tip, as another landed since its check,
    // is a tree its check never saw: it checks again (S496; S759).
    if (RemadePatch.wereMade(prepared.remade) case final madeAgain?) {
      final kept = await _keptRemade(
        land.copyWith(tip: now),
        names,
        prepared.path,
        now,
        prepared.trees,
        prepared.remade,
      );
      await _saveLand(
        kept.copyWith(
          phase: LandPhase.queued,
          rechecks: (land.rechecks ?? 0) + 1,
        ),
      );
      _log(
        'the land of ${names.join(' ')} checks again: ${place.branch} moved '
        'since its check, from ${tip.substring(0, 7)} to '
        '${now.substring(0, 7)}, and $madeAgain',
      );
      return null;
    }
    if (placing) {
      at = _appliedThreeWay(at, [
        for (final patch in prepared.threeWay)
          if (land.patches.contains(patch)) patch,
      ]);
    }
    try {
      // The tests each changes as it lands on the new tip, where a pin may
      // have landed since its check (S373; checks.md, check 5).
      await _refusePinned(at, prepared.path, now, prepared.trees);
      if (chosen.project) {
        at = await _checkedInCommit(
          at,
          names,
          _checksOf(place, const [], land.key, only: const {}),
        );
      }
    } on _CheckFails {
      await _saveLand(at.copyWith(tip: now));
      rethrow;
    }
    return _saveLand(
      at.copyWith(
        tip: now,
        checkedOn: now,
        committingAt: at.committingAt ?? _now().toUtc(),
      ),
    );
  }

  /// Runs [checks], [land]'s project's check alone, in its commit (S489;
  /// L420's map; [_rebased]): here, off the checkers, in the worktree its
  /// commits go on, its own patches applied on its branch's tip, under its
  /// project's guard, with its log and its runner's files a check's
  /// ([_checkFiles]). Its guard starts it at once, `GUARD_WAIT` 0, whatever
  /// room the guard's other runs set aside, as it holds every commit's
  /// turn (S582, the coordinator's second rule). One a stop left running
  /// is stopped first, and a start runs it again. One its guard stopped
  /// for this machine's room runs again there, in place, its guard waiting
  /// for room before it starts it, each stop logged, never failing or
  /// splitting its units (L483; [_roomWords]): its land holds its branch's
  /// turn, where it would go back to. Returns [land] as it was written,
  /// with [checks] and the check's start.
  ///
  /// Throws [_CheckFails] once it fails; [_LandEnds] for one whose end was
  /// lost, or that its coordinator stopped (S905); [_Stopped] once the units
  /// close.
  Future<UnitLand> _checkedInCommit(
    UnitLand land,
    List<String> names,
    List<String> checks,
  ) async {
    final (:log, :run) = _checkFiles(land);
    await _unlessClosed(landing.stop(run));
    var at = land;
    var again = false;
    while (true) {
      // Its check's status is this check's alone, never one before it, and
      // so is a stop for room.
      await _deleteIfThere(run.status);
      await _deleteIfThere(_roomFile(at));
      at = await _saveLand(
        at.copyWith(
          checks: checks,
          checkingAt: _now().toUtc(),
          // It hasn't passed till this check does ([_checksInItsCommit]).
          checker: null,
        ),
      );
      if (!again) {
        _log(
          'the land of ${names.join(' ')} checks its project\'s check in '
          'its commit, off the checkers: its check holds no part\'s',
        );
      }
      await _startHere(at.worktree!, _commandOf(checks), run, {
        ..._guardEnvironment(
          switch (await _checkoutOf(at.place)) {
            final checkout? => guardFrom(at.place.guard, checkout),
            null => at.place.guard,
          },
        ),
        landRoomVariable: _roomFile(at),
        // At once, but once stopped for this machine's room (L483).
        if (!again) 'GUARD_WAIT': '0',
      });
      final (:ran, :stopped) = await _checkEnded(at);
      if (stopped) throw _checkStopped(at);
      if (ran == null) {
        throw _LandEnds(
          'not landed: its check was lost in a restart, so nothing was '
          'committed · its log $log · its worktree ${at.worktree}',
        );
      }
      if (await _roomWords(at) case final words?) {
        _log(
          'the land of ${names.join(' ')} checks its project\'s check again '
          'in its commit: its guard stopped it for this machine\'s room: '
          '$words',
        );
        again = true;
        continue;
      }
      if (ran.exit == 0) return at;
      // Its step, as its log says it (S469).
      final steps = LandStepsRan.read(await _logText(log), at.key);
      throw _CheckFails(
        '${_failedWords(at.place, steps, ran.exit)}${_threeWayWords(at)}',
        tail: withoutStepLines(ran.tail, at.key),
        lines: await _failingLines(log, run, at.key),
        log: log,
      );
    }
  }

  // A land by pull request's (S425; lands.md, A unit's way to projects).

  /// What takes each land by pull request at its turn, as [_taken] names
  /// its checker: GitHub, whose CI stands for its check, one at a time on
  /// each branch.
  static const _onGitHub = 'on GitHub';

  /// How often each land's pull request whose CI runs is read (S425;
  /// lands.md): about once a minute.
  static const pullReadEvery = Duration(minutes: 1);

  /// How long a pull request's CI may take to start once its head was
  /// pushed before its coordinator is woken, once (S425).
  static const pullStartWait = Duration(minutes: 10);

  /// The lands whose pull requests are opened or read now, by their keys
  /// (S425): one at a time for each.
  final _pullsRead = <String>{};

  /// What reads the lands' pull requests whose CI runs next (S425).
  Timer? _pullTimer;

  /// What each land's last read of its pull request that failed said, by
  /// its key (S425): logged once, read again in a minute.
  final _pullTrouble = <String, String>{};

  /// The lands by pull request whose merge was asked and couldn't be read
  /// since, by their keys (S425): each holds the commits' run, as its
  /// branch may have moved on GitHub, till the next minute reads it again
  /// ([_readPulls]). And those whose merge GitHub refused (S885;
  /// [_mergeRefused]), asked again then, which hold their branch alone.
  final _mergeUnread = <String>{};

  /// The lands by pull request whose CI failed over lands whose own hasn't
  /// passed yet, by their keys (S670): each is read again each minute, till
  /// those passed, its failure its own then, or one left ([_pullChecked]).
  /// None is made over it meanwhile ([_overFor]), and it holds no place
  /// among those that run at once ([_pullsToMake]).
  final _pullsFailing = <String>{};

  /// Starts the turn of each land by pull request whose CI passed, the
  /// first in the queue's order among those that wait ([_byTurn]), on each
  /// branch where none of them is under way (S425; lands.md: the oldest
  /// green merges first, and Ruddr rebases only the one whose turn it
  /// is), but for one that runs its CI again at its turn, which its merge
  /// wouldn't have run once more (S620; [_pullRunsAgain]): two that share
  /// no part, either way, are under way side by side, each merging at its
  /// turn. One made over others waits till each of them landed (S670;
  /// [_overOpen]). [open] are the open lands in that order. Within the
  /// units' lock.
  ///
  /// One whose CI is read now, as a minute's reads go together, holds the
  /// lands after it on its branch till its read ends: it may be green.
  ///
  /// None goes while a line of units is open on its branch ([_waitsForLine];
  /// S806).
  void _pullTurns(List<UnitLand> open) {
    final read = <UnitLand>[];
    for (final land in open) {
      if (land.pullRequest == null || _waits(land) == 0) continue;
      if (_pullsRead.contains(land.key)) {
        read.add(land);
        continue;
      }
      if (land.pullRequest!.greenAt == null ||
          _waitsForLine(land) ||
          _overOpen(land) != null ||
          (land.checksOver?.any(_left.containsKey) ?? false) ||
          read.any((other) => _sameBranch(other, land)) ||
          // One whose CI runs again at its turn waits for a line itself.
          !_isLine(land) &&
              _open.values.any(
                (other) =>
                    other.pullRequest != null &&
                    _taken.containsKey(other.key) &&
                    _sameBranch(other, land) &&
                    !(other.phase == LandPhase.checking &&
                        !_pullRunsAgain(other, _partsOf(land).toSet())),
              )) {
        continue;
      }
      _taken[land.key] = _onGitHub;
      _run(() => _pullTurn(land));
    }
  }

  /// [first]'s turn (S425): it goes to the commits' run, passed when its
  /// CI first passed, as a land checked when its check did ([_byPassed]).
  /// One that can't be written stops the lands ([_stuck]).
  Future<void> _pullTurn(UnitLand first) async {
    var ran = false;
    try {
      ran = await _landStage(first, (land, names) async {
        await _saveLand(
          land.copyWith(
            phase: LandPhase.committing,
            // Under way from its turn, as the state shows it (S367).
            checkingAt: _now().toUtc(),
            committingAt: land.pullRequest!.greenAt,
          ),
        );
        return true;
      });
    } finally {
      if (!ran) {
        _taken.remove(first.key);
        _stuck = true;
      }
      await _dispatch();
    }
  }

  /// Whether [land]'s pull request is still to make, to push or to open
  /// (S425; S670): its commit, its push and its pull request are written one
  /// after another, so a stop between any two goes on from there.
  static bool _isToMake(UnitLand land) => switch (land.pullRequest) {
    final pr? =>
      (land.phase == LandPhase.queued || land.phase == LandPhase.checking) &&
          (pr.head == null || pr.pushedAt == null || pr.number == null),
    null => false,
  };

  /// The lands whose pull requests are made now, in the queue's order, each
  /// with the lands it's made over ([_overFor]), as it's taken (S670;
  /// lands.md): on each branch, as many as run their CI at once
  /// ([ProjectLand.prsAtOnce]), those opening among them, the rest queued
  /// behind them. One opened before, made again as one under it left, keeps
  /// its place and goes at once, as does one whose commit a stop left to
  /// push. One waits till each under it was pushed, its patch as it lands
  /// then, while it waits for lands it doesn't apply over ([_waitsOver]),
  /// and while another merges on its branch, on whose merge it's made then
  /// ([_mergesOn]; S687). While a line of units is open there, none goes on,
  /// its commit made or not ([_waitsForLine]; S806). Within the units' lock.
  List<UnitLand> _pullsToMake() {
    bool runs(UnitLand land) =>
        !_pullsFailing.contains(land.key) &&
        !_waitsFor.containsKey(land.key) &&
        (_runsCi(land) ||
            _isToMake(land) &&
                (_pullsRead.contains(land.key) ||
                    land.pullRequest!.number != null));
    // One left by a land under it is made again itself.
    bool pushed(UnitLand land) =>
        land.pullRequest!.pushedAt != null &&
        !(land.checksOver?.any(_left.containsKey) ?? false);
    final made = <UnitLand>[];
    for (final land in _open.values.toList()..sort(_byPlace)) {
      if (!_isToMake(land) ||
          _isForgotten(land) ||
          _pullsRead.contains(land.key) ||
          _waitsForLine(land)) {
        continue;
      }
      if (land.pullRequest!.head == null) {
        if (_waitsOver(land) || _mergesOn(land)) continue;
        final over = _overFor(land);
        if (!over.every(pushed)) continue;
        final atOnce =
            settings.current.projects[land.place.project]?.prsAtOnce ??
            prsAtOnceUnlessNamed;
        if (land.pullRequest!.number == null &&
            _open.values
                    .where((each) => _sameBranch(each, land) && runs(each))
                    .length >=
                atOnce) {
          continue;
        }
        _open[land.key] = land.copyWith(
          checksOver: [for (final each in over) each.key],
        );
      } else if (_isLine(land) && _mergesOn(land)) {
        // What merges there comes here first, and then the line has moved.
        continue;
      }
      _pullsRead.add(land.key);
      made.add(_open[land.key]!);
    }
    return made;
  }

  /// Makes each land's pull request whose place came ([_pullsToMake]), and
  /// arms the next read of those whose CI runs ([_isRead]), unless armed
  /// (S425). Within the units' lock.
  void _readPulls() {
    if (_closed || _stuck) return;
    for (final land in _pullsToMake()) {
      _run(() => _pullRead(land.key));
    }
    if (_pullTimer != null ||
        (!_open.values.any(_isRead) && _mergeUnread.isEmpty)) {
      return;
    }
    _pullTimer = _timer(pullReadEvery, () {
      _pullTimer = null;
      // Counted from its fire, so [lands] waits for the reads it starts.
      _run(
        () => _locked(() async {
          if (_closed || _stuck) return;
          for (final land in _open.values.where(_isRead)) {
            if (_pullsRead.add(land.key)) _run(() => _pullRead(land.key));
          }
          _mergeUnread.retainAll(_open.keys);
          if (_mergeUnread.isNotEmpty) {
            _mergeUnread.clear();
            _runCommits();
          }
          _readPulls();
        }),
      );
    });
  }

  /// Whether [land]'s pull request is open with its CI running (S425): as
  /// it waits its turn, or as it runs again at its turn.
  static bool _runsCi(UnitLand land) => switch (land.pullRequest) {
    final pr? =>
      !_isToMake(land) &&
          pr.greenAt == null &&
          (land.phase == LandPhase.queued || land.phase == LandPhase.checking),
    null => false,
  };

  /// Whether [land]'s pull request is read each minute (S425): its CI runs on
  /// GitHub, or its check here ended, its result still to tell GitHub (S885).
  static bool _isRead(UnitLand land) =>
      _runsCi(land) && (!_isHere(land) || land.pullRequest!.endedAt != null);

  /// Whether the head of [land]'s pull request, open on GitHub, is still to
  /// check here (S885): no checker has it, though one had, as [startedAt]
  /// says, when the server stopped. None while it's read, sent back or made
  /// again.
  bool _isToCheckHere(UnitLand land) =>
      _isHere(land) &&
      _runsCi(land) &&
      land.pullRequest!.endedAt == null &&
      !_pullChecks.containsKey(land.key) &&
      !_pullsRead.contains(land.key) &&
      !_isForgotten(land) &&
      !(land.checksOver?.any(_left.containsKey) ?? false);

  /// Has [checker], free, check the head of [land]'s pull request (S885;
  /// [_headChecked]). Within the units' lock.
  void _checksHead(UnitLand land, String checker) {
    final check = _PullCheck(_poolOf(land), checker);
    _pullChecks[land.key] = check;
    _run(() => _headRun(land.key, check));
  }

  /// Checks the head of the pull request of the land whose key is [key], as
  /// [check] (S885; [_headChecked]), to its end. Its checker takes the next
  /// then, while GitHub is told what it came to ([_pullTold]), however slow
  /// it is to answer.
  Future<void> _headRun(String key, _PullCheck check) async {
    try {
      if (_open[key] case final first?) {
        final ran = await _landStage(first, (land, names) async {
          await _headChecked(land, names, check);
          return true;
        });
        if (!ran) _stuck = true;
      }
    } finally {
      final tells = await _locked(() async {
        _pullChecks.remove(key);
        check.ended.complete();
        return !_closed &&
            _open[key]?.pullRequest?.endedAt != null &&
            _pullsRead.add(key);
      });
      if (tells) _run(() => _pullRead(key));
      await _dispatch();
    }
  }

  /// [land]'s head, its pull request's on GitHub, checked on [check]'s checker
  /// (S885; lands.md): what stands there, never its patches applied again,
  /// laid in its worktree over the commit under it, or a line's over the tip
  /// it was laid on; its project's check and those of the parts it touches,
  /// or each part's for a line of units, as a land with no pull request runs
  /// them ([_checksOf], [_startHere]), whole each time, as GitHub is told of
  /// that commit alone. Its start is written before it runs, and its end once
  /// it did, so the server, started again, waits for the one under way. One
  /// written as started that neither runs nor left an end, as the server
  /// stopped before it ran, or the PC with it, starts from its beginning.
  ///
  /// One stopped, as its land is made again, sent back or taken out, writes
  /// nothing more ([_pullRunCancelled]). One its guard stopped for this
  /// machine's room (L483) waits for a checker again.
  ///
  /// Throws [_LandEnds] for a check that was lost, or that its coordinator
  /// stopped (S905); [LandException] for a worktree that can't be made.
  Future<void> _headChecked(
    UnitLand land,
    List<String> names,
    _PullCheck check,
  ) async {
    final place = land.place;
    final head = land.pullRequest!.head!;
    // Written only while that head is its pull request's.
    Future<UnitLand> saved(UnitLand Function(UnitLand now) change) =>
        _pullSaved(
          land,
          (now) => now.pullRequest!.head == head
              ? change(now)
              : throw const _Ended(),
        );
    if (land.pullRequest!.startedAt != null && land.checks.isNotEmpty) {
      final (:ran, :stopped) = await _checkEnded(land);
      if (stopped) throw _checkStopped(land);
      if (ran == null && check.stop == null) {
        _log(
          'the check here of ${_namesOrCommit(land)} starts again: the server '
          'stopped before it ended, and it left no end',
        );
        land = await saved(
          (now) => now.copyWith(
            pullRequest: now.pullRequest!.copyWith(startedAt: null),
          ),
        );
      }
    }
    if (land.pullRequest!.startedAt == null) {
      final base =
          (_isLine(land) ? null : await landing.parentOf(place.folder, head)) ??
          land.tip!;
      final String worktree;
      try {
        final placed = await worktrees.landPathOf(place.folder, land.key);
        land = land.copyWith(worktree: placed.path, checker: check.checker);
        // One a stop left running there.
        await _unlessClosed(landing.stop(_checkFiles(land).run));
        worktree = (await worktrees.prepareLand(
          place.folder,
          placed.path,
          names,
          base,
          const [],
          home: placed.home,
        )).path;
      } on ReviewWorktreeException catch (error) {
        throw LandException(error.message);
      }
      await landing.laidAs(worktree, head);
      final startedAt = _now().toUtc();
      final checks = _checksOf(
        place,
        await landing.stagedFrom(worktree, base),
        land.key,
        every: _isLine(land),
        record: (
          path: _recordFile(land),
          of: _recordOf(land, startedAt: startedAt),
          elsewhere: await elsewhereOf(
            worktree,
            await landing.platformed(worktree),
          ),
        ),
      );
      final (log: _, :run) = _checkFiles(land);
      await _deleteIfThere(run.status);
      await _deleteIfThere(_recordFile(land));
      await _deleteIfThere(_roomFile(land));
      if (check.stop != null) return;
      land = await saved(
        (now) => now.copyWith(
          worktree: worktree,
          checker: check.checker,
          checks: checks,
          pullRequest: now.pullRequest!.copyWith(startedAt: startedAt),
        ),
      );
      if (checks.isNotEmpty) {
        await _startHere(worktree, _commandOf(checks), run, {
          ..._checkEnvironment(
            _checkerOf(land),
            place,
            checkout: await _checkoutOf(place),
          ),
          landRoomVariable: _roomFile(land),
        });
        // One stopped as it started.
        if (check.stop != null) await _unlessClosed(landing.stop(run));
      }
    }
    if (land.checks.isNotEmpty) {
      final (:ran, :stopped) = await _checkEnded(land);
      if (stopped) throw _checkStopped(land);
      if (check.stop != null) return;
      if (await _roomWords(land) case final words?) {
        _log(
          'the pull request of ${_namesOrCommit(land)} waits for a checker '
          'again: its guard on ${check.checker} stopped its check for this '
          'machine\'s room: $words',
        );
        await saved(
          (now) => now.copyWith(
            pullRequest: now.pullRequest!.copyWith(startedAt: null),
          ),
        );
        return;
      }
      if (ran == null) throw _checkLost(land, _checkFiles(land).log);
    }
    if (check.stop != null) return;
    await saved(
      (now) => now.copyWith(
        pullRequest: now.pullRequest!.copyWith(endedAt: _now().toUtc()),
      ),
    );
  }

  /// Waits for [land]'s check, under way, to end ([_runEnded]), with one
  /// [here], on this machine; another's gives its log back only as it ends,
  /// so nothing here tells whether that one stands still.
  Future<TeamRunEnd> _checkEnded(UnitLand land, {bool here = true}) {
    final (:log, :run) = _checkFiles(land);
    if (!here) return _unlessClosed(runs.ended(run));
    return _runEnded(land, run, (since) async {
      final at = LandStepsRan.read(
        await _logText(log),
        land.key,
      ).lastWords(project: _projectCheck(land.place));
      return 'waits on its check, which says nothing new since $since'
          '${at == null ? '' : ', in $at'}';
    }, moved: () => _landsMoved(land.coordinatorChatId));
  }

  /// Waits for what [land] runs with [files] to end, unless the units close
  /// first, its coordinator told once its log says nothing new for an hour
  /// (S905; [TeamRuns]): what [says] says of it, given since when, then its
  /// log and what stops it. A new line there takes that line back, while it's
  /// owed still.
  ///
  /// Throws [_Stopped] once the units close.
  Future<TeamRunEnd> _runEnded(
    UnitLand land,
    LandFiles files,
    FutureOr<String> Function(String since) says, {
    void Function()? moved,
  }) => _unlessClosed(
    runs.ended(
      files,
      quiet: (
        says: (since) async => quietLine(
          '${_landNamed(land)} ${await says(timeNamed(since, _now()))}',
          files.output,
          stop: land.units.isEmpty ? 'commit' : _landNames(land).first,
        ),
        tells: (line) async => _isForgotten(land)
            ? const []
            : await tellsQuiet([land.coordinatorChatId], line),
      ),
      moved: moved,
    ),
  );

  /// The line that tells a coordinator that a run says nothing new, as [says]
  /// has it, with its [log] and how to end it (S905), its [stop] what names
  /// it to `ruddr unit land --stop`.
  static String quietLine(String says, String log, {required String stop}) =>
      '$says · its log $log · if it hangs, ruddr unit land --stop $stop '
      'ends it';

  /// Wakes the coordinators in chats [chatIds] with [line] ([quietLine]).
  /// Returns the lines it owes them, for [_quietTakenBack].
  Future<List<int>> tellsQuiet(List<int> chatIds, String line) async => [
    for (final chatId in chatIds)
      (await wakeWith(chatId, line, (_, _) async {})).id,
  ];

  /// Takes back each of [lines], wakes that a run says nothing new
  /// ([tellsQuiet]), that's owed still, as it goes on, or ended (S905).
  Future<void> _quietTakenBack(List<int> lines) => _locked(() async {
    for (final id in lines) {
      final line = _lines[id];
      if (line == null) continue;
      await withSession((session) => UnitLine.db.deleteRow(session, line));
      _lines.remove(id);
      _gathers.remove(line.chatId)?.cancel();
      _gatherFor(line.chatId);
    }
  });

  /// What [land] ends with once its coordinator stopped its check (S905):
  /// never a red one's findings, and its units stay passed.
  static _LandEnds _checkStopped(UnitLand land) => _LandEnds(
    'not landed: its check was stopped, so nothing was '
    '${land.pullRequest == null ? 'committed' : 'merged'} · its log '
    '${land.worktree}.log · its worktree ${land.worktree}',
  );

  /// Ends what the land of [named], a unit of the caller's team, runs now,
  /// whole, with all it started (S905; `ruddr unit land --stop`; [TeamRuns]):
  /// its check, its after-land script or its after-step. `commit` names the
  /// land of the caller's own commit, and `nightly` the night of its project
  /// under way. A land whose check it was ends as one stopped, its units
  /// passed still, to land again ([_checkStopped]); one that landed keeps its
  /// commit. Returns the CLI's line, as `S80 · its check stopped`, once
  /// nothing of it runs.
  ///
  /// Throws [AgentException]: as [add] for the caller; `notFound` for a unit
  /// the team hasn't; `invalid` where nothing of it runs here; `failed` for
  /// what couldn't be stopped.
  Future<String> stopLand(String token, String named) async {
    final caller = await _coordinator(token);
    if (named.toLowerCase() == 'nightly') {
      final project = (await _placeOf(caller, checked: false)).project;
      final files = project == null ? null : nightlyOf?.call(project);
      if (files == null || !await _stopped(files, 'the nightly of $project')) {
        throw _invalid('no nightly of ${project ?? 'your project'} runs now');
      }
      return 'the nightly of $project · stopped';
    }
    final unit = named.toLowerCase() == 'commit'
        ? null
        : _unitIn(caller.id!, named);
    final lands = [
      for (final land in [..._open.values, ..._stepping.values])
        if (land.coordinatorChatId == caller.id &&
            (unit == null ? land.units.isEmpty : land.units.contains(unit.id)))
          land,
    ];
    for (final land in lands) {
      if (_runOfNow(land) case (:final files, :final what)) {
        final names = land.units.isEmpty
            ? 'your commit'
            : wordList(_landNames(land));
        if (await _stopped(files, '$names\'s $what')) {
          return '$names · its $what stopped';
        }
      }
    }
    final name = unit?.name ?? 'your commit';
    throw _invalid(switch (lands.firstOrNull) {
      null when unit != null =>
        '$name is ${_statusOf(unit)}, and no land of it runs',
      null => 'no land of your commit runs',
      final land when _runsCi(land) && !_isHere(land) =>
        '$name\'s check runs on GitHub, not here: '
            'ruddr unit move $name --out takes it out of the land queue',
      final land when _waits(land) > 0 && unit != null =>
        '$name waits its turn, and nothing of its land runs: '
            'ruddr unit move $name --out takes it out of the land queue',
      _ => 'nothing of $name\'s land runs now that a stop would end',
    });
  }

  /// Whether the run with [files] ran, and is stopped now, whole
  /// ([TeamRuns.stop]); [named] in its refusal.
  ///
  /// Throws [AgentException] `failed` for one that couldn't be stopped.
  Future<bool> _stopped(LandFiles files, String named) async {
    try {
      return await runs.stop(files);
    } on IOException catch (error) {
      final why = switch (error) {
        ProcessException(:final executable, :final message) =>
          '$executable: $message',
        FileSystemException(:final path, :final message) => '$path: $message',
        _ => '$error',
      };
      throw AgentException(
        kind: AgentErrorKind.failed,
        message:
            '$named couldn\'t be stopped, and may run on: $why · stop it '
            'again',
      );
    }
  }

  /// What [land] runs now, waited for ([_runEnded]), and its name; null for
  /// nothing.
  ({LandFiles files, String what})? _runOfNow(UnitLand land) {
    if (land.worktree == null) return null;
    final step = land.steps?.elementAtOrNull(land.stepsRun ?? 0);
    return [
      (files: _checkFiles(land).run, what: 'check'),
      (
        files: _afterFiles(land, land.afterRuns ?? 0),
        what: 'after-land script',
      ),
      if (step != null)
        (files: _stepFiles(land, step), what: 'after-step ${step.name}'),
    ].where((run) => runs.runs(run.files)).firstOrNull;
  }

  /// What [land], by pull request, ends with once its check here left no
  /// outcome (S885), as a land's does (S164).
  static _LandEnds _checkLost(UnitLand land, String log) => _LandEnds(
    'not landed: its check was lost in a restart, so nothing was merged · '
    'its log $log · its worktree ${land.worktree}',
  );

  /// GitHub told what [land]'s check here came to, once it ended (S885;
  /// lands.md): a status of the commit checked, and of no other
  /// ([Landing.tellChecked]). One that passed is green then, as one whose CI
  /// passed is ([_pullPassed]). What it came to is read from what its check
  /// left, so a stop before it was told checks nothing again. A call that
  /// fails is logged once, and made again in a minute.
  ///
  /// A check that failed over lands whose own hasn't passed yet waits for
  /// them, nothing told, and is made again without one that left, as on
  /// GitHub ([_pullChecked]; S670).
  ///
  /// It passed only by the record it wrote as its last act ([landRecordAt]):
  /// one with an exit of 0 and no record, another check's, or one short of a
  /// file it was given failed, whatever its log says.
  ///
  /// Throws [_CheckFails] for one that failed, once told; [_LandEnds] for a
  /// pull request closed or merged by hand, or whose branch someone moved
  /// ([_headMoved]).
  Future<void> _pullTold(UnitLand land, List<String> names) async {
    if (land.checksOver?.any(_left.containsKey) ?? false) return;
    final place = land.place;
    final pr = land.pullRequest!;
    final head = pr.head!;
    _CheckFails? failure;
    var words = passedStatus(null);
    if (land.checks.isNotEmpty) {
      final (:log, :run) = _checkFiles(land);
      final ran =
          await _unlessClosed(landing.outcome(run)) ??
          (throw _checkLost(land, log));
      final steps = LandStepsRan.read(await _logText(log), land.key);
      land = await _withFlakes(land, names, steps, log);
      final says = ran.exit != 0
          ? null
          : await landRecordAt(
              _recordFile(land),
              of: _recordOf(land),
              plan: landPlanOf(land.checks.single),
            );
      if (says case (:final green, short: null)) {
        words = passedStatus(green);
      } else {
        failure = says == null
            ? await _checkFailure(land, steps, ran, log, run)
            : _CheckFails(says.short!, log: log);
        words = failedStatus(
          says == null ? steps.failedTests.length : 0,
          failure.words,
        );
        if (_isLine(land)) {
          failure = await _lineFailure(land, steps, failure);
        }
      }
    }
    if (failure == null) {
      _pullsFailing.remove(land.key);
    } else if (_waitsToFail(land)) {
      return;
    }
    try {
      final seen = await landing.pullOf(place.folder, '${pr.number}');
      if (seen == null || seen.state != 'OPEN') throw _pullGone(land, seen);
      if (seen.head != head) {
        if (await _headMoved(land, seen) case final moved?) throw moved;
        // GitHub shows it at another head yet, as just after its push.
        return;
      }
      await landing.tellChecked(
        place.folder,
        head,
        passed: failure == null,
        words: words,
      );
    } on LandException catch (error) {
      _pullTroubled(land, 'whether GitHub took its check\'s result', error);
      return;
    }
    _pullTrouble.remove(land.key);
    if (failure != null) throw failure;
    await _pullPassed(land);
  }

  /// What [land], checked here, ends with once its pull request, [seen], open,
  /// stands at another head than the one checked (S885): someone moved its
  /// branch, and what stands there was never checked. Null while its branch is
  /// where it was, as GitHub shows a push a moment late.
  ///
  /// Throws [LandException] for a remote that can't be read.
  Future<_LandEnds?> _headMoved(UnitLand land, PullNow seen) async {
    final LandPullRequest(:branch, :head) = land.pullRequest!;
    if (seen.head == head) return null;
    final there = await landing.remoteTipOf(
      land.place.folder,
      branch,
      of: land.place.branch,
    );
    if (there == head) return null;
    return _LandEnds(
      'not landed: $branch moved on GitHub, from '
      '${head!.substring(0, 7)}, which was checked here, '
      '${there == null ? 'and is gone' : 'to ${there.substring(0, 7)}, which wasn\'t'}, '
      'so nothing was merged: land again · its pull request ${seen.url}',
    );
  }

  /// [failure] of [land]'s check here, a line's (S806; S885), saying each file
  /// whose tests failed with the units of the line that touch what it reads
  /// ([_lineFailures]); as it is when no test did, or git can't tell.
  Future<_CheckFails> _lineFailure(
    UnitLand land,
    LandStepsRan steps,
    _CheckFails failure,
  ) async {
    final worktree = '${land.worktree}/';
    final part = steps.failed?.part ?? '';
    try {
      final lines = await _lineFailures(land, [
        for (final test in steps.failedTests)
          (
            job: part,
            file: test.file.startsWith(worktree)
                ? test.file.substring(worktree.length)
                : test.file,
            name: test.name,
          ),
      ]);
      if (lines.isEmpty) return failure;
      return _CheckFails(
        failure.words,
        tail: failure.tail,
        lines: lines.join('\n'),
        log: failure.log,
      );
    } on LandException catch (error) {
      _log(
        'whose the failures of ${_landNamed(land)} are couldn\'t be told: '
        '$error',
      );
      return failure;
    }
  }

  /// Whether [land]'s failure, by pull request, waits for lands it's made
  /// over whose own checks haven't passed yet (S670), as it may be theirs:
  /// logged once ([_pullsFailing]).
  bool _waitsToFail(UnitLand land) {
    final over = _overUnpassed(land);
    if (over.isEmpty) return false;
    if (_pullsFailing.add(land.key)) {
      _log(
        '${_isHere(land) ? 'the check here' : 'the CI'} of '
        '${_namesOrCommit(land)} failed over '
        '${wordList([for (final each in over) ..._landNames(each)])}, '
        'whose ${_isHere(land) ? 'own' : 'CI'} hasn\'t passed yet: its '
        'failure waits for them',
      );
    }
    return true;
  }

  /// What [land] ends with once its pull request, as [seen], isn't open: one
  /// closed or merged by hand (S425).
  static _LandEnds _pullGone(UnitLand land, PullNow? seen) => _LandEnds(
    'not landed: its pull request #${land.pullRequest!.number} is '
    '${seen == null ? 'gone' : seen.state.toLowerCase()} on GitHub',
  );

  /// [land], by pull request, its checks passed (S425): it waits its turn, or,
  /// run again at its turn, goes on to its commit, its place among the lands
  /// passed kept.
  Future<void> _pullPassed(UnitLand land) async {
    final at = _now().toUtc();
    await _pullSaved(
      land,
      (now) => now.copyWith(
        phase: now.phase == LandPhase.checking
            ? LandPhase.committing
            : now.phase,
        pullRequest: now.pullRequest!.copyWith(
          greenAt: at,
          startedAt: now.pullRequest!.startedAt ?? at,
        ),
      ),
    );
  }

  /// Makes the pull request of the land whose key is [key], or reads its
  /// CI, from where it stands (S425; [_landStage]): one that fails ends
  /// it, as a check that fails does; a read that fails, as when GitHub
  /// can't be reached, is read again in a minute. Then the lands are
  /// handed on.
  Future<void> _pullRead(String key) async {
    try {
      final first = _open[key];
      if (first == null) return;
      final ran = await _landStage(first, (land, names) async {
        if (_isToMake(land)) {
          await _pullOpened(land, names);
        } else if (!_isHere(land)) {
          await _pullChecked(land, names);
        } else if (land.pullRequest!.endedAt != null) {
          await _pullTold(land, names);
        }
        return true;
      });
      if (!ran) _stuck = true;
    } finally {
      // One a new tip found not applying as it was read goes back now,
      // held from the reads till it did (S443; [_goesBack]).
      final back = await _locked(() async {
        final back = _backAfterRead.remove(key);
        if (back == null) _pullsRead.remove(key);
        return back;
      });
      if (back case (:final failure, :final tip)?) {
        await _goesBack(key, failure, tip, read: true);
      }
      await _dispatch();
    }
  }

  /// [land]'s pull request made from where it stands (S425; S670): its
  /// commit ([_pullMade]), its push as its pull request's branch, forced
  /// ([_pullPushed]), then its pull request to its branch opened, its title
  /// its message's first line and its body its changelog's lines
  /// ([Landing.entriesOf]); or, open already for that branch, as its unit's
  /// last land left it ([TeamUnit.pullRequest]), given them. Its commit is
  /// written before its push, so a stop between the two pushes that one
  /// again, never another of the same change.
  ///
  /// A line of units (S806) was made as it was called, on the tip it was
  /// laid on: its pull request says how many it holds, and its body names
  /// each with its message. One whose branch moved since is never pushed.
  /// Another land's that a line is called over meanwhile stops where it is,
  /// none pushed or opened while that one is open ([_waitsForLine]).
  ///
  /// Throws [_CheckFails] for a patch that doesn't apply, or tests it
  /// changes unnamed; [LandException] for a push, or gh, that failed, or a
  /// branch whose pull request isn't its unit's; [_LandEnds] for a line whose
  /// branch moved.
  Future<void> _pullOpened(UnitLand land, List<String> names) async {
    final place = land.place;
    final pr = land.pullRequest!;
    // The unit's own pull request, as its last land opened it, open still;
    // another open on its branch, as another team's unit of its name, is
    // never pushed over.
    final entries = _entriesOf(land);
    final unit = _isLine(land) ? null : _units[entries.first.unit];
    final own = unit?.pullRequest;
    if (_isLine(land) && pr.pushedAt == null) {
      final both = await _tipOnBoth(land);
      if (both == null) return;
      if (both != land.tip) throw _lineMoved(land, both);
      final String path;
      try {
        (:path, home: _) = await worktrees.landPathOf(place.folder, land.key);
      } on ReviewWorktreeException catch (error) {
        throw LandException(error.message);
      }
      // No tree is made there yet, or none where GitHub checks it: what its
      // checks keep goes beside it.
      land = await _pullSaved(land, (now) => now.copyWith(worktree: path));
    }
    final found = switch (await landing.pullOf(place.folder, pr.branch)) {
      final found? when found.state == 'OPEN' => found,
      _ => null,
    };
    // One a stop left opened and not written shows the commit pushed.
    if (found != null &&
        found.number != (pr.number ?? own?.number) &&
        found.head != pr.head) {
      throw LandException(
        'its branch ${pr.branch} has pull request #${found.number} open, '
        'not one a land of ${_namesOrCommit(land)} opened, so it wasn\'t '
        'pushed over: close that one, or land without --pr',
      );
    }
    if (pr.head == null) {
      final made = await _pullMade(
        land,
        names,
        found: found,
        own: own,
        // A failed or a cancelled run on it, GitHub's or told from here,
        // would stand beside this check's own (S885).
        sameRound: !_isHere(land) && own != null && own.round == unit!.round,
      );
      if (made == null) return;
      land = made;
    }
    // A line called since this began goes first, so it goes on from here once
    // that ended ([_pullsToMake]).
    if (_waitsForLine(land)) return;
    land = await _pullPushed(land);
    if (land.pullRequest!.number == null && _waitsForLine(land)) return;
    final (:head!, :pushedAt!) = (
      head: land.pullRequest!.head,
      pushedAt: land.pullRequest!.pushedAt,
    );
    final title = _isLine(land)
        ? '${_unitsIn(land)}, each a commit of its own'
        : entries.first.message.split('\n').first;
    // Its own entries, none of a land it's made over (S670).
    final lines = _isLine(land)
        ? [
            for (final entry in entries)
              '- ${_units[entry.unit]!.name} ${entry.message}',
          ].join('\n')
        : await landing.entriesOf(
            place.folder,
            await landing.parentOf(place.folder, head) ?? land.tip!,
            head,
          );
    final body = [
      if (lines.isNotEmpty) lines,
      if (_isHere(land))
        'Its checks run on the owner\'s machine, whose result is the status '
            '`${Landing.gateJob}`.',
    ].join('\n\n');
    final int number;
    if (found != null) {
      await landing.editPull(
        place.folder,
        found.number,
        title: title,
        body: body,
      );
      number = found.number;
    } else {
      number = await landing.openPull(
        place.folder,
        base: place.branch,
        head: pr.branch,
        title: title,
        body: body,
      );
    }
    await _pullSaved(
      land,
      (now) => now.copyWith(
        pullRequest: now.pullRequest!.copyWith(number: number),
      ),
    );
    await _ownPull(
      land,
      number,
      head,
      pushedAt,
      jobs: land.pullRequest!.jobs,
    );
  }

  /// [land] with the commit its pull request takes, made in its worktree and
  /// not pushed yet (S425; S670; lands.md): on its branch's tip, the patches
  /// of the lands it's made over ([_overFor]) applied first, in their order,
  /// each as its land keeps it, a migration made again too, and committed
  /// as one ([Landing.committedOver]), without the changelog's entries they
  /// add ([_entriesUnder]); then its own, as a land's are, a commit of its
  /// own on theirs, which its CI reads alone. The tree under its own is the
  /// one its CI checks it on ([UnitLand.checkedOn]). [found], its pull
  /// request, keeps its head when that's this tree over the same one,
  /// GitHub would squash it onto the tip as it is ([Landing.squashedOn]) and
  /// its run is kept ([_keepsRun]), its push's time, [own]'s, with it; else
  /// it starts over (the coordinator's ruling on S425's round 3).
  ///
  /// Null for one that waits in the queue, unmade: its patch applies on
  /// the tip but not over them, or changes a pinned test unnamed there,
  /// whose pin one of them may add ([_waitsOverThem]); or another land's
  /// merge has its branch ahead on its remote ([_tipOnBoth]).
  ///
  /// Throws [_CheckFails] for a patch that doesn't apply, or tests it
  /// changes unnamed; [LandException] for git that failed, or a branch its
  /// remote has elsewhere.
  Future<UnitLand?> _pullMade(
    UnitLand land,
    List<String> names, {
    required PullNow? found,
    required UnitPullRequest? own,
    required bool sameRound,
  }) async {
    final place = land.place;
    var read = await _tipRead(land);
    while (true) {
      final both = await _tipOnBoth(land);
      if (both == null) return null;
      if (both == read.tip) break;
      read = await _tipRead(land);
    }
    final (:tip, :over, tries: _, since: _) = read;
    final ({String path, GitHome home}) placed;
    try {
      placed = await worktrees.landPathOf(place.folder, land.key);
    } on ReviewWorktreeException catch (error) {
      throw LandException(error.message);
    }
    land = await _pullSaved(
      land,
      (now) => now.copyWith(
        tip: tip,
        worktree: placed.path,
        checksOver: [for (final each in over) each.key],
      ),
    );
    final ahead = [for (final each in over) ...each.patches];
    final ({
      String path,
      List<String> threeWay,
      List<String> trees,
      List<RemadePatch?> remade,
    })
    prepared;
    try {
      prepared = await worktrees.prepareLand(
        place.folder,
        placed.path,
        names,
        tip,
        [...ahead, ...land.patches],
        home: placed.home,
        generators: _generatorsOf(place.project),
      );
    } on ReviewWorktreeException catch (error) {
      if (error.patch != null &&
          over.isNotEmpty &&
          await worktrees.conflictOf(
                place.folder,
                land.patches,
                at: tip,
                what: ReviewWorktrees.landOf(names),
                migrations: MigrationRemake.sort,
                generators: _generatorsOf(place.project),
              ) ==
              null) {
        await _waitsOverThem(land, names, over);
        return null;
      }
      throw await _unapplied(land, error);
    }
    var base = ahead.isEmpty ? tip : prepared.trees[ahead.length - 1];
    final trees = prepared.trees.sublist(ahead.length);
    land = await _keptRemade(
      land,
      names,
      prepared.path,
      base,
      trees,
      prepared.remade.sublist(ahead.length),
    );
    // The tests it changes as it lands (S373; checks.md, check 5).
    try {
      await _refusePinned(land, prepared.path, base, trees);
    } on _CheckFails {
      if (_overUnpassed(land).isEmpty) rethrow;
      await _waitsOverThem(land, names, over);
      return null;
    }
    if (ahead.isNotEmpty) {
      base = await landing.asOnTip(
        prepared.path,
        base,
        tip,
        await _entriesUnder(place, tip, base, trees.lastOrNull ?? base),
      );
      await landing.committedOver(prepared.path, base, tip);
    }
    final tree = await landing.stagedTree(prepared.path);
    final String head;
    final DateTime? pushedAt;
    if (found != null &&
        await landing.treeOf(place.folder, found.head) == tree &&
        await landing.treeOf(place.folder, '${found.head}^') ==
            await landing.treeOf(place.folder, base) &&
        await landing.squashedOn(place.folder, tip, found.head) == tree &&
        await _keepsRun(place, found.number, sameRound: sameRound)) {
      head = found.head;
      // It was pushed when its unit's land pushed it, from which a run not
      // started counts its 10 minutes.
      pushedAt = (own?.head == head ? own!.pushedAt : null) ?? _now().toUtc();
    } else {
      head = await landing.commit(
        prepared.path,
        _entriesOf(land).first.message,
        empty: _holdsNothing(_entriesOf(land)),
      );
      pushedAt = null;
    }
    return _pullSaved(
      land,
      (now) =>
          _appliedThreeWay(now, [
            for (final patch in prepared.threeWay)
              if (now.patches.contains(patch)) patch,
          ]).copyWith(
            checkedOn: base,
            pullRequest: now.pullRequest!.copyWith(
              head: head,
              pushedAt: pushedAt,
            ),
          ),
    );
  }

  /// The changelog's entries that the lands a pull request is made over
  /// add, from [tip] to [base], and its own patches, from there to [own],
  /// don't change (S670; changelog.d/README.md): they stay out of its head,
  /// as a version that follows those lands takes them away, and GitHub's
  /// squash of a head that adds them too would bring them back. Whatever
  /// else those lands change stays under it, in a part or not, as its own
  /// checks may read it. None where a part of [place]'s has them, nor in a
  /// project none of whose parts checks, as its CI is then its whole check
  /// ([_pullRunsAgain]).
  Future<List<String>> _entriesUnder(
    LandPlace place,
    String tip,
    String base,
    String own,
  ) async {
    if (!(place.parts ?? const <LandPart>[]).any(_partChecks)) return const [];
    final parts = _partPaths(place);
    final itsOwn = {...await landing.changed(place.folder, base, own)};
    return [
      for (final path in await landing.changed(place.folder, tip, base))
        if (path.startsWith('changelog.d/') &&
            !itsOwn.contains(path) &&
            _partsTouched(parts, [path]).isEmpty)
          path,
    ];
  }

  /// [land], by pull request, its commit pushed as its branch, forced, and
  /// when, unless it was (S425; S670).
  ///
  /// Throws [LandException] with git's words for one that wasn't.
  Future<UnitLand> _pullPushed(UnitLand land) async {
    final place = land.place;
    final pr = land.pullRequest!;
    if (pr.pushedAt != null) return land;
    if (await landing.push(
          place.folder,
          place.branch,
          [pr.branch],
          pr.head!,
          forced: true,
        )
        case final words?) {
      final why = Landing.remoteRefusal(words);
      if (why != null) {
        _log(
          'the pull request of ${_namesOrCommit(land)}: GitHub refused its '
          'push: $words',
        );
      }
      throw LandException(
        'its branch ${pr.branch} wasn\'t pushed: '
        '${why == null ? words : 'GitHub refused it ($why)'}',
      );
    }
    final at = _now().toUtc();
    return _pullSaved(
      land,
      (now) => now.copyWith(
        pullRequest: now.pullRequest!.copyWith(pushedAt: at, going: null),
      ),
    );
  }

  /// Keeps [number], [head] and [pushedAt] as [land]'s unit's pull request
  /// (S425), its round the unit's now, with the [jobs] its last run was
  /// dealt (S692), when they changed: its next land's and its drop's. A land
  /// of your own commits has none.
  Future<void> _ownPull(
    UnitLand land,
    int number,
    String head,
    DateTime pushedAt, {
    required int? jobs,
  }) => _locked(() async {
    // A line's is no unit's of it: its next land finds it by its own row.
    if (_isLine(land)) return;
    final id = _entriesOf(land).first.unit;
    if (_units[id] case final unit?) {
      final own = UnitPullRequest(
        number: number,
        head: head,
        round: unit.round,
        pushedAt: pushedAt,
        jobs: jobs,
      );
      if (unit.pullRequest case final was?
          when was.number == own.number &&
              was.head == own.head &&
              was.round == own.round &&
              was.jobs == own.jobs) {
        return;
      }
      await _save(unit.copyWith(pullRequest: own));
    }
  });

  /// The commit [land]'s branch is at, here and on its place's remote
  /// (S425; S687; lands.md): a land by pull request is made, and merges, on
  /// what both have, as GitHub merges it into the remote's. A remote ahead
  /// of it here holds:
  /// - another land's merge, which that land is to bring here ([_mergesOn]):
  ///   null then, as [land] waits for it;
  /// - else what someone else put there, brought here now, as a land brings
  ///   its own ([_followed]).
  ///
  /// Throws [LandException] saying where each is, for a commit here that
  /// the remote hasn't, as a pull request on it would carry it, squashed,
  /// under its unit's message; for a branch gone, git that failed, or an
  /// index that didn't take what came.
  Future<String?> _tipOnBoth(UnitLand land) async {
    final place = land.place;
    while (true) {
      await _branchMoveOf(land);
      final here = await _tipHere(place);
      final there = await landing.remoteTipOf(place.folder, place.branch);
      if (there == here) return here;
      if (_mergesOn(land)) return null;
      // Another brings it here, or it moved here as its remote was read.
      if (_branchMoveOf(land) != null) continue;
      // The index takes what came over the files of the land before it
      // (S689).
      if (_bringing(place.branch, place.repository) case final before?
          when before.syncedAt == null) {
        _log(
          'the land of ${_namesOrCommit(land)} waits for the files of '
          '${_namesOrCommit(before)} to reach its index, as someone else put '
          'a commit over them',
        );
        await _unlessClosed(_changeOf(before));
        continue;
      }
      final ended = Completer<void>();
      _movesStarted++;
      _branchMoves[land.key] = (land: land, ended: ended);
      try {
        if (await _tipHere(place) != here) continue;
        if (there != null) {
          await landing.fetch(place.folder, place.branch);
          if (await landing.leadsTo(place.folder, here, there)) {
            await _followed(land, from: here, to: there);
            return there;
          }
        }
      } finally {
        _branchMoves.remove(land.key);
        ended.complete();
      }
      throw LandException(
        '${place.branch} is at ${here.substring(0, 7)} here, and '
        '${there == null ? 'not on its remote' : 'at ${there.substring(0, 7)} on its remote'}, '
        'so a pull request on it would carry what ${place.branch} there '
        'hasn\'t: push ${place.branch}, or land without --pr',
      );
    }
  }

  /// The commit [place]'s branch is at here.
  ///
  /// Throws [LandException] for a branch gone.
  Future<String> _tipHere(LandPlace place) async =>
      await landing.tipOf(place.folder, place.branch) ??
      (throw LandException(
        '${place.folder} has no branch ${place.branch} now',
      ));

  /// Whether the merge of another land by pull request was asked on
  /// [land]'s branch, which hasn't moved here to it yet (S687): GitHub may
  /// have merged it already. As its row says it, so through a restart, and
  /// while the merge can't be read ([_mergeUnread]). The lands are handed on
  /// once it moved, or ended ([_commitRun]).
  bool _mergesOn(UnitLand land) => _open.values.any(
    (other) =>
        other.key != land.key &&
        other.movedAt == null &&
        other.pullRequest?.mergeStartedAt != null &&
        _sameBranch(other, land),
  );

  /// What stays behind in the tree that has its branch, as someone else's
  /// commits came there for a land ([_followed]; S883), by the land's key, till
  /// its own sync takes it ([_synced]), or it ends without one ([_landEnded]).
  final _behind = <String, _Behind>{};

  /// What of [brought] stays behind in [holder], with what did [before] it;
  /// null for nothing.
  static _Behind? _behindIn(String holder, Brought brought, _Behind? before) {
    final yours = {...?before?.yours, ...brought.stay};
    final links = {...?before?.links, ...brought.behind};
    return yours.isEmpty && links.isEmpty
        ? null
        : (holder: holder, yours: yours, links: links);
  }

  /// What a land says of what stays [behind] (S883); null for nothing.
  static String? _behindWords(_Behind? behind) => behind == null
      ? null
      : [
          if (behind.yours.isNotEmpty)
            'your changes to ${wordList([...behind.yours])} in '
                '${behind.holder} stay, without what landed there',
          if (behind.links.isNotEmpty)
            '${behind.links.length > 1 ? 'submodules' : 'submodule'} '
                '${wordList([...behind.links])} in ${behind.holder} '
                '${behind.links.length > 1 ? 'stay' : 'stays'} as before what '
                'landed: git submodule update there',
        ].join(' · ');

  /// Moves [land]'s branch here from [from] to [to], where its remote is,
  /// as someone else put commits there (S687), with the files and the index of
  /// the tree that has it, as a land's commit moves them ([_landCommitted],
  /// [_synced]): under the index's own lock, the branch first, as nothing else
  /// is to be written between them. The files you changed in the tree stay as
  /// you have them, told as [land] ends ([_behind]; S883).
  ///
  /// Throws [LandException] for a branch that moved, or an index that
  /// stages changes to the files that came, or that another holds; nothing
  /// moves then.
  Future<void> _followed(
    UnitLand land, {
    required String from,
    required String to,
  }) async {
    final place = land.place;
    final what =
        'where its remote is, from ${from.substring(0, 7)} to '
        '${to.substring(0, 7)}';
    Future<void> move() async {
      if (await landing.move(place.folder, place.branch, to, from)
          case final now?) {
        throw LandException(
          '${place.branch} moved to ${now.substring(0, 7)} here, as it was '
          'brought $what: land again',
        );
      }
    }

    final holder = await landing.holderOf(place.folder, place.branch);
    if (holder == null) {
      await move();
    } else {
      final index = await landing.indexOf(holder);
      await landing.takeIndex(index, _tokenOf(land.key));
      var moved = false;
      try {
        final brought = await landing.syncTree(
          holder,
          index,
          from: from,
          to: to,
          first: (kept) async {
            if (kept.isNotEmpty) {
              throw LandException(
                '$holder\'s index holds staged changes to '
                '${wordList(kept)}, so ${place.branch} wasn\'t brought $what: '
                'commit or unstage them, then land again',
              );
            }
            await move();
            moved = true;
          },
          keeping: (_) async {},
        );
        final behind = _behindIn(holder, brought, _behind[land.key]);
        if (behind != null) {
          _behind[land.key] = behind;
          _log(
            'for the land of ${_namesOrCommit(land)}: ${_behindWords(behind)}',
          );
        }
      } on Object {
        // The branch goes back to where its index still is.
        if (moved) await landing.move(place.folder, place.branch, from, to);
        await landing.releaseIndex(index);
        rethrow;
      }
    }
    _log(
      '${place.branch} was brought $what, by what someone else put there, for '
      'the land of ${_namesOrCommit(land)}',
    );
  }

  /// Whether a land of the same tree over the same one keeps pull request
  /// [number]'s last run, on its head now (S425): one of the round that
  /// pushed it ([sameRound]), as after `--out`, keeps it, a failed one too,
  /// which gives its unit back with its log; one of a later round, handed
  /// in on that failure, keeps it only when no job failed. A cancelled run
  /// is kept by none, as it would end each land again. Else its head is
  /// pushed again, as GitHub runs no CI on an edit.
  Future<bool> _keepsRun(
    LandPlace place,
    int number, {
    required bool sameRound,
  }) async {
    final checks = await landing.checksOf(place.folder, number);
    return !checks.any(
      (check) =>
          check.bucket == 'cancel' || (!sameRound && check.bucket == 'fail'),
    );
  }

  /// [land]'s pull request's CI, as GitHub reads it now (S425), its checks
  /// trusted once its head is the commit pushed ([LandPullRequest.head]):
  /// passed, its runs ended, it's green, which its turn waits for, or, run
  /// again at its turn, it goes on to its commit; started, noted; not started
  /// [pullStartWait] after its push, its coordinator is woken, once. A
  /// read that fails is logged once, and read again.
  ///
  /// Throws [_CheckFails] for a job that failed, or one cancelled in a run
  /// that failed, as one past its time, once its run ended, as its failed
  /// log comes only then, each failed job's own failures its findings'
  /// ([Landing.failedLog]); a log that can't be read is read again in a
  /// minute. Throws [_LandEnds] for a run GitHub cancelled whole, as its
  /// conclusion says (S431), or a pull request closed or merged by hand.
  ///
  /// A run whose jobs each failed with nothing said of it, as on a download
  /// or a machine GitHub lost ([Landing.runOf]), runs them once more, and
  /// is read on; one that fails so again fails as any does (S619). The
  /// tests a run's jobs ran again that passed then are told as a check's
  /// here are, before what the run comes to ([_withPullFlakes]).
  Future<void> _pullChecked(UnitLand land, List<String> names) async {
    final place = land.place;
    final pr = land.pullRequest!;
    final PullNow? seen;
    final List<PullCheck> checks;
    try {
      seen = await landing.pullOf(place.folder, '${pr.number}');
      checks = seen != null && seen.state == 'OPEN' && seen.head == pr.head
          ? await landing.checksOf(place.folder, pr.number!)
          : const [];
    } on LandException catch (error) {
      _pullTroubled(land, 'its pull request #${pr.number}', error);
      return;
    }
    _pullTrouble.remove(land.key);
    if (seen == null || seen.state != 'OPEN') throw _pullGone(land, seen);
    // GitHub has it at another head yet, as just after its push.
    if (seen.head != pr.head) return;
    // A run's failed jobs' log comes once the run ended, as gh gives none
    // before (S425), and how it ended: one failed or cancelled beside one
    // still running waits for it.
    final running = checks.any((check) => check.bucket == 'pending');
    final Map<String, PullRun> runs;
    try {
      runs = running ? const {} : await _runsOf(place.folder, checks);
    } on LandException catch (error) {
      _pullTroubled(land, 'its CI run', error);
      return;
    }
    final ended = !running && runs.values.every((run) => run.ended);
    land = await _jobsRead(land, checks, ended: ended);
    final stopped = [
      for (final check in checks)
        if (check.bucket == 'fail' || check.bucket == 'cancel') check,
    ];
    final cancelled = [
      for (final check in stopped)
        if (check.bucket == 'cancel') check,
    ];
    if (stopped.isNotEmpty && !running) {
      final run = _runOf(stopped.first.link);
      // GitHub cancelled the run whole, or a job of a run that failed, as
      // one past its time: the run's conclusion says which (S431). With no
      // run to read, it's cancelled when no job failed.
      final now = runs[run?.run];
      // Its checks read as they ended just before it ran again.
      if (now != null && !now.ended) return;
      if (now == null
          ? cancelled.length == stopped.length
          : cancelled.isNotEmpty &&
                CheckEnd.of(now.conclusion) == CheckEnd.cancelled) {
        throw _LandEnds(
          'not landed: GitHub cancelled its CI run '
          '(${wordList([for (final check in cancelled) check.name])})'
          '${switch (run) {
            (:final url, run: _)? => ' · its run $url',
            null => '',
          }}',
        );
      }
      if (now != null && now.goesAgain) {
        try {
          await landing.rerunFailed(place.folder, run!.run);
          _log(
            '${wordList(now.failed)} of ${_namesOrCommit(land)} failed on '
            'GitHub with nothing of it run, so '
            '${now.failed.length == 1 ? 'it runs' : 'they run'} once more · '
            '${run.url}',
          );
          return;
        } on LandException catch (error) {
          // It fails as it is, its log saying what GitHub's machine met.
          _log(
            '${wordList(now.failed)} of ${_namesOrCommit(land)} couldn\'t '
            'run once more on GitHub: $error',
          );
        }
      }
      // Its failure may be that of one it's made over, which hasn't passed
      // yet, or which just left, and it's made again without it (S670).
      if (land.checksOver?.any(_left.containsKey) ?? false) return;
      if (_waitsToFail(land)) return;
      final String log;
      var tests = const <String>[];
      try {
        land = await _withPullFlakes(land, names, checks);
        log = run == null ? '' : await landing.failedLog(place.folder, run.run);
        if (_isLine(land) && run != null) {
          tests = await _lineFailures(
            land,
            await landing.failedTestsOf(place.folder, run.run),
          );
        }
      } on LandException catch (error) {
        _pullTroubled(land, 'its failed jobs\' log', error);
        return;
      }
      final lines = const LineSplitter().convert(log);
      throw _CheckFails(
        'its CI failed on GitHub '
        '(${wordList([for (final check in stopped) check.name])})',
        tail: lines
            .skip(
              lines.length > Landing.tailLines
                  ? lines.length - Landing.tailLines
                  : 0,
            )
            .join('\n'),
        // A line's says whose each may be, else what its jobs said.
        lines: tests.isEmpty ? log : tests.join('\n'),
        log: run?.url,
      );
    }
    _pullsFailing.remove(land.key);
    final at = _now().toUtc();
    // Nothing of it runs, failed or was cancelled, so each check passed; its
    // runs say whether GitHub has more of it to list (S692), and how each
    // ended, as one cancelled between two of its jobs did with none of them
    // cancelled.
    if (checks.isNotEmpty && ended) {
      for (final check in checks) {
        final run = _runOf(check.link);
        final conclusion = runs[run?.run]?.conclusion;
        if (conclusion == null) continue;
        final end = CheckEnd.of(conclusion);
        if (end?.failsNothing ?? false) continue;
        throw _LandEnds(
          'not landed: '
          '${end == CheckEnd.cancelled ? 'GitHub cancelled its CI run' : 'its CI run ended on GitHub as $conclusion, no job of it failing'}'
          ' · its run ${run!.url}',
        );
      }
      try {
        land = await _withPullFlakes(land, names, checks);
      } on LandException catch (error) {
        _pullTroubled(land, 'its CI\'s flakes', error);
        return;
      }
      await _pullPassed(land);
      return;
    }
    if (checks.any((check) => check.started)) {
      if (pr.startedAt == null) {
        await _pullSaved(
          land,
          (now) => now.copyWith(
            pullRequest: now.pullRequest!.copyWith(startedAt: at),
          ),
        );
      }
      return;
    }
    if (pr.startedAt == null && await _pullConflicts(land)) return;
    final pushed = pr.pushedAt;
    if (pr.startedAt != null ||
        (pr.unstartedWoke ?? false) ||
        pushed == null ||
        at.difference(pushed) < pullStartWait) {
      return;
    }
    final url = seen.url;
    await _locked(() async {
      final now = _open[land.key] ?? (throw const _Ended());
      await _stepWake(
        now.copyWith(
          pullRequest: now.pullRequest!.copyWith(unstartedWoke: true),
        ),
        'waits for its CI on GitHub, which didn\'t start within '
            '${pullStartWait.inMinutes} minutes of its push · its pull '
            'request $url',
        '',
      );
    });
  }

  /// The [tests] that failed of a line's checks (S806), each file with the
  /// units of the line whose commits touch what it reads
  /// ([LineReading.failing]).
  ///
  /// Throws [LandException] with git's words.
  Future<List<String>> _lineFailures(UnitLand land, List<FailedTest> tests) =>
      LineReading(landing, worktrees).failing(land.place.folder, tests, [
        for (final entry in _entriesOf(land))
          (unit: _units[entry.unit]!.name, commit: entry.made!),
      ]);

  /// The runs of [folder]'s repository on GitHub that a pull request's
  /// [checks] are jobs of, by their ids: none for a check of no run, as a
  /// status or another app's. For a moment past the end of a job others
  /// need, GitHub lists none of those yet, so all it lists ended while the
  /// run goes on (S692).
  ///
  /// Throws [LandException] with gh's words.
  Future<Map<String, PullRun>> _runsOf(
    String folder,
    List<PullCheck> checks,
  ) async => {
    for (final run in {for (final check in checks) ?_runOf(check.link)?.run})
      run: await landing.runOf(folder, run),
  };

  /// [land], by pull request, with how many of GitHub's machines its run
  /// holds or waits for, as its [checks] say (S692; [landJobsOf]): those of
  /// GitHub's own jobs, none it skipped, that haven't ended, once it dealt
  /// them. A run lists its first alone while that one runs, and none going
  /// for a moment past its end, till GitHub lists those that need it, as
  /// its runs not [ended] say.
  Future<UnitLand> _jobsRead(
    UnitLand land,
    List<PullCheck> checks, {
    required bool ended,
  }) async {
    final pr = land.pullRequest!;
    final listed = [
      for (final check in checks)
        if (_runOf(check.link) != null) check,
    ];
    final going = listed.where((check) => check.bucket == 'pending').length;
    if (listed.isEmpty ||
        listed.length == 1 && going == 1 ||
        going == 0 && !ended) {
      return land;
    }
    final jobs = listed.where((check) => check.bucket != 'skipping').length;
    if (land.place.project case final project?) _lastJobs[project] = jobs;
    _dealtTo(land, jobs);
    if (pr.going == going && pr.jobs == jobs) return land;
    land = await _pullSaved(
      land,
      (now) => now.copyWith(
        pullRequest: now.pullRequest!.copyWith(jobs: jobs, going: going),
      ),
    );
    if (pr.jobs != jobs) {
      await _ownPull(land, pr.number!, pr.head!, pr.pushedAt!, jobs: jobs);
    }
    landJobsFell?.call();
    return land;
  }

  /// Whether [land]'s pull request, with no run yet, conflicts on GitHub
  /// with its branch, which moved since its head was made (S670), as when one
  /// under it merged before GitHub took it, or someone else put a commit on
  /// its remote (S687; [_tipOnBoth]): GitHub starts no run on one that
  /// conflicts, so it's made again on its branch's tip, and over the lands
  /// ahead of it then. While its branch's tip can't be told, it isn't known
  /// to, and it's asked again in a minute.
  Future<bool> _pullConflicts(UnitLand land) async {
    final place = land.place;
    final head = land.pullRequest!.head!;
    final String? tip;
    try {
      tip = await _tipOnBoth(land);
    } on LandException catch (error) {
      _pullTroubled(land, 'where ${place.branch} is', error);
      return false;
    }
    if (tip == null || tip == land.tip) return false;
    if (_isLine(land)) throw _lineMoved(land, tip);
    if (await landing.squashedOn(place.folder, tip, head) != null) {
      return false;
    }
    await _pullSaved(land, _unmade);
    _log(
      'the pull request of ${_namesOrCommit(land)} is made again: '
      '${place.branch} moved to ${tip.substring(0, 7)} before its CI '
      'started, and GitHub runs none on one that conflicts',
    );
    return true;
  }

  /// [land], by pull request, its commit to make again (S670), as over
  /// other lands: its pull request and its place in the queue kept, and its
  /// patches those its passes named ([_asPassed]).
  static UnitLand _unmade(UnitLand land) => _asPassed(land).copyWith(
    // At its turn, it's under way still.
    phase: land.phase == LandPhase.committing ? LandPhase.checking : land.phase,
    checksOver: const [],
    checkedOn: null,
    pullRequest: land.pullRequest!.copyWith(
      head: null,
      pushedAt: null,
      startedAt: null,
      unstartedWoke: null,
      endedAt: null,
      greenAt: null,
    ),
  );

  /// Has [land], by pull request, made again without [gone], lands it was
  /// made over that left the queue without landing (S670; [_overLeft];
  /// lands.md): its run going or passed, its place kept, its run under way
  /// cancelled first, so none of GitHub's machines runs on what no longer
  /// lands. None of its reads runs meanwhile ([_pullsRead]).
  ///
  /// One that can't be written stops the lands ([_stuck]), as it's still to
  /// make then, and would be tried again at once.
  Future<void> _pullWithout(UnitLand land, List<String> gone) async {
    var ran = false;
    try {
      if (_runsCi(land)) await _pullRunCancelled(land);
      await _locked(() async {
        final now = _open[land.key];
        if (now == null || _commitsStarted(now)) return;
        _pullsFailing.remove(land.key);
        await _saveLand(_unmade(now));
        _log(
          'the pull request of ${_namesOrCommit(land)} is made again: '
          '${wordList(gone)}, which it was made over, left the queue',
        );
      });
      ran = true;
    } finally {
      if (!ran) _stuck = true;
      _pullsRead.remove(land.key);
      await _dispatch();
    }
  }

  /// Has GitHub cancel the run under way of [land]'s pull request (S670);
  /// one that can't be is logged, and ends by itself. A check of its head
  /// here is stopped, and done once nothing of it runs (S885).
  Future<void> _pullRunCancelled(UnitLand land) async {
    if (_isHere(land)) {
      if (_pullChecks[land.key] case final check?) {
        await _headStopped(land, check);
        await check.ended.future;
      }
      return;
    }
    final place = land.place;
    try {
      final checks = await landing.checksOf(
        place.folder,
        land.pullRequest!.number!,
      );
      final runs = {
        for (final check in checks)
          if (check.bucket == 'pending') ?_runOf(check.link)?.run,
      };
      for (final run in runs) {
        await landing.cancelRun(place.folder, run);
      }
    } on LandException catch (error) {
      _log(
        'the CI run of ${_namesOrCommit(land)} couldn\'t be cancelled: '
        '$error',
      );
    }
  }

  /// Ends what runs of [check], of [land]'s head (S885), once, however often
  /// it's asked: what it came to is nobody's from then on.
  Future<void> _headStopped(UnitLand land, _PullCheck check) =>
      check.stop ??= land.worktree == null
      ? Future<void>.value()
      : landing.stop(_checkFiles(land).run);

  /// Logs that [what] of [land]'s couldn't be read for [error], once while
  /// it says the same, read again in a minute (S425).
  void _pullTroubled(UnitLand land, String what, LandException error) {
    if (_pullTrouble[land.key] == error.message) return;
    _pullTrouble[land.key] = error.message;
    _log(
      '$what, of ${_namesOrCommit(land)}, couldn\'t be read: $error; read '
      'again in a minute',
    );
  }

  /// [land], open, written changed by [change] from where it stands now
  /// (S425), within the units' lock: one by pull request waits in the
  /// queue as its pull request is read, so a move may have moved it since.
  ///
  /// Throws [_Ended] for one no longer open.
  Future<UnitLand> _pullSaved(
    UnitLand land,
    UnitLand Function(UnitLand now) change,
  ) => _locked(
    () async => _saveLand(change(_open[land.key] ?? (throw const _Ended()))),
  );

  /// The run of a check's [link] on GitHub, `…/actions/runs/<run>/job/…`:
  /// its id and its URL; null for none.
  static ({String run, String url})? _runOf(String link) {
    final found = RegExp(r'^(.*/actions/runs/(\d+))').firstMatch(link);
    return found == null ? null : (run: found[2]!, url: found[1]!);
  }

  /// [land]'s units' names, or `your commit` for yours (S425).
  String _namesOrCommit(UnitLand land) =>
      land.units.isEmpty ? 'your commit' : _landNames(land).join(' ');

  /// [land], by pull request, at its turn, on its branch's tip now (S425;
  /// S620; S670; lands.md: CI runs again at its turn only where what merged
  /// since touches it): as it stands when its run was on that tip, over no
  /// other land. Else its patch is applied three-way there, as a land applies it
  /// ([_rebased]), so one that doesn't apply goes back before its merge.
  ///
  /// It merges with no push and no run, its tip the new one, when two things
  /// hold, each read of trees, never of commits' names or dates:
  /// - what its branch holds now that the tree its CI checked it on doesn't
  ///   ([UnitLand.checkedOn]) touches none of its parts, nor one they read,
  ///   nor one that reads them ([_pullRunsAgain]), and neither its migration
  ///   (S496) nor its generated code (S759) was made again, a tree its run
  ///   never saw. The merges of the lands it was made over are in that tree
  ///   already, so they count for nothing;
  /// - GitHub's squash of its head onto the tip leaves the tree its patch
  ///   does there ([Landing.squashedOn]). It doesn't where its change stands
  ///   beside one of a land it was made over, whose merge is another commit
  ///   than the one under its own: that conflicts, though the tree is the
  ///   one checked; nor where its head holds what its branch hasn't.
  ///
  /// Else it's committed on the tip, and pushed, forced, its CI run
  /// again, and null: it stays under way, GitHub's, ahead of the lands on
  /// its branch it passed before whose merge would have it run once more
  /// ([_heldBack]), till its run passes, and goes back to its member once
  /// it fails ([_pullChecked]). It's asked all of this again then.
  ///
  /// One whose merge was asked, or may have been, goes on to it, unless its
  /// branch moved since and its pull request is open still, as a stop
  /// between its merge's start and the ask leaves it: what was asked of the
  /// tip then is asked of this one.
  ///
  /// The tip is what its branch and its remote both have ([_tipOnBoth]),
  /// read again before it goes on: one that moved meanwhile is asked all of
  /// this too.
  ///
  /// A line of units (S806) merges on the tip it was laid on alone.
  ///
  /// Throws [_CheckFails] for a patch that doesn't apply on the new tip;
  /// [LandException] for a branch gone, git that failed, or a push that
  /// failed; [_LandEnds] for a line whose branch moved; [_MergeUnread] for a
  /// merge to read again.
  Future<UnitLand?> _pullRebased(UnitLand land, List<String> names) async {
    if (land.commit != null || land.movedAt != null) return land;
    final place = land.place;
    final pr = land.pullRequest!;
    if (_commitsStarted(land)) {
      if (await _tipHere(place) == land.tip) return land;
      final seen = await _mergeRead(
        land,
        'the merge of its pull request #${pr.number}',
        () => landing.pullOf(place.folder, '${pr.number}'),
      );
      if (seen?.state != 'OPEN') return land;
      land = await _pullSaved(
        land,
        (each) => each.copyWith(
          commitStartedAt: null,
          pullRequest: each.pullRequest!.copyWith(mergeStartedAt: null),
        ),
      );
    }
    final now = await _tipOnBoth(land);
    // Another's merge to read again goes first ([_toCommit]).
    if (now == null) return null;
    final tip = land.tip!;
    // Checked on the tip itself, over no other land.
    if (now == tip && (land.checkedOn ?? tip) == tip) return land;
    if (_isLine(land)) throw _lineMoved(land, now);
    final changed = await landing.changed(
      place.folder,
      land.checkedOn ?? tip,
      now,
    );
    final again =
        changed.isNotEmpty &&
        _pullRunsAgain(
          land,
          _partsTouched(_partPaths(place), changed).toSet(),
        );
    final ({
      String path,
      List<String> threeWay,
      List<String> trees,
      List<RemadePatch?> remade,
    })
    prepared;
    try {
      prepared = await worktrees.prepareLand(
        place.folder,
        land.worktree!,
        names,
        now,
        land.patches,
        generators: _generatorsOf(place.project),
      );
    } on ReviewWorktreeException catch (error) {
      throw await _unapplied(await _saveLand(land.copyWith(tip: now)), error);
    }
    final madeAgain = RemadePatch.wereMade(prepared.remade);
    land = await _keptRemade(
      land,
      names,
      prepared.path,
      now,
      prepared.trees,
      prepared.remade,
    );
    try {
      await _refusePinned(land, prepared.path, now, prepared.trees);
    } on _CheckFails {
      await _saveLand(land.copyWith(tip: now));
      rethrow;
    }
    final moved = 'from ${tip.substring(0, 7)} to ${now.substring(0, 7)}';
    if (!again && madeAgain == null) {
      final squashed = await landing.squashedOn(place.folder, now, pr.head!);
      if (squashed == await landing.stagedTree(prepared.path)) {
        // Asked again on the tip it was asked on, it said so then.
        if (now != tip) {
          _log(
            'the land of ${_namesOrCommit(land)} merges as its run passed: '
            '${changed.isEmpty ? '${place.branch} moved since, $moved, by what its run was on already' : 'what merged on ${place.branch} since its run, $moved, touches no part of its own, nor one they read, nor one that reads them'}',
          );
        }
        final ready = await _saveLand(
          _appliedThreeWay(land, prepared.threeWay).copyWith(tip: now),
        );
        return await _tipOnBoth(ready) == now
            ? ready
            : _pullRebased(ready, names);
      }
    }
    final head = await landing.commit(
      prepared.path,
      _entriesOf(land).first.message,
      empty: _holdsNothing(_entriesOf(land)),
    );
    // Written before its push, which a stop between the two makes again
    // ([_pullsToMake]), as nothing else pushes it meanwhile.
    _pullsRead.add(land.key);
    try {
      land = await _saveLand(
        _appliedThreeWay(land, prepared.threeWay).copyWith(
          tip: now,
          checksOver: const [],
          checkedOn: now,
          phase: LandPhase.checking,
          rechecks: (land.rechecks ?? 0) + 1,
          pullRequest: pr.copyWith(
            head: head,
            pushedAt: null,
            startedAt: null,
            unstartedWoke: null,
            endedAt: null,
            greenAt: null,
            mergeStartedAt: null,
          ),
        ),
      );
      land = await _pullPushed(land);
      await _ownPull(
        land,
        pr.number!,
        head,
        land.pullRequest!.pushedAt!,
        jobs: pr.jobs,
      );
    } finally {
      _pullsRead.remove(land.key);
    }
    _log(
      'the land of ${_namesOrCommit(land)} '
      '${_isHere(land) ? 'is checked here' : 'runs its CI on GitHub'} again: '
      '${now == tip ? '${place.branch} doesn\'t hold all its run was on' : '${place.branch} moved since its run, $moved'}'
      '${again
          ? ''
          : madeAgain != null
          ? ', and $madeAgain'
          : ', and GitHub wouldn\'t squash it there as it was checked'}',
    );
    return null;
  }

  /// [land], by pull request, ready to merge (S425): refused while
  /// [holder]'s index stages changes to its files, those its head changes
  /// on the tip it was pushed on, which may be older than its tip now
  /// (S620; [_pullRebased]), as a land's commit is.
  ///
  /// Throws [LandException] saying why nothing was merged.
  Future<void> _mergeReady(UnitLand land, String? holder) async {
    if (holder == null) return;
    final head = land.pullRequest!.head!;
    final (:changed, :already) = await landing.alreadyIn(
      holder,
      from:
          (_isLine(land)
              ? null
              : await landing.parentOf(land.place.folder, head)) ??
          land.tip!,
      to: head,
    );
    if (await landing.staged(holder, [
      for (final path in changed)
        if (!already.contains(path)) path,
    ])) {
      throw LandException(
        '$holder\'s index holds staged changes to its files, so nothing '
        'was merged: commit or unstage them, then land again',
      );
    }
  }

  /// [reading], of [land]'s merge once it was asked (S425): one that fails
  /// is logged, and read again in a minute ([_mergeUnread]).
  ///
  /// Throws [_MergeUnread] for one to read again.
  Future<T> _mergeRead<T>(
    UnitLand land,
    String what,
    Future<T> Function() reading,
  ) async {
    try {
      return await reading();
    } on LandException catch (error) {
      _pullTroubled(land, what, error);
      _mergeUnread.add(land.key);
      throw const _MergeUnread();
    }
  }

  /// [land], by pull request, its merge's start written ([_mergeReady],
  /// [_stillToLand]), merged on GitHub (S425; lands.md: each merge is one
  /// squashed commit with the unit's message): merged squashed, its
  /// commit's message its own, its head still the one its CI passed on,
  /// unless it reads as merged already, as a restart after the ask finds
  /// it. Then its merge fetched, its commit and its entry's that merge,
  /// which its branch moves to from where it is here, its tip then: what
  /// someone else put on the remote just before it comes here under it
  /// (S687). A read of GitHub or a fetch that fails once the merge was
  /// asked leaves it committing, read again in a minute ([_mergeUnread]):
  /// it may have merged. A line of units (S806) merges with its commits
  /// kept, each entry's its own of them ([_keptCommits]). GitHub takes no
  /// word of the commit it's merged on, so where its branch is there is read
  /// once more just before, and you're woken with what came under it all the
  /// same, which its checks never ran over.
  ///
  /// Throws [LandException] for one that didn't merge, or whose branch here
  /// holds a commit its merge doesn't; [_LandEnds] for a line whose branch
  /// moved; [_MergeUnread] for one to read again.
  Future<UnitLand> _merged(UnitLand land) async {
    final place = land.place;
    final pr = land.pullRequest!;
    final number = pr.number!;
    Future<T> read<T>(String what, Future<T> Function() reading) =>
        _mergeRead(land, what, reading);

    var seen = await read(
      'the merge of its pull request #$number',
      () => landing.pullOf(place.folder, '$number'),
    );
    LandException? refused;
    if (seen?.state == 'OPEN') {
      final [subject, ...body] = _entriesOf(land).first.message.split('\n');
      if (_isLine(land)) {
        final there = await read(
          'where ${place.branch} is',
          () => landing.remoteTipOf(place.folder, place.branch),
        );
        if (there == null) {
          throw LandException('${place.branch} isn\'t on its remote now');
        }
        if (there != land.tip) throw _lineMoved(land, there);
      }
      try {
        if (_isLine(land)) {
          await landing.mergeKept(place.folder, number, head: pr.head!);
        } else {
          await landing.mergePull(
            place.folder,
            number,
            subject: subject,
            body: body.join('\n').trim(),
            head: pr.head!,
          );
        }
      } on LandException catch (error) {
        refused = error;
      }
      // Merged all the same, its answer lost, it reads as merged.
      seen = await read(
        'the merge of its pull request #$number',
        () => landing.pullOf(place.folder, '$number'),
      );
    }
    final merged = seen?.merged;
    if (seen != null &&
        seen.state == 'OPEN' &&
        refused != null &&
        _isHere(land)) {
      final open = seen;
      if (await read(
            'where ${pr.branch} is',
            () => _headMoved(land, open),
          )
          case final moved?) {
        throw moved;
      }
      if (await read(
        'whether GitHub lets its pull request #$number merge',
        () => landing.isBlocked(place.folder, number),
      )) {
        await _mergeRefused(land, open);
      }
    }
    if (seen?.state != 'MERGED' || merged == null) {
      throw LandException(
        'its pull request #$number didn\'t merge'
        '${refused == null ? ', ${seen?.state.toLowerCase() ?? 'gone'} on GitHub' : ': ${refused.message}'}',
      );
    }
    // What another land was bringing here as the merge was asked comes
    // first; none brings any since ([_mergesOn]).
    await _branchMoveOf(land);
    await read(
      'the fetch of its merge',
      () => landing.fetch(place.folder, place.branch),
    );
    _pullTrouble.remove(land.key);
    final here = await _tipHere(place);
    final follows =
        here != merged && await landing.leadsTo(place.folder, here, merged);
    if (!follows && !await landing.holds(place.folder, place.branch, merged)) {
      throw LandException(
        'it merged on GitHub as ${merged.substring(0, 7)}, but '
        '${place.branch} here, at ${here.substring(0, 7)}, holds what '
        '${place.branch} there hasn\'t, so it didn\'t follow the merge',
      );
    }
    UnitLand mergedAs(List<LandEntry> entries) => _withEntries(
      land.copyWith(commit: merged, tip: follows ? here : land.tip),
      entries,
    );
    if (!_isLine(land)) {
      return _saveLand(
        mergedAs([
          for (final entry in _entriesOf(land)) entry.copyWith(commit: merged),
        ]),
      );
    }
    final (:kept, :others) = await _keptCommits(land, merged);
    if (others.isEmpty) return _saveLand(mergedAs(kept));
    return _stepWake(
      mergedAs(kept),
      'merged on GitHub over ${wordList(others)}, which came onto '
          '${place.branch} as it merged: its checks never ran over '
          '${others.length == 1 ? 'it' : 'them'}',
      '',
    );
  }

  /// Has [land], whose head passed its checks here, wait where its branch's
  /// protection on GitHub refused its merge, [seen] its pull request (S885;
  /// lands.md): nothing of it started, asked again each minute, and merged
  /// once GitHub lets it in, its checks never run again for it. Its
  /// coordinator is woken once, as it's refused a second time, since GitHub
  /// may take a moment to count a status it was just told.
  ///
  /// Throws [_MergeUnread], always.
  Future<Never> _mergeRefused(UnitLand land, PullNow seen) async {
    final pr = land.pullRequest!;
    final wakes = pr.refusedAt != null && !(pr.refusedWoke ?? false);
    final waits = land.copyWith(
      commitStartedAt: null,
      pullRequest: pr.copyWith(
        mergeStartedAt: null,
        refusedAt: pr.refusedAt ?? _now().toUtc(),
        refusedWoke: wakes ? true : pr.refusedWoke,
      ),
    );
    if (wakes) {
      final branch = land.place.branch;
      await _stepWake(
        waits,
        'waits to merge: its checks passed here, and GitHub was told so, but '
            '$branch\'s protection there keeps its pull request out. If it '
            'takes ${Landing.gateJob} from GitHub Actions alone, the owner '
            'sets it to any source, under Require status checks to pass in '
            'the repository\'s settings. It merges by itself then, its checks '
            'not run again · its pull request ${seen.url}',
        '',
      );
    } else {
      await _saveLand(waits);
    }
    _mergeUnread.add(land.key);
    throw const _MergeUnread();
  }

  /// [land]'s entries, a line's (S806), each with the commit GitHub made of
  /// it as it merged as [merged], its last: GitHub gives each a new id, and
  /// leaves out one that changes nothing, so each is found by its order and
  /// its patch among those that came since the tip it was laid on, never by
  /// its place alone. And the [others] that came, no unit's, each as
  /// `1a2b3c4 docs: Theirs`.
  ///
  /// Throws [LandException] for one that didn't come, which stops the land
  /// before its branch follows: none is told it landed as another's commit.
  Future<({List<LandEntry> kept, List<String> others})> _keptCommits(
    UnitLand land,
    String merged,
  ) async {
    final folder = land.place.folder;
    final tip = land.tip!;
    final sent = await landing.patchIdsOf(folder, tip, land.pullRequest!.head!);
    final came = await landing.lineOf(folder, tip, merged);
    final ids = await landing.patchIdsOf(folder, tip, merged);
    final entries = _entriesOf(land);
    // Those of no message of its own, first of all what a refusal says.
    final own = {
      for (final entry in entries) entry.message.split('\n').first,
    };
    final foreign = [
      for (final each in came)
        if (!own.contains(each.subject)) _namedCommit(each),
    ];
    final kept = <LandEntry>[];
    var at = 0;
    for (final entry in entries) {
      final id = sent[entry.made];
      while (at < came.length && ids[came[at].commit] != id) {
        at++;
      }
      if (at == came.length) {
        throw LandException(
          'it merged on GitHub as ${merged.substring(0, 7)}'
          '${foreign.isEmpty ? '' : ' over ${wordList(foreign)}, which came '
                    'onto ${land.place.branch} as it merged: its checks never '
                    'ran over ${foreign.length == 1 ? 'it' : 'them'}'}, but '
          'of the ${came.length} commits that came, for ${_unitsIn(land)}, '
          'none is ${_units[entry.unit]?.name ?? '#${entry.unit}'}\'s in its '
          'order, so ${land.place.branch} didn\'t follow the merge',
        );
      }
      kept.add(entry.copyWith(commit: came[at++].commit));
    }
    final commits = {for (final entry in kept) entry.commit};
    return (
      kept: kept,
      others: [
        for (final each in came)
          if (!commits.contains(each.commit)) _namedCommit(each),
      ],
    );
  }

  /// [commit] as `1a2b3c4 docs: Theirs`.
  static String _namedCommit(CommitOfLine commit) =>
      '${commit.commit.substring(0, 7)} ${commit.subject}';

  /// Closes [land]'s pull request once it ended failed, unmerged, when it
  /// lands your own commits alone (S425): your next commit is a land of
  /// its own, on a branch of its own, so none reuses it. A unit's stays
  /// for its next land.
  Future<void> _closeFailedCommit(UnitLand land) async {
    final number = land.pullRequest?.number;
    if (number == null ||
        land.movedAt != null ||
        _entriesOf(land).any((entry) => entry.unit != null)) {
      return;
    }
    try {
      await landing.closePull(land.place.folder, number);
      _log('closed pull request #$number of your commit');
    } on Object catch (error) {
      _log('could not close pull request #$number of your commit: $error');
    }
  }

  /// How many of a failed check's last lines the findings that give its
  /// unit back and its split's wake carry (S227; S240), of its log, and
  /// of its runner's output too where that's apart (S281).
  static const findingLines = 40;

  /// What a check that failed said, for the findings that give its unit
  /// back and its split's wake (S227; S240): its log's last lines, what
  /// the check printed, a format, changelog, `pub get` or analyze failure
  /// among them, and under a guard, the guard's summary and its digest of
  /// the failing tests, as each step's guard writes them to the check's
  /// output (S537); then, where the check's [run] kept its output apart
  /// from its log, as on another machine, that output's last lines, but
  /// for those the log's already show.
  ///
  /// The lines land [key]'s check says of its steps are left out, and
  /// for tests that failed again, the log's lines are their rerun's,
  /// [logged] (S469).
  static Future<String> _failingLines(
    String log,
    LandFiles run,
    String key, {
    String? logged,
  }) async {
    final String ran;
    if (logged == null) {
      ran = withoutStepLines(await Landing.lastLines(log, findingLines), key);
    } else {
      final lines = const LineSplitter().convert(logged.trim());
      ran = lines.skip(max(0, lines.length - findingLines)).join('\n');
    }
    return _withOutputLines(ran, log, run, key);
  }

  /// [logged], a check's failing lines, then the last lines of [run]'s
  /// output that they don't show, when it's apart from [log] (S240; S281),
  /// but for those land [key]'s check says of its steps (S469).
  static Future<String> _withOutputLines(
    String logged,
    String log,
    LandFiles run,
    String key,
  ) async {
    if (run.output == log) return logged;
    final shown = logged.split('\n').toSet();
    final output = withoutStepLines(
      await Landing.lastLines(run.output, findingLines),
      key,
    ).split('\n').where((line) => line.isNotEmpty && !shown.contains(line));
    return [?logged.isEmpty ? null : logged, ...output].join('\n');
  }

  /// [log]'s text, a land's check's, as it ended (S469); none for a log
  /// that's gone.
  static Future<String> _logText(String log) async {
    try {
      return await File(log).readAsString();
    } on FileSystemException {
      return '';
    }
  }

  /// What a land at [place] whose check ended with [exit] says of it
  /// (S469; [LandStepsRan.failedWords]), its project's check named as its
  /// team's own where that's what it is.
  static String _failedWords(LandPlace place, LandStepsRan steps, int exit) =>
      steps.failedWords(exit, project: _projectCheck(place));

  /// A land's project's check at [place], as its words name it: its team's own
  /// where that's what it is.
  static String _projectCheck(LandPlace place) =>
      place.team == null ? 'the project\'s check' : 'its team\'s check';

  /// [land] with the flakes its check [steps] ran into recorded (S469;
  /// SPEC §19, *A check that fails on tests alone*): each test whose part's
  /// tests ran again in their company and passed then, its first failure
  /// a flake, written with the land, before any commit, and you woken with
  /// each, to brief its own unit at its cause. Each part's first run's
  /// output is kept beside its worktree, `flake-<key>.<attempt>.<part>.log`,
  /// apart from its rerun's, and stays once the land's own files go; a
  /// part's tests that stop at their first failure, their rest running
  /// after (S487), keep each later run that failed as
  /// `flake-<key>.<attempt>.<part>.<n>.log`, from 2. A
  /// check's flakes are written once: none again for a check whose own
  /// were, nor for a land whose units aren't still passed, given back or
  /// dropped as it checked.
  ///
  /// Throws [_Stopped] once the units close, and [_Forgotten] once its
  /// chat's delete began, or once its row went.
  Future<UnitLand> _withFlakes(
    UnitLand land,
    List<String> names,
    LandStepsRan steps,
    String log,
  ) async {
    final attempt = land.rechecks ?? 0;
    final passed = [
      for (final rerun in steps.reruns)
        if (rerun.passed && rerun.failing.isNotEmpty) rerun,
    ];
    if (passed.isEmpty ||
        !_stillPassed(land) ||
        (land.flakes ?? const <LandFlake>[]).any(
          (flake) => flake.attempt == attempt,
        )) {
      return land;
    }
    final worktree = '${land.worktree}/';
    return _flakesOf(
      land,
      names,
      await _flakesKept(land, log.substring(0, log.lastIndexOf('/')), [
        for (final rerun in passed)
          (
            firstRun: rerun.first,
            flakes: [
              for (final test in rerun.failing)
                (
                  part: rerun.part,
                  file: test.file.startsWith(worktree)
                      ? test.file.substring(worktree.length)
                      : test.file,
                  name: test.name,
                  lines: rerun.failureOf(test),
                ),
            ],
          ),
      ]),
    );
  }

  /// [land], by pull request, with the flakes the jobs of [checks]' runs on
  /// GitHub kept recorded, and you woken with each (S619), as a check
  /// here's are ([_withFlakes]); once for each of its CI's runs, a run
  /// again at its turn its own.
  ///
  /// Throws [LandException] when GitHub can't be read, [_Ended] for a land
  /// no longer open, and as [_flakesWritten] does.
  Future<UnitLand> _withPullFlakes(
    UnitLand land,
    List<String> names,
    List<PullCheck> checks,
  ) async {
    final attempt = land.rechecks ?? 0;
    if (!_stillPassed(land) ||
        (land.flakes ?? const <LandFlake>[]).any(
          (flake) => flake.attempt == attempt,
        )) {
      return land;
    }
    final runs = {
      for (final check in checks)
        if (_runOf(check.link) case (:final run, url: _)) run,
    };
    final kept = [
      for (final run in runs)
        for (final job in await landing.flakesOf(land.place.folder, run))
          if (job.flakes.isNotEmpty) job,
    ];
    if (kept.isEmpty) return land;
    final worktree = land.worktree!;
    final flakes = await _flakesKept(
      land,
      worktree.substring(0, worktree.lastIndexOf('/')),
      kept,
    );
    return _flakesOf(land, names, flakes);
  }

  /// [land] with [flakes] recorded, and you woken with each
  /// ([_flakesWritten]): one by pull request as it stands now, since it waits
  /// in the queue as its checks are read, and a move may have moved it.
  ///
  /// Throws [_Ended] for one no longer open, and as [_flakesWritten] does.
  Future<UnitLand> _flakesOf(
    UnitLand land,
    List<String> names,
    List<LandFlake> flakes,
  ) => land.pullRequest == null
      ? _flakesWritten(land, names, flakes)
      : _locked(
          () async => _flakesWritten(
            _open[land.key] ?? (throw const _Ended()),
            names,
            flakes,
          ),
        );

  /// The flakes of [land]'s check that [runs] ran into, a run of a part's
  /// tests each, as the land records them (S469; [_withFlakes]), each
  /// run's output kept in [folder].
  Future<List<LandFlake>> _flakesKept(
    UnitLand land,
    String folder,
    List<PullFlakes> runs,
  ) async {
    if (_closed) throw const _Stopped();
    if (_isForgotten(land)) throw const _Forgotten();
    final attempt = land.rechecks ?? 0;
    final flakes = <LandFlake>[];
    final ofPart = <String, int>{};
    for (final run in runs) {
      final part = run.flakes.first.part;
      final n = ofPart[part] = (ofPart[part] ?? 0) + 1;
      final kept =
          '$folder/flake-${land.key}.$attempt.$part'
          '${n == 1 ? '' : '.$n'}.log';
      await File(kept).writeAsString(run.firstRun);
      for (final flake in run.flakes) {
        flakes.add(
          LandFlake(
            attempt: attempt,
            partName: flake.part,
            file: flake.file,
            name: flake.name,
            lines: flake.lines,
            log: kept,
          ),
        );
      }
    }
    return flakes;
  }

  /// [land] written with [flakes] beside those it had, and you woken with
  /// each, in one transaction (S469; [_withFlakes]).
  ///
  /// Throws [_Forgotten] once its row went.
  Future<UnitLand> _flakesWritten(
    UnitLand land,
    List<String> names,
    List<LandFlake> flakes,
  ) async {
    final recorded = land.copyWith(flakes: [...?land.flakes, ...flakes]);
    final at = _now().toUtc();
    final written = await withSession(
      (session) => session.db.transaction((transaction) async {
        final row = await _writeByKey(
          session,
          recorded,
          transaction: transaction,
        );
        if (row == null) return null;
        return (
          row: row,
          owed: await _insertLines(session, [
            for (final flake in flakes)
              _lineRow(row, (
                chatId: land.coordinatorChatId,
                line: _flakeWords(
                  _isLine(row) ? [_unitsIn(row)] : names,
                  flake,
                ),
                wakes: true,
              ), at),
          ], transaction: transaction),
        );
      }),
    );
    if (written == null) throw const _Forgotten();
    if (_open.containsKey(written.row.key)) {
      _open[written.row.key] = written.row;
    }
    _keep(written.owed);
    _log(
      'the land of ${names.join(' ')} went on past '
      '${flakes.length == 1 ? 'a flake' : '${flakes.length} flakes'}: '
      '${wordList([for (final flake in flakes) '${flake.partName}\'s ${flake.file}'])}',
    );
    return written.row;
  }

  /// Your wake for [flake], a test the land of [names] ran again that
  /// passed then (S469).
  static String _flakeWords(List<String> names, LandFlake flake) => [
    'flake in the land of ${names.join(' ')}: the ${flake.partName} '
        'part\'s ${flake.file}'
        '${flake.name.isEmpty ? ', as it loaded,' : ', "${flake.name}",'} '
        'failed, then passed as its tests ran once more in their company, '
        'so the land went on · its first run\'s log ${flake.log}',
    if (flake.lines.isNotEmpty) flake.lines,
  ].join('\n');

  /// The checks of land [key] at [place] whose patches touch [paths]
  /// (S227): one, the script that runs its project's check, with
  /// [project], then each part's check and its tests that one of them is
  /// in, of [only] alone when given, in the order the settings give them,
  /// a step at a time, its tests that fail alone running once more in
  /// their company (S469; [landStepsScript]), each under its part's guard
  /// words, else those it's started with ([_guardEnvironment]; S537); none
  /// for no step. With [every], each part, whatever [paths] touch (S806).
  /// With [record], it writes what ran as its last act (S885;
  /// [landRecordAt]).
  static List<String> _checksOf(
    LandPlace place,
    List<String> paths,
    String key, {
    Set<String>? only,
    bool project = true,
    bool every = false,
    LandRecordTo? record,
  }) => switch (landStepsOf(
    place,
    paths,
    only: only,
    project: project,
    every: every,
  )) {
    [] => const [],
    final steps => [landStepsScript(key, steps, record: record)],
  };

  /// [land], committing, committed and on its branch, its units landed:
  /// its commits made once, in its worktree, each entry's in turn
  /// ([_committed], S227); the branch moved only from the tip it checked,
  /// unless it holds the last commit already, and only when the index of
  /// the tree that has it stages nothing a sync would keep. Each step's
  /// start and end are written, and recovery runs only those not ended.
  ///
  /// The units' lock holds its rows' writes alone, never its git (S599):
  /// its units are checked and its commits' start written within it, and
  /// from then on its start guards it, as across a restart, so no hold or
  /// drop takes a unit of it ([_landingNow]); its commits and its checks
  /// of the tree that has its branch run after, outside the lock; its
  /// move's start is written within it again, and the branch moved after,
  /// outside; then its units are marked landed within it.
  Future<UnitLand> _landCommitted(UnitLand land, List<String> names) async {
    if (land.movedAt != null) return land;
    final place = land.place;
    final cwd = place.folder;
    final holder = await landing.holderOf(cwd, place.branch);
    if (land.moveStartedAt == null) {
      if ((place.team, place.named) case (final team?, final named?)) {
        if (await _offBranch(
              (name: team, named: named, branch: place.branch),
              cwd,
              holder,
              now: true,
            )
            case final words?) {
          throw LandException('$words, so nothing was committed');
        }
      }
    }
    // By pull request, it merges on GitHub, outside the units' lock, as
    // gh's answer may take a while, once its units are still to land
    // (S425).
    if (land.pullRequest case final pr? when land.commit == null) {
      if (pr.mergeStartedAt == null) {
        await _mergeReady(land, holder);
        // Its units checked and its start written at once, so a drop
        // comes before both or finds it merging ([drop]).
        land = await _locked(() async {
          await _stillToLand(land, 'merged');
          final at = _now().toUtc();
          return _saveLand(
            land.copyWith(
              commitStartedAt: at,
              pullRequest: pr.copyWith(mergeStartedAt: at),
            ),
          );
        });
      }
      land = await _merged(land);
    }
    final tip = land.tip!;
    land = await _locked(() async {
      if (land.moveStartedAt == null && land.pullRequest == null) {
        await _stillToLand(land, 'committed');
      }
      if (land.commit == null && land.commitStartedAt == null) {
        land = await _saveLand(land.copyWith(commitStartedAt: _now().toUtc()));
      }
      // No checker takes a land on its branch till the lands that wait
      // there were tried on its new tip ([_triedOn]); each taken that
      // hasn't read the tip yet tries itself there ([_triesItself]), and
      // reads it once the branch moved ([_tipRead]), as the commits that
      // move it run outside the units' lock (S599).
      _moving[land.key] = land;
      _movesStarted++;
      _branchMoves[land.key] = (land: land, ended: Completer<void>());
      for (final key in _unread) {
        if (_open[key] case final other? when _sameBranch(other, land)) {
          _triesItself[key] = tip;
        }
      }
      return land;
    });
    try {
      if (land.commit == null) land = await _committed(land, names);
      final made = land.commit!;
      // A pull request's index was read before its merge ([_merged]).
      if (land.moveStartedAt == null &&
          holder != null &&
          land.pullRequest == null) {
        // Your own commit's staged files are its already (S227): the files
        // the commit changes, and which of them, read at once (S312).
        final (:changed, :already) = await landing.alreadyIn(
          holder,
          from: tip,
          to: made,
        );
        if (await landing.staged(holder, [
          for (final path in changed)
            if (!already.contains(path)) path,
        ])) {
          throw LandException(
            '$holder\'s index holds staged changes to its files, so '
            'nothing was committed: commit or unstage them, then land '
            'again',
          );
        }
      }
      if (land.moveStartedAt == null) {
        land = await _locked(
          () => _saveLand(land.copyWith(moveStartedAt: _now().toUtc())),
        );
      }
      if (!await landing.holds(cwd, place.branch, made)) {
        if (await landing.move(cwd, place.branch, made, tip) case final now?) {
          throw LandException(
            land.pullRequest == null
                ? '${place.branch} moved while its check ran, from '
                      '${tip.substring(0, 7)} to ${now.substring(0, 7)}, so '
                      'nothing was committed: land again'
                : 'it merged on GitHub as ${made.substring(0, 7)}, but '
                      '${place.branch} moved meanwhile, from '
                      '${tip.substring(0, 7)} to ${now.substring(0, 7)}, so '
                      'it didn\'t follow the merge',
          );
        }
      }
      // Its members' roles read before its last lock, and its review
      // worktrees removed after it (S613).
      final fresh = await _freshOfLanding(land.coordinatorChatId, [
        for (final entry in _entriesOf(land)) ?_units[entry.unit],
      ]);
      final (:saved, :marked) = await _locked(() async {
        final marked = await _markLanded(land.coordinatorChatId, [
          for (final entry in _entriesOf(land))
            if (_units[entry.unit] case final unit?)
              (
                name: unit.name,
                commit: (entry.commit ?? made).substring(0, 7),
                read: _readStepOf(entry),
              ),
        ], fresh: fresh);
        return (
          saved: land = await _saveLand(land.copyWith(movedAt: _now().toUtc())),
          marked: marked,
        );
      });
      await _reviewsGone(land.coordinatorChatId, marked);
      return saved;
    } finally {
      _branchMoves.remove(land.key)?.ended.complete();
    }
  }

  /// Refuses to land [land] once one of its units isn't passed with the
  /// patch it was called with, so nothing is [what], `committed`, or
  /// `merged` by pull request (S425). What each leaves was read as it was
  /// called, and a drop since says what becomes of it ([drop]; S721).
  ///
  /// Throws [LandException] saying which.
  Future<void> _stillToLand(UnitLand land, String what) async {
    for (final entry in _entriesOf(land)) {
      final id = entry.unit;
      if (id == null) continue;
      final current = _units[id]!;
      if (!_landsAs(entry)) {
        throw LandException(
          '${current.name} is ${_statusOf(current)} now, so nothing was '
          '$what',
        );
      }
    }
  }

  /// [land] with its commits made in its worktree (S227), each entry's in
  /// turn, written as it's made: its patch applied alone over the one
  /// before it, the tip for the first, then committed with its message,
  /// as your git commits, its signing and its hooks; one made before a
  /// restart, not written, is the worktree's HEAD, on the one before it.
  /// Its last is the land's commit, which its branch moves to.
  ///
  /// Throws [LandException] with git's words.
  Future<UnitLand> _committed(UnitLand land, List<String> names) async {
    final worktree = land.worktree!;
    var entries = _entriesOf(land);
    for (var at = 0; at < entries.length; at++) {
      if (entries[at].commit != null) continue;
      final before = at == 0 ? land.tip! : entries[at - 1].commit!;
      // Its HEAD, and its repository, which its prepare takes, read at
      // once (S312); else its HEAD alone, as git says why it can't.
      final found = await worktrees.homeWithHead(worktree);
      final head = found?.head ?? await landing.headOf(worktree);
      final String made;
      final empty = _holdsNothing([entries[at]]);
      if (head == before) {
        try {
          await worktrees.prepareLand(
            land.place.folder,
            worktree,
            names,
            before,
            [_appliedOf(entries[at])],
            home: found?.home,
            generators: _generatorsOf(land.place.project),
          );
        } on ReviewWorktreeException catch (error) {
          throw LandException(
            'its commits stopped at ${before.substring(0, 7)}: '
            '${error.message}',
          );
        }
        made = await landing.commit(
          worktree,
          entries[at].message,
          empty: empty,
        );
      } else if (await landing.parentOf(worktree, head) == before) {
        made = head;
      } else {
        throw LandException(
          'its worktree $worktree is at ${head.substring(0, 7)}, not on '
          '${before.substring(0, 7)}, so nothing was committed',
        );
      }
      entries = [...entries]..[at] = entries[at].copyWith(commit: made);
      land = await _saveLand(_withEntries(land, entries));
    }
    return _saveLand(land.copyWith(commit: entries.last.commit));
  }

  /// [land], on its branch, with the tree that has the branch taking its
  /// commit's files, and its index after them, under the index's own lock, as
  /// git writes it (S164; S883): the lock taken with the land's token, written
  /// as taken, the files brought, the paths whose staged changes it keeps
  /// written, the lock renamed over the index, its commit point, then the end
  /// written. A file you changed in the tree without staging it stays as you
  /// have it, and the land goes on: its words name it, told as it ends
  /// ([_landEnded]). A sync that
  /// started and didn't end decides from the lock, never from an entry:
  /// the land's own still there runs it again under it; none, or
  /// another's that goes, means the rename happened, with the paths it
  /// kept as written; one that stays is out loud. A sync that kept any
  /// fails the land, after a restart too.
  ///
  /// Throws [_LandEnds] for an index that didn't take them, or kept your
  /// staged changes to them.
  Future<UnitLand> _landSynced(UnitLand land) async {
    final place = land.place;
    final holder = await landing.holderOf(place.folder, place.branch);
    if (land.syncedAt == null) {
      if (holder == null) return land;
      land = await _synced(land, holder);
    }
    if (land.syncKept case final kept? when kept.isNotEmpty) {
      throw _stoppedAt(
        land,
        '${holder ?? place.folder}\'s index holds staged changes to its files',
        const [],
        kept.join('\n'),
      );
    }
    return land;
  }

  /// [land]'s sync of [holder]'s files and index, from where it stood, to its
  /// end ([_landSynced]).
  ///
  /// Throws [_LandEnds] for an index that didn't take its files.
  Future<UnitLand> _synced(UnitLand land, String holder) async {
    if (land.syncStartedAt == null) {
      land = await _saveLand(land.copyWith(syncStartedAt: _now().toUtc()));
    }
    final String index;
    try {
      index = await landing.indexOf(holder);
    } on LandException catch (error) {
      throw await _unsynced(land, holder, error.message);
    }
    var own = false;
    if (land.syncLock case final token?) {
      switch (await landing.indexLockOf(index, token)) {
        case IndexLock.own:
          own = true;
        case IndexLock.none:
          return _saveLand(land.copyWith(syncedAt: _now().toUtc()));
        case IndexLock.other:
          if (await landing.indexFreed(index)) {
            return _saveLand(land.copyWith(syncedAt: _now().toUtc()));
          }
          throw await _unsynced(land, holder, Landing.lockedWords(index));
      }
    }
    final token = own ? land.syncLock! : _tokenOf(land.key);
    try {
      if (!own) {
        try {
          await landing.takeIndex(index, token);
        } on LandException catch (error) {
          throw await _unsynced(land, holder, error.message);
        }
        land = await _saveLand(land.copyWith(syncLock: token));
      }
      try {
        await landing.syncTree(
          holder,
          index,
          from: land.tip!,
          to: land.commit!,
          keeping: (brought) async {
            final behind = _behindIn(holder, brought, _behind.remove(land.key));
            land = await _saveLand(
              land.copyWith(
                syncKept: brought.kept,
                words: _behindWords(behind),
              ),
            );
          },
        );
      } on LandException catch (error) {
        // Its release written before it lets the lock go, unrenamed.
        land = await _saveLand(
          land.copyWith(syncLock: null, syncKept: null, words: null),
        );
        await landing.releaseIndex(index);
        _log('$holder\'s index didn\'t take ${land.commit}\'s files: $error');
        throw await _unsynced(land, holder, error.message);
      }
    } on _Forgotten {
      // No start takes it up again: the lock it holds, unrenamed, goes
      // with it. It's the land's own however it reads, its token or the
      // new index written into it, as nothing else makes it meanwhile.
      await landing.releaseIndex(index);
      rethrow;
    }
    return _saveLand(land.copyWith(syncedAt: _now().toUtc()));
  }

  /// A token of the own of the land whose key is [key], which its lock on
  /// an index holds, so the land knows that lock is its own (S164):
  /// `ruddr land <key> <16 hex>`.
  static String _tokenOf(String key) => 'ruddr land $key ${newKey()}';

  /// 16 random hex digits (S164): a land's key, which names all it makes
  /// and never repeats, as its row's id may once the row is deleted; a
  /// nightly's too (S473).
  static String newKey() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 8; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  /// What a land on its branch whose [holder]'s index didn't take its files
  /// says, with git's [words] and those files, each a line (S883): what didn't
  /// run, then what to do. Those you changed there are named apart, never among
  /// what git is to bring, which writes over them ([_howToBring]).
  Future<_LandEnds> _unsynced(
    UnitLand land,
    String holder,
    String words,
  ) async {
    var unbrought = (before: const <String>[], yours: const <String>[]);
    try {
      unbrought = await landing.unbroughtOf(
        holder,
        await landing.indexOf(holder),
        from: land.tip!,
        to: land.commit!,
      );
    } on LandException catch (error) {
      _log('could not name the files of ${land.commit}: $error');
    }
    final (:how, :names) = _howToBring(
      land.commit!,
      before: unbrought.before,
      yours: unbrought.yours,
      each: 'bring each there',
    );
    return _stoppedAt(
      land,
      '$holder\'s index didn\'t take its files',
      how,
      [words, ...names].join('\n'),
    );
  }

  /// A land on its branch, stopped at its index as [what] says, before its
  /// push and its after-land script, which don't run: [todo], then each
  /// of them, and [tail].
  _LandEnds _stoppedAt(
    UnitLand land,
    String what,
    List<String> todo,
    String tail,
  ) {
    final place = land.place;
    final skipped = [
      if (place.push.isNotEmpty) 'it wasn\'t pushed',
      if (place.after != null) 'its after-land script didn\'t run',
    ];
    final steps = [
      ...todo,
      if (place.push.isNotEmpty) 'push it',
      if (place.after != null) 'run it',
    ];
    return _LandEnds(
      'landed as ${land.commit!.substring(0, 7)}, but $what'
      '${skipped.isEmpty ? '' : ', so ${wordList(skipped)}'}'
      '${steps.isEmpty ? '' : ': ${steps.join(', then ')}'}',
      tail,
    );
  }

  /// Removes [land]'s worktree and its check's files, and those of the
  /// lands before it of any of its units that failed, kept for you till
  /// one of their units landed or was dropped ([_isCleared]): safe to
  /// repeat.
  Future<void> _landCleared(UnitLand land, List<String> names) async {
    final failed = await _failedLandsOf(
      land.coordinatorChatId,
      land.units.toSet(),
      before: land.id,
    );
    for (final each in [
      for (final before in failed)
        if (_isCleared(before)) before,
      land,
    ]) {
      await _removeLand(each, each == land ? names : _landNames(each));
      // A line's, once its units land another way (S806).
      if (each != land &&
          each.pullRequest?.number != land.pullRequest?.number) {
        await _closeLine(each);
      }
    }
  }

  /// Closes [land]'s pull request, a line's that no land of it goes on with
  /// (S806), its runs under way cancelled first, while it's open: taken out
  /// of the queue, or failed, and one of its units landed another way. What
  /// fails is logged.
  Future<void> _closeLine(UnitLand land) async {
    final number = land.pullRequest?.number;
    if (!_isLine(land) || number == null) return;
    final folder = land.place.folder;
    try {
      if ((await landing.pullOf(folder, '$number'))?.state != 'OPEN') return;
      await _pullRunCancelled(land);
      await landing.closePull(folder, number);
      _log('closed pull request #$number of ${_landNamed(land)}');
    } on Object catch (error) {
      _log(
        'could not close pull request #$number of ${_landNamed(land)}: $error',
      );
    }
  }

  /// What dropped unit [unit] made goes (S177), as a land takes it from a
  /// unit it lands ([_markLanded], [_landCleared]): its review worktree,
  /// and each failed land of it, with all it made for its check. What
  /// fails is logged, and left for the next start ([_isLeftover]).
  Future<void> _clearOf(TeamUnit unit) async {
    try {
      if (agents.chat(unit.coordinatorChatId) case final coordinator?) {
        await worktrees.remove(
          (await _placeOf(coordinator, checked: false)).folder,
          unit.name,
        );
      }
      for (final land in await _failedLandsOf(unit.coordinatorChatId, {
        unit.id!,
      })) {
        await _removeLand(land, _landNames(land));
      }
    } on Object catch (error) {
      _log('could not clear what ${unit.name} made: $error');
    }
  }

  /// The failed lands of coordinator chat [teamId]'s team, before the land
  /// whose id is [before] when given, of any of [units] and with a
  /// worktree still, as what they made for their checks waits for one of
  /// their units to land or be dropped: found by the index of the lands'
  /// entries (S605), never by reading the team's lands' rows.
  Future<List<UnitLand>> _failedLandsOf(
    int teamId,
    Set<int> units, {
    int? before,
  }) async {
    if (units.isEmpty) return const [];
    return withSession((session) async {
      final lands = {
        for (final entry in await LandEntryIndex.db.find(
          session,
          where: (t) => before == null
              ? t.unit.inSet(units)
              : t.unit.inSet(units) & (t.landId < before),
        ))
          entry.landId,
      };
      if (lands.isEmpty) return const <UnitLand>[];
      return UnitLand.db.find(
        session,
        where: (t) =>
            t.id.inSet(lands) &
            t.coordinatorChatId.equals(teamId) &
            t.phase.equals(LandPhase.failed) &
            t.worktree.notEquals(null),
        orderBy: (t) => t.id,
      );
    });
  }

  /// Removes [land]'s worktree and its check's files, of its units
  /// [names], if any: each is named by its key beside it ([_checkFiles];
  /// ReviewWorktrees.removeLand).
  Future<void> _removeLand(UnitLand land, List<String> names) async {
    if (land.worktree == null) return;
    if (_pullChecks[land.key] case final check?) {
      await _headStopped(land, check);
    }
    await worktrees.removeLand(land.place.folder, land.key, names);
  }

  /// [land] pushed as its settings say, once: a push not ended pushes
  /// again, as git takes the same commit as done.
  ///
  /// Throws [_LandEnds] for a push that failed.
  Future<UnitLand> _landPushed(UnitLand land) async {
    final place = land.place;
    if (place.push.isEmpty || land.pushedAt != null) return land;
    if (land.pushStartedAt == null) {
      land = await _saveLand(land.copyWith(pushStartedAt: _now().toUtc()));
    }
    final words = await landing.push(
      place.folder,
      place.branch,
      place.push,
      land.commit!,
    );
    if (words != null) {
      throw _LandEnds(
        'landed as ${land.commit!.substring(0, 7)}, but its push failed, so '
        'its after-land script didn\'t run: push it, then run it',
        words,
      );
    }
    return _saveLand(land.copyWith(pushedAt: _now().toUtc()));
  }

  /// [land] with its project's after-land script run in its folder for
  /// each of its commits in turn, handed the commit and its unit (S227),
  /// or, for a land from before S227, once, handed its commit and its
  /// units; each at most once: its runner's status is its end, a runner
  /// still holding its lock is waited for, after a restart too, and one
  /// that ended with no status is said, never run again.
  ///
  /// Throws [_LandEnds] for a script that failed, that its coordinator
  /// stopped (S905), or whose outcome is unknown.
  Future<UnitLand> _landAfter(UnitLand land, List<String> names) async {
    final after = land.place.after;
    if (after == null || land.afterEndedAt != null) return land;
    final runs = land.entries == null
        ? [(commit: land.commit!, names: names)]
        : [
            for (final entry in land.entries!)
              (
                commit: entry.commit ?? land.commit!,
                names: [?_units[entry.unit]?.name],
              ),
          ];
    for (var at = land.afterRuns ?? 0; at < runs.length; at++) {
      final (:commit, names: theirs) = runs[at];
      final files = _afterFiles(land, at);
      final short = commit.substring(0, 7);
      if (land.afterStartedAt == null) {
        land = await _saveLand(land.copyWith(afterStartedAt: _now().toUtc()));
        await landing.start(land.place.folder, '$after "\$@"', [
          commit,
          ...theirs,
        ], files);
      }
      final (:ran, :stopped) = await _runEnded(
        land,
        files,
        (since) =>
            'landed as $short, but its after-land script says nothing new '
            'since $since',
      );
      if (stopped) {
        throw _LandEnds(
          'landed as $short · its after-land script was stopped · its log '
          '${files.output}',
        );
      }
      if (ran == null) {
        throw _LandEnds(
          'landed as $short · its after-land script\'s outcome is unknown '
          'after a restart',
        );
      }
      if (ran.exit != 0) {
        throw _LandEnds(
          'landed as $short · its after-land script failed with exit '
          '${ran.exit} · its log ${files.output}',
          ran.tail,
        );
      }
      land = await _saveLand(
        land.copyWith(afterStartedAt: null, afterRuns: at + 1),
      );
      for (final path in [files.output, files.status, files.lock]) {
        await _deleteIfThere(path);
      }
    }
    return _saveLand(land.copyWith(afterEndedAt: _now().toUtc()));
  }

  /// Ends [land], landed unless [failed] says what failed: its row ended,
  /// landed with the after-steps of the parts its commits touch to run
  /// (S227); then, once committed, what waits for its land starts, or is
  /// held when the rest of it failed, for you to release; a landed unit's
  /// after-steps run
  /// ([_runSteps]); a failure wakes the coordinator, its row ending in the
  /// transaction of that wake, so it goes once.
  ///
  /// Throws [_Stopped] once the units close, and [_Forgotten] once its
  /// chat's delete began, so it's let go.
  Future<void> _landEnded(
    UnitLand land,
    ({String words, String tail})? failed,
  ) async {
    if (_closed) throw const _Stopped();
    if (_isForgotten(land)) throw const _Forgotten();
    final units = [for (final id in land.units) ?_units[id]];
    final names = [for (final unit in units) unit.name];
    final committed = land.movedAt != null;
    if (failed == null) {
      final steps = await _stepsOf(land);
      // Before its end is written, so a stop between hands them on as the
      // land ends again.
      await _locked(
        () => _releaseHeldUntil(land.coordinatorChatId, [
          for (final unit in units)
            if (_units[unit.id]?.status == UnitStatus.landed) unit,
        ]),
      );
      final ended = land.copyWith(
        phase: LandPhase.landed,
        endedAt: _now().toUtc(),
        steps: steps.isEmpty ? null : steps,
        stepsRun: steps.isEmpty ? null : 0,
      );
      // What stays as you changed it is yours to settle ([_synced]).
      switch (land.words) {
        case null:
          await _saveLand(ended);
        case final stays:
          await _endedTelling(
            units,
            ended,
            'landed as ${land.commit!.substring(0, 7)} · $stays',
          );
      }
      _open.remove(land.key);
      _uncount(land.key);
      if (steps.isNotEmpty) _stepping[ended.key] = ended;
      await _afterLandEnded(land.coordinatorChatId, units, hold: false);
      _runSteps();
      return;
    }
    final stays = land.words ?? _behindWords(_behind.remove(land.key));
    final words = [failed.words, ?stays].join(' · ');
    final tail = failed.tail;
    final held = committed
        ? await _afterLandEnded(land.coordinatorChatId, units, hold: true)
        : const <String>[];
    final waiting = held.join(' ');
    final ended = land.copyWith(
      phase: LandPhase.failed,
      endedAt: _now().toUtc(),
      words: words,
    );
    // Your own commit's alone: it wakes you on no unit's step (S227).
    if (_entriesOf(land).every((entry) => entry.unit == null)) {
      await _endedTelling(
        units,
        ended,
        '$words${committed ? '' : ' · its files stay staged'}'
        '${tail.isEmpty ? '' : '\n$tail'}',
      );
      return;
    }
    await _landWake(
      units,
      ended,
      // A land that committed nothing ends its units' asks with it.
      ends: committed ? null : words,
      [
        words,
        if (held.isNotEmpty)
          '$waiting ${held.length > 1 ? 'wait' : 'waits'} for its land, '
              'held: ruddr unit release $waiting',
        // Not landed, each is still passed: its findings give it back to
        // its member (S110).
        if (!committed && !_isLine(land))
          'ruddr unit findings ${names.join(' or ')} gives it back',
      ].join(' · '),
      tail,
    );
    // Failed with a unit landed, its commit's, or dropped while it ran, it
    // keeps nothing for you (S177): what it and that unit's failed lands
    // made goes, as a land takes it ([_landCleared]) and a drop
    // ([_clearOf]).
    if (_isCleared(ended)) {
      try {
        await _landCleared(ended, names);
      } on Object catch (error) {
        _log(
          'could not clear what the land of ${names.join(' ')} made: $error',
        );
      }
    }
  }

  /// The after-steps of the parts [land]'s commits touch, in the order
  /// the settings give them (S227): none for a land from before S227, or
  /// a team on a branch of its own ([_placeOf]).
  Future<List<LandPart>> _stepsOf(UnitLand land) async {
    final parts = [
      for (final part in land.place.parts ?? const <LandPart>[])
        if (part.after?.trim().isNotEmpty ?? false) part,
    ];
    final (tip, commit) = (land.tip, land.commit);
    if (parts.isEmpty || tip == null || commit == null) return const [];
    final List<String> paths;
    try {
      paths = await landing.changed(land.place.folder, tip, commit);
    } on LandException catch (error) {
      _log('could not read what ${commit.substring(0, 7)} changes: $error');
      return const [];
    }
    return [
      for (final part in parts)
        if (paths.any((path) => partHas(part.paths, path))) part,
    ];
  }

  /// Runs the landed lands' after-steps, one at a time, the first landed
  /// first ([_byLanded]), unless they run now (S227), beside the lands
  /// after them.
  void _runSteps() {
    if (_stepsRun || _closed) return;
    _stepsRun = true;
    // Nothing is tidied beside them, as beside a land (S863).
    _steps = disk.undisturbed(() async {
      try {
        while (!_closed) {
          final next = (_stepping.values.toList()..sort(_byLanded)).firstOrNull;
          if (next == null || !await _stepped(next)) break;
        }
      } finally {
        _stepsRun = false;
      }
    });
  }

  /// Runs [first]'s after-steps from where it stands to its last (S227),
  /// each in its folder, handed its last commit and its units, by its
  /// runner, at most once, as its after-land script runs ([_landAfter]):
  /// its start written before it runs and its end after, a runner still
  /// holding its lock waited for, after a restart too, and one that ended
  /// with no status said, never run again. One that fails wakes its
  /// coordinator, its end written in the transaction of that wake, and the
  /// next runs. Returns whether they ended; false once the units close, or
  /// when an end can't be written, which leaves them for the next start.
  Future<bool> _stepped(UnitLand first) async {
    var land = first;
    final names = _landNames(land);
    final steps = land.steps ?? const <LandPart>[];
    try {
      for (var at = land.stepsRun ?? 0; at < steps.length; at++) {
        final step = steps[at];
        final files = _stepFiles(land, step);
        final short = land.commit!.substring(0, 7);
        String? words;
        var tail = '';
        if (land.stepStartedAt == null) {
          land = await _saveLand(land.copyWith(stepStartedAt: _now().toUtc()));
          try {
            await landing.start(land.place.folder, '${step.after} "\$@"', [
              land.commit!,
              ...names,
            ], files);
          } on LandException catch (error) {
            words = 'its after-step ${step.name} didn\'t run: ${error.message}';
          }
        }
        if (words == null) {
          final (:ran, :stopped) = await _runEnded(
            land,
            files,
            (since) =>
                'landed as $short, but its after-step ${step.name} says '
                'nothing new since $since',
          );
          if (stopped) {
            words =
                'its after-step ${step.name} was stopped · its log '
                '${files.output}';
          } else if (ran == null) {
            words =
                'its after-step ${step.name}\'s outcome is unknown after a '
                'restart';
          } else if (ran.exit != 0) {
            words =
                'its after-step ${step.name} failed with exit ${ran.exit} · '
                'its log ${files.output}';
            tail = ran.tail;
          }
        }
        final last = at + 1 == steps.length;
        final ended = land.copyWith(
          stepStartedAt: null,
          stepsRun: at + 1,
          stepsEndedAt: last ? _now().toUtc() : null,
        );
        if (words == null) {
          land = await _saveLand(ended);
          for (final path in [files.output, files.status, files.lock]) {
            await _deleteIfThere(path);
          }
        } else {
          land = await _stepWake(ended, 'landed as $short · $words', tail);
        }
      }
    } on _Stopped {
      return false;
    } on _Forgotten {
      await _letGo(land, names);
      return true;
    } on Object catch (error) {
      if (_isForgotten(land)) {
        await _letGo(land, names);
        return true;
      }
      _log('the after-steps of ${names.join(' ')} stopped: $error');
      return false;
    }
    _stepping.remove(land.key);
    return true;
  }

  /// Wakes [land]'s coordinator with [words] of an after-step, or of a merge
  /// (S806), and [tail], its last lines, [land] written as it stands in the same transaction,
  /// so the wake goes once (S227). Returns it as written.
  ///
  /// Throws [_Stopped] once the units close, and [_Forgotten] once its
  /// chat's delete began, or once its row went.
  Future<UnitLand> _stepWake(UnitLand land, String words, String tail) async {
    if (_closed) throw const _Stopped();
    if (_isForgotten(land)) throw const _Forgotten();
    final units = [for (final id in land.units) ?_units[id]];
    final line =
        '${_landNamed(land)} $words'
        '${tail.isEmpty ? '' : '\n$tail'}';
    final at = _now().toUtc();
    final written = await withSession(
      (session) => session.db.transaction((transaction) async {
        final row = await _writeByKey(session, land, transaction: transaction);
        if (row == null) return null;
        final owed = await _insertLine(
          session,
          UnitLine(
            chatId: land.coordinatorChatId,
            unitId: units.firstOrNull?.id,
            at: at,
            line: line,
            wakes: true,
          ),
          transaction: transaction,
        );
        return (row, owed);
      }),
    );
    if (written == null) throw const _Forgotten();
    final (row, owed) = written;
    if (_stepping.containsKey(row.key)) _stepping[row.key] = row;
    // One by pull request whose CI didn't start, open still (S425).
    if (_open.containsKey(row.key)) _open[row.key] = row;
    _keep([owed]);
    return row;
  }

  /// Ends team [teamId]'s land of [landed] for the units that start after
  /// it: they start now, or, with [hold], since what followed its commit
  /// failed, they're held for the coordinator to release, as those held
  /// until it lands stay, held as a plain hold holds (S428), and those held
  /// while they waited to start after it, until another lands, stay held
  /// when that one lands. Returns the names of those held.
  Future<List<String>> _afterLandEnded(
    int teamId,
    List<TeamUnit> landed, {
    required bool hold,
  }) => _locked(() async {
    final names = {for (final unit in landed) unit.name.toLowerCase()};
    final waiting = [
      for (final unit in _units.openIn(teamId))
        if (unit.status == UnitStatus.queued &&
            names.contains(unit.afterLand?.toLowerCase()))
          unit,
    ];
    if (!hold) {
      for (final unit in waiting) {
        _soonByName(teamId, unit.member);
      }
      return const <String>[];
    }
    final heldUntil = <String>[];
    for (final unit in _units.openIn(teamId)) {
      if (unit.status != UnitStatus.held || unit.heldUntil == null) continue;
      final waits =
          names.contains(unit.heldUntil!.toLowerCase()) ||
          (unit.heldFrom == UnitStatus.queued &&
              names.contains(unit.afterLand?.toLowerCase()));
      if (!waits) continue;
      // Held from now on as `unit hold` holds, for you to release, so no
      // hand-off waits for it ([_comingNext]), and no other land releases
      // it to start after this one.
      final saved = await _write(unit.copyWith(heldUntil: null));
      heldUntil.add(saved.name);
      _changed(saved);
    }
    for (final unit in waiting) {
      final saved = await _write(
        unit.copyWith(
          status: UnitStatus.held,
          heldFrom: UnitStatus.queued,
          handedAt: null,
        ),
        steps: [_stepOf(UnitStepKind.held, 'ruddr')],
      );
      _changed(saved);
    }
    return [for (final unit in waiting) unit.name, ...heldUntil];
  });

  /// Hands on each unit of team [teamId] held until one of [landed] lands
  /// (S428; [hold]), as [release] does, once that land has ended whole:
  /// its release's step, by Ruddr, names the land and its commit, as
  /// `A244 landed as abc1234`, or the unit that reported (S794), which the
  /// line handing it on says ([_landReleased]). Within the units' lock.
  Future<void> _releaseHeldUntil(int teamId, List<TeamUnit> landed) async {
    for (final base in landed) {
      final name = base.name.toLowerCase();
      final words = '${base.name} ${_endedAs(base)}';
      for (final unit in _units.openIn(teamId)) {
        if (unit.status != UnitStatus.held ||
            unit.heldUntil?.toLowerCase() != name) {
          continue;
        }
        await _unheld(
          unit,
          _stepOf(UnitStepKind.released, 'ruddr', text: words),
        );
      }
    }
  }

  /// Hands held [unit] on where it was held from, with its release's
  /// [step]: as [release] does, or its land ([_releaseHeldUntil]). Within
  /// the units' lock.
  Future<TeamUnit> _unheld(TeamUnit unit, _Step step) async {
    final saved = await _write(
      unit.copyWith(
        status: unit.heldFrom ?? UnitStatus.queued,
        heldFrom: null,
        heldUntil: null,
      ),
      steps: [step],
    );
    _changed(saved);
    return saved;
  }

  /// Wakes [units]' coordinator: `unit S80 <words>`, then [tail], the last
  /// lines of what failed, [ended], their land's row ended so, written in
  /// the same transaction, so the wake goes once (S164); with [ends], a
  /// land that ended so with nothing committed, their rows keep its words
  /// and their asks to be woken fire with it, and the land ends there
  /// (S157).
  Future<void> _landWake(
    List<TeamUnit> units,
    UnitLand ended,
    String words,
    String tail, {
    String? ends,
  }) => _locked(() async {
    final ids = [for (final unit in units) unit.id!];
    final first = _units[units.first.id] ?? units.first;
    await _write(
      ends == null ? first : first.copyWith(landFailed: ends),
      lines: [
        _wakeOf(
          first,
          '${_landNamed(ended)} $words${tail.isEmpty ? '' : '\n$tail'}',
        ),
      ],
      landEnds: ends == null ? null : (units: ids, words: ends, failed: true),
      land: ended,
    );
    _open.remove(ended.key);
    _uncount(ended.key);
  });

  static Future<void> _deleteIfThere(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Never written.
    }
  }

  /// Marks coordinator [coordinatorChatId]'s units [names] landed, in
  /// [commit]: each one's item is done with its row ([_write]), its brief
  /// stays where it is, landed by its row, its review worktree goes, and
  /// the units that wait for its land can start. The rows each builds are
  /// landed with it, and the team's navigator is told which to check at
  /// which commit (S372; [_navigatorLine]). When its members start fresh
  /// is read before the units' lock, and its review worktrees go after it
  /// (S613).
  Future<void> landed(
    int coordinatorChatId,
    List<String> names, {
    String? commit,
  }) async {
    final fresh = await _freshOfLanding(coordinatorChatId, [
      for (final name in names) ?_named(coordinatorChatId, name),
    ]);
    final marked = await _locked(
      () => _markLanded(coordinatorChatId, [
        for (final name in names) (name: name, commit: commit, read: null),
      ], fresh: fresh),
    );
    await _reviewsGone(coordinatorChatId, marked);
  }

  /// Ends [unit], whose result is a report (S794), with its pass's [steps]
  /// and the [lines] they owe, within the units' lock: what waits for its
  /// land starts, and what a land does of its unit is done, all in the pass's
  /// own write, so it never stands passed, waiting for a land no one calls.
  /// [fresh] is as [_markLanded] takes it. Returns what that does, for
  /// [_reviewsGone] after the lock.
  Future<List<TeamUnit>> _reportEnds(
    TeamUnit unit, {
    required List<_Step> steps,
    List<_Line> lines = const [],
    required Map<int, StartsFresh> fresh,
  }) => _markLanded(
    unit.coordinatorChatId,
    [(name: unit.name, commit: null, read: null)],
    fresh: fresh,
    passing: (steps: steps, lines: lines),
  );

  /// [landed]'s work, within the units' lock, each unit in the commit it landed
  /// as (S227), or as its pass ends it, with [passing], its steps and the lines
  /// they owe ([_reportEnds]): then each unit's implementer and reviewer is
  /// asked, once, to remove what it made for them ([_askToRemove]), by [fresh],
  /// when they start fresh, read before the lock ([_freshOfLanding]). Its
  /// [read] step, how its commit of a line was read, comes before its land's
  /// ([_readStepOf]). Returns the units it marked, whose review worktrees its
  /// caller removes after the lock ([_reviewsGone], S613).
  Future<List<TeamUnit>> _markLanded(
    int coordinatorChatId,
    List<({String name, String? commit, _Step? read})> landed, {
    required Map<int, StartsFresh> fresh,
    ({List<_Step> steps, List<_Line> lines})? passing,
  }) async {
    final marked = <TeamUnit>[];
    final commits = <int, String?>{};
    for (final (:name, :commit, :read) in landed) {
      final unit = _unitIn(coordinatorChatId, name);
      commits[unit.id!] = commit;
      if (unit.status == UnitStatus.landed) continue;
      marked.add(unit);
      if (commit != null) _landedAs[unit.id!] = commit;
      // Marked landed by no land, it has nothing still to end, so those
      // held until it lands go on now, before its row says it landed, as
      // a land's end hands them on before its own row ends (S428).
      if (!_landsNow(unit.id!)) {
        await _releaseHeldUntil(coordinatorChatId, [unit]);
      }
      final audits = _auditsAfter(unit);
      final at = _now().toUtc();
      final saved = await _write(
        unit.copyWith(
          status: UnitStatus.landed,
          passedAt: passing == null ? unit.passedAt : at,
          landedAt: at,
          handedAt: null,
          heldFrom: null,
          heldUntil: null,
          goesInWith: null,
          landFailed: null,
        ),
        steps: [
          ...?passing?.steps,
          ?read,
          _stepOf(UnitStepKind.landed, 'ruddr', text: commit),
        ],
        lines: [...?passing?.lines, ...audits],
        // Its asks to be woken, which say what `unit show` says.
        landEnds: (
          units: [unit.id!],
          words: _endedAs(unit),
          failed: false,
        ),
        also: switch (rows) {
          final rows? => (session, transaction) async => [
            ?_navigatorLine(
              unit,
              commit,
              await rows.landed(
                session,
                transaction,
                teamId: coordinatorChatId,
                unit: unit.name,
                commit: commit,
              ),
            ),
          ],
          null => null,
        },
      );
      rows?.changed();
      _coded.remove(saved.id);
      _changed(saved);
      for (final waiting in _units.values.toList()) {
        if (waiting.coordinatorChatId == coordinatorChatId &&
            waiting.afterLand?.toLowerCase() == saved.name.toLowerCase()) {
          _soonByName(coordinatorChatId, waiting.member);
        }
      }
    }
    await _askToRemove(
      coordinatorChatId,
      [
        for (final unit in marked) ...[
          (unit.member, unit),
          // Each reviewer its review moved from that gave findings or its
          // pass (S395), and its reviewer now, as before S395.
          for (final reviewer in await _reviewersOf(unit)) (reviewer, unit),
          if (_reviews(unit)) (unit.reviewer!, unit),
        ],
      ],
      (units) => units.every(UnitRows.isReport)
          ? _reported
          : _landedWords([for (final unit in units) commits[unit.id]]),
      fresh: fresh,
    );
    return [
      for (final unit in marked) ?_units[unit.id],
    ];
  }

  /// How [entry]'s commit was read in its line (S806), kept with its unit's
  /// land: joined by hand, or by mail, which was its pass; null for one that
  /// landed as it passed.
  static _Step? _readStepOf(LandEntry entry) => switch (entry.readBy) {
    null => null,
    final reader when entry.byMail ?? false => _stepOf(
      UnitStepKind.passed,
      reader,
      text: 'read by mail by $reader, in the line',
    ),
    final reader => _stepOf(
      UnitStepKind.moved,
      'ruddr',
      text: 'joined by hand, read by $reader',
    ),
  };

  /// When the members a land of [units] asks to remove what they made
  /// start fresh ([_freshOf]), read before the units' lock (S613): each
  /// one's implementer, the reviewers that gave its findings or its pass,
  /// and its reviewer, as [_markLanded] asks them.
  Future<Map<int, StartsFresh>> _freshOfLanding(
    int teamId,
    List<TeamUnit> units,
  ) async => _freshOf(teamId, [
    for (final unit in units) ...[
      unit.member,
      ...await _reviewersOf(unit),
      ?unit.reviewer,
    ],
  ]);

  /// When each of team [teamId]'s members [names] starts fresh, by its
  /// chat, as its role's file says now ([AgentService.startsFresh]): read
  /// before the units' lock, for [_askToRemove] to read within it (S613).
  /// A name the team hasn't reads as none.
  Future<Map<int, StartsFresh>> _freshOf(
    int teamId,
    Iterable<String> names,
  ) async {
    final fresh = <int, StartsFresh>{};
    for (final name in {...names}) {
      final chatId = _chatNamed(teamId, name)?.id;
      if (chatId == null || fresh.containsKey(chatId)) continue;
      fresh[chatId] = await agents.startsFresh(chatId);
    }
    return fresh;
  }

  /// Removes the review worktree of each of [landed], units of coordinator
  /// chat [teamId]'s team that landed with a reviewer, after the units'
  /// lock (S613): git's, which another unit's verb never waits for. What
  /// fails is logged, and left for the next start ([_isLeftover]), as the
  /// land stands.
  Future<void> _reviewsGone(int teamId, List<TeamUnit> landed) async {
    final reviewed = [
      for (final unit in landed)
        if (unit.reviewer != null) unit,
    ];
    final coordinator = agents.chat(teamId);
    if (reviewed.isEmpty || coordinator == null) return;
    for (final unit in reviewed) {
      try {
        await worktrees.remove(
          (await _placeOf(coordinator, checked: false)).folder,
          unit.name,
        );
      } on Object catch (error) {
        _log('could not remove ${unit.name}\'s review worktree: $error');
      }
    }
  }

  /// The coordinator's wakes for the pages whose units have all landed
  /// once [unit] lands (S373; checks.md, check 4): each page of its
  /// coordinator's place ([pageOf]) one of whose settled decisions
  /// [unit]'s brief names by its code ([decisionCode]), once no other unit
  /// of its team that's neither landed nor dropped names one: its
  /// drawings wait for their audit. Written with [unit]'s landed row, one
  /// comes once each time a page's units have all landed.
  List<_Line> _auditsAfter(TeamUnit unit) {
    final pageOf = this.pageOf;
    final teamId = unit.coordinatorChatId;
    final coordinator = agents.chat(teamId);
    if (pageOf == null || coordinator == null) return const [];
    // As each brief was given, never read again here (S613; [_coded]).
    List<String> codedIn(TeamUnit unit) => _coded[unit.id] ?? const [];
    final named = codedIn(unit);
    final lines = <_Line>[];
    for (final topic in {for (final id in named) id.split('/').first}) {
      final page = pageOf(coordinator.place, topic);
      if (page == null) continue;
      final built = [
        for (final id in named)
          if (page.settled.contains(id)) id,
      ];
      if (built.isEmpty) continue;
      var waits = false;
      for (final other in _units.openIn(teamId)) {
        if (other.id == unit.id) continue;
        if (codedIn(other).any(page.settled.contains)) {
          waits = true;
          break;
        }
      }
      if (waits) continue;
      lines.add(
        _wakeOf(
          unit,
          'page $topic\'s units have all landed, ${unit.name} the last, '
          'building ${wordList(built)}: its drawings wait for their audit, '
          'each chosen state against its capture · ${page.file}',
        ),
      );
    }
    return lines;
  }

  /// The line that tells [unit]'s team's navigator, its newest live member
  /// in the `navigator` role, which of its [rows] to check at [commit], its
  /// land's (S372; checks.md, 1): none for no rows. A team with none wakes
  /// its coordinator with them instead, for someone checks them.
  _Line? _navigatorLine(TeamUnit unit, String? commit, List<RuleRow> rows) {
    if (rows.isEmpty) return null;
    final navigator = team
        .membersOf(unit.coordinatorChatId)
        .where(
          (member) =>
              member.role == navigatorRole &&
              agents.recordOf(member.id!)?.endedAt == null,
        )
        .lastOrNull;
    final ids = [for (final row in rows) '${row.doc}#${row.number}'].join(', ');
    final landed = 'unit ${unit.name} ${_endedAs(unit)}';
    final at = commit == null ? '' : ' at $commit';
    const how = 'ruddr rows mark <row> built|gap|changed';
    if (navigator == null) {
      return _wakeOf(
        unit,
        '$landed: your team has no navigator, so check its rows $ids$at '
        'yourself, or start one · $how',
      );
    }
    return (
      chatId: navigator.id!,
      line: '$landed: check its rows $ids$at · $how',
      wakes: false,
    );
  }

  /// Ends a land's row as [ended], and tells its coordinator [words] in the
  /// same write, so they go once: of its [units], or of your own commit, which
  /// wakes you on no unit's step (S227).
  Future<void> _endedTelling(
    List<TeamUnit> units,
    UnitLand ended,
    String words,
  ) => _entriesOf(ended).every((entry) => entry.unit == null)
      ? _endedWith(ended, [
          (
            chatId: ended.coordinatorChatId,
            line:
                'your commit "${_entriesOf(ended).first.message.split('\n').first}" $words',
            wakes: true,
          ),
        ])
      : _landWake(units, ended, words, '');

  /// The role of a team's member who checks its rows (S372).
  static const navigatorRole = 'navigator';

  /// What a land did of units that landed as [commits], in their order:
  /// `landed`, `landed as 1a2b3c4`, or, each its own (S227), `landed as
  /// 1a2b3c4 and 5d6e7f8`.
  static String _landedWords(List<String?> commits) {
    final named = {for (final commit in commits) ?commit}.toList();
    return named.isEmpty ? 'landed' : 'landed as ${wordList(named)}';
  }

  /// The members that reviewed [unit], each once, in the order they did:
  /// those whose findings or pass it holds, who each had a review of it in
  /// hand, its reviewer's and those its review moved from (S395).
  Future<List<String>> _reviewersOf(TeamUnit unit) async {
    final steps = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) =>
            t.unitId.equals(unit.id!) &
            (t.kind.equals(UnitStepKind.findings) |
                t.kind.equals(UnitStepKind.passed)),
        orderBy: (t) => t.id,
      ),
    );
    return {
      for (final step in steps)
        if (step.by != TeamService.coordinator && step.by != 'ruddr') step.by,
    }.toList();
  }

  /// Whether [unit] has a reviewer of the team's, a member: none in a
  /// lane its coordinator gates.
  static bool _reviews(TeamUnit unit) =>
      unit.reviewer != null && unit.reviewer != TeamService.coordinator;

  /// Asks each member of [made], once, to remove the trees and copies it
  /// made for its units there (L228; machine.md, *What a land leaves*), in
  /// p2 A's words: `S190 landed as 1a2b3c4: remove the trees and copies
  /// you made for it, keeping what you still need.`, [happened] saying
  /// what came of them. A member with nothing in hand and a unit coming
  /// next has it carried by that hand-off, as its first line, in the
  /// session that made them ([_carried]), so it takes no turn of its own;
  /// any other has it at once, a line of its own, as a hand-off's goes.
  /// Whether it starts fresh first is [fresh]'s, its role read before the
  /// units' lock ([_freshOf], S613).
  Future<void> _askToRemove(
    int teamId,
    List<(String, TeamUnit)> made,
    String Function(List<TeamUnit> units) happened, {
    required Map<int, StartsFresh> fresh,
  }) async {
    final byMember = <String, List<TeamUnit>>{};
    for (final (member, unit) in made) {
      final units = byMember.putIfAbsent(member, () => []);
      if (!units.any((each) => each.id == unit.id)) units.add(unit);
    }
    for (final MapEntry(key: member, value: units) in byMember.entries) {
      final line =
          '${_namesOf(units)} ${happened(units)}: remove the trees and copies you '
          'made for ${units.length == 1 ? 'it' : 'them'}, keeping what you '
          'still need.';
      final told = _lineTo(member, units.last, line);
      if (told == null) continue;
      final chatId = told.chatId;
      final next = _inHandOf(teamId, member) == null
          ? _comingNext(teamId, member)
          : null;
      // Its role read before the units' lock ([_freshOf], S613): one not
      // read there, as a member its review moved to meanwhile, has it at
      // once, in the session that made them.
      final startsFresh =
          _mayStartFresh(chatId, next) &&
          (fresh[chatId] ?? StartsFresh.betweenUnits) ==
              StartsFresh.betweenUnits;
      if (next != null && !startsFresh) {
        _carried.putIfAbsent(chatId, () => []).add((units.last, line));
        _soon(chatId);
      } else {
        await _writeLines(units.last, [told]);
      }
    }
  }

  /// The unit member [name] of team [teamId] is handed next, now or once
  /// a land that has landed ends ([_nextToHand]); null for none, as for
  /// one held, or one waiting for a unit not landed. One held until a unit
  /// that has landed comes, as that land's end hands it on (S428).
  TeamUnit? _comingNext(int teamId, String name) {
    for (final unit in _queueOf(teamId, name)) {
      if (unit.handedAt != null) continue;
      if (unit.status == UnitStatus.held) {
        final until = unit.heldUntil;
        if (until == null ||
            _named(unit.coordinatorChatId, until)?.status !=
                UnitStatus.landed) {
          continue;
        }
      }
      if (unit.status == UnitStatus.queued && unit.afterLand != null) {
        final first = _named(unit.coordinatorChatId, unit.afterLand!);
        if (first?.status != UnitStatus.landed) continue;
      }
      return unit;
    }
    return null;
  }

  /// [views], the caller's team as `ruddr agent ls` lists it, each with
  /// its unit in hand, its queue after it and its context (S79).
  List<TeamMemberView> withWork(List<TeamMemberView> views) => [
    for (final view in views) _withWork(view),
  ];

  /// `ruddr agent peek` (L350; SPEC §20; agents-cli/p1 5): the caller's
  /// member [name]'s last lines, as its terminal shows them now, under a
  /// line naming it, its state as `ls` has it, its unit in hand and the
  /// shells its turn still runs, as `app-implementer-2 · working · A184 ·
  /// 1 shell running`. Its last lines are its screen's last
  /// [peekedLines], with no history, each trimmed at its end, and the
  /// blank ones under the last that isn't dropped.
  ///
  /// Throws what [TeamService.peek] throws.
  Future<String> peek(String token, String name) async {
    final peeked = await team.peek(token, name);
    final member = _withWork(peeked.member);
    final shells = AgentService.shellsIn(member.message);
    final lines = [
      for (final line in peeked.screen.replaceAll('\r\n', '\n').split('\n'))
        line.trimRight(),
    ];
    while (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
    return [
      [
        member.name,
        member.state,
        ?member.unit,
        if (shells > 0) '$shells shell${shells == 1 ? '' : 's'} running',
      ].join(' · '),
      ...lines.skip(max(0, lines.length - peekedLines)),
    ].join('\n');
  }

  /// How many of a member's last lines `ruddr agent peek` prints: as many
  /// as a coordinator read with `hc read --lines 40` before it.
  static const peekedLines = 40;

  TeamMemberView _withWork(TeamMemberView view) {
    final chat = agents.chat(view.chatId);
    final context = compactor?.list.contextTokensOf(view.chatId);
    final teamId = chat?.coordinatorChatId;
    final name = chat?.memberName;
    if (teamId == null || name == null) {
      return view.copyWith(contextTokens: context);
    }
    final inHand = _inHandOf(teamId, name);
    final queue = [
      for (final unit in _queueOf(teamId, name))
        if (unit.id != inHand?.id) unit.name,
    ];
    return view.copyWith(
      unit: inHand?.name,
      queue: queue.isEmpty ? null : queue,
      contextTokens: context,
    );
  }

  // The lines.

  @override
  bool owes(int chatId) => _dueFor(chatId).isNotEmpty;

  @override
  List<OwedLine> owedTo(int chatId) => [
    for (final line in _dueFor(chatId))
      (id: line.id!, at: line.at, line: line.line),
  ];

  /// Keeps that the lines [ids] went into their agents: each is owed no
  /// more as soon as it's given, all of them before any is written, and a
  /// write the database refuses is logged and the next goes on, so a
  /// refused one costs at most one more typing of it after a restart, as a
  /// line not yet told does. Each of their chats' gathers is timed again
  /// whatever came of the writes, so the wakes gathered after them stay
  /// due (L434: a refused write once left a wake gathered with no timer,
  /// holding back every wake of its coordinator's).
  @override
  Future<void> given(Iterable<int> ids) => _locked(() async {
    final now = _now().toUtc();
    final given = [for (final id in ids) ?_lines.remove(id)];
    try {
      for (final line in given) {
        try {
          await withSession(
            (session) => UnitLine.db.updateRow(
              session,
              line.copyWith(toldAt: now),
              columns: (t) => [t.toldAt],
            ),
          );
        } on Object catch (error) {
          _log('could not keep line ${line.id} as told: $error');
        }
      }
    } finally {
      for (final chatId in {for (final line in given) line.chatId}) {
        _gathers.remove(chatId)?.cancel();
        _gatherFor(chatId);
      }
    }
  });

  /// Chat [chatId]'s lines not told that are due: its member's at once,
  /// its coordinator's wakes once [gather] has passed since the first.
  List<UnitLine> _dueFor(int chatId) {
    final lines = [
      for (final line in _lines.values)
        if (line.chatId == chatId) line,
    ];
    final firstWake = _firstWakeFor(chatId);
    final wakesDue =
        firstWake != null && !_now().isBefore(firstWake.at.add(gather));
    return [
      for (final line in lines)
        if (!line.wakes || wakesDue) line,
    ];
  }

  /// The first of chat [chatId]'s wakes not told, by its time: one written
  /// in another's place has that one's ([wakeWith]). Null for none.
  UnitLine? _firstWakeFor(int chatId) {
    UnitLine? first;
    for (final line in _lines.values) {
      if (line.chatId != chatId || !line.wakes) continue;
      if (first == null || line.at.isBefore(first.at)) first = line;
    }
    return first;
  }

  /// Times chat [chatId]'s gathered wakes, from the first not told.
  ///
  /// A timer counts whole milliseconds on a clock of its own, so it can
  /// fire before [_now] reads the wakes' time, the more so on a wall clock
  /// slewed behind it: its wait is rounded up, and one that fires before
  /// they're due times them again.
  void _gatherFor(int chatId) {
    if (_gathers.containsKey(chatId) || _closed) return;
    final firstWake = _firstWakeFor(chatId);
    if (firstWake == null) return;
    final wait = firstWake.at.add(gather).difference(_now()).inMicroseconds;
    final milliseconds = wait <= 0 ? 0 : (wait + 999) ~/ 1000;
    _gathers[chatId] = _timer(Duration(milliseconds: milliseconds), () {
      _gathers.remove(chatId);
      if (owes(chatId)) {
        if (!_owed.isClosed) _owed.add(chatId);
      } else {
        _gatherFor(chatId);
      }
    });
  }

  /// [line], a wake of [unit]'s coordinator.
  static _Line _wakeOf(TeamUnit unit, String line) =>
      (chatId: unit.coordinatorChatId, line: line, wakes: true);

  /// [unit]'s findings [text] by [by], owed to its member, whose round
  /// they start; null, logged, for a member the team hasn't.
  _Line? _findingsTo(TeamUnit unit, String by, String text) => _lineTo(
    unit.member,
    unit,
    'unit ${unit.name} findings${_inRound(unit)}, from $by · fix them, '
    'then ${_doneAgain(unit)}\n${text.trim()}',
  );

  /// How [unit] is handed in, as its findings' lines and its member's next
  /// say it: with a patch, or with what its last round was, a report or both
  /// (S794), as a round keeps only what it's handed.
  static String _doneAgain(TeamUnit unit) => [
    'ruddr unit done ${unit.name}',
    if (!UnitRows.isReport(unit)) '--patch <file>',
    if (unit.reportSha != null) '--report <file>',
  ].join(' ');

  /// [line], owed to [unit]'s team's member [name]; null, logged, for a
  /// member the team hasn't.
  _Line? _lineTo(String? name, TeamUnit unit, String line) {
    final chat = name == null ? null : _chatNamed(unit.coordinatorChatId, name);
    if (chat == null) {
      _log(
        'no $name in chat ${unit.coordinatorChatId}\'s team for '
        '${unit.name}\'s line',
      );
      return null;
    }
    return (chatId: chat.id!, line: line, wakes: false);
  }

  // The handing on.

  /// Looks at member chat [chatId] once what told its change is taken in.
  void _soon(int chatId) {
    if (_closed) return;
    final chat = agents.chat(chatId);
    if (chat == null || chat.coordinatorChatId == null) return;
    // Its own shells running count as work for its stall (S297, d1): a
    // task's notice starts its next turn, and it rests from that turn's
    // end.
    if (agents.rests(chatId, m.StillRuns.nothing)) {
      _restingSince.putIfAbsent(chatId, _now);
    } else {
      _restingSince.remove(chatId);
    }
    _touch(chat);
    _timeStalls();
    scheduleMicrotask(() => unawaited(_consider(chatId)));
  }

  void _soonByName(int teamId, String? name) {
    if (name == null) return;
    if (_chatNamed(teamId, name)?.id case final chatId?) _soon(chatId);
  }

  /// Whether member chat [chatId]'s agent rests: its transcript marked its
  /// turn's end after all the server typed, and nothing waits on it, so hc
  /// saying idle within a turn isn't rest: its record's one reading of rest
  /// (S169; [m.AgentRecord.rests]). Its own runs are waited for, whether hc
  /// counts them as its work or not: each one's end begins its next turn.
  bool _rests(int chatId) => agents.rests(chatId, m.StillRuns.unheard);

  /// Hands member chat [chatId] its next unit if it has none in hand and
  /// rests, and wakes it for that unit while it's paused ([_wake], S344),
  /// once the server's state is whole ([AgentService.ready], S216): a unit
  /// a land lets go as the server starts finds its member as hc runs it.
  /// One with none to hand wakes its coordinator, an implementer resting
  /// ([_idleWake], S439).
  Future<void> _consider(int chatId) async {
    try {
      await agents.ready;
    } on Object {
      return;
    }
    if (_closed) return;
    if (!_handing.add(chatId)) {
      _again.add(chatId);
      return;
    }
    try {
      final chat = agents.chat(chatId);
      final teamId = chat?.coordinatorChatId;
      final name = chat?.memberName;
      if (teamId == null || name == null) return;
      // A carried line whose hand-off no longer comes goes alone (L228).
      if (_carried.containsKey(chatId) &&
          (_inHandOf(teamId, name) != null ||
              _comingNext(teamId, name) == null)) {
        await _locked(() async {
          final carried = _carried.remove(chatId);
          if (carried == null) return;
          await _writeLines(carried.last.$1, [
            for (final (_, asked) in carried)
              (chatId: chatId, line: asked, wakes: false),
          ]);
        });
      }
      // A unit handed at once, as findings, a bounce or an answer go,
      // whichever it holds, waits for it by its line as a hand-off does.
      if (_lineOwed(chatId, name) case final unit?) {
        await _wake(chatId, unit);
      }
      if (_inHandOf(teamId, name) != null) return;
      final next = _nextToHand(teamId, name);
      if (next == null) {
        await _idleWake(chatId, teamId, name);
        return;
      }
      // One you pause takes no unit more: it's handed once it's back and
      // rests (S685), and so is one its usage limit holds, once it goes on
      // (S818).
      if (!_rests(chatId) || (agents.recordOf(chatId)?.holdsTheirs ?? false)) {
        await _wake(chatId, next);
        return;
      }
      await _hand(chatId, next, line: true);
    } on Object catch (error) {
      _log('could not hand chat $chatId its next unit: $error');
    } finally {
      _handing.remove(chatId);
      if (_again.remove(chatId)) unawaited(_consider(chatId));
    }
  }

  /// Whether chat [chatId]'s agent pauses, what others send it waiting
  /// until it's back (S685; [m.PauseRec.holdsTheirs]).
  bool _pausesHolding(int chatId) =>
      agents.recordOf(chatId)?.openPause?.holdsTheirs ?? false;

  /// Resumes member chat [chatId], paused while [unit] waits for it, as
  /// another agent's message to it does (S344; SPEC §21): on its session,
  /// its model and its effort, unless Pause all holds it, its
  /// coordinator's pause takes its team, a rename holds its project or
  /// it's archived; one ended stays so. What waits is its hand-off, or the
  /// line its hand-off wrote: each is asked once, whatever came of it, as
  /// its row keeps it until its next step or its hand ([TeamUnit.wokeAt]),
  /// so a resume refused or failed waits for its next, as a message does,
  /// a restart's look included (S370): a member its team's pause took as
  /// that unit came stays paused across a restart. It's marked before it's
  /// asked, so a stop between the two asks it never rather than twice.
  /// [unit] is handed once it rests, or its line typed once it's ready,
  /// whatever way it came to wait: a hand-in, a release, a land's bounce,
  /// findings, an answer or the next after a pass. One that comes as its
  /// member pauses is asked then, and refused, so it wakes it no more once
  /// it's paused (S685): it goes in as you bring it back.
  Future<void> _wake(int chatId, TeamUnit unit) async {
    if (agents.recordOf(chatId)?.stand is! m.Paused &&
        !_pausesHolding(chatId)) {
      return;
    }
    final marked = await _locked(() async {
      final current = _units[unit.id];
      if (current == null || current.wokeAt != null) return false;
      final saved = await withSession(
        (session) => TeamUnit.db.updateRow(
          session,
          current.copyWith(wokeAt: _now().toUtc()),
          columns: (t) => [t.wokeAt],
        ),
      );
      _units[saved.id!] = saved;
      return true;
    });
    if (!marked) {
      if (_units[unit.id]?.wokeAt case final at?) {
        _log(
          'chat $chatId stays paused, ${unit.name} waiting: asked to wake '
          'it once already, at ${at.toIso8601String()}',
        );
      }
      return;
    }
    final asked = await agents.ask(
      chatId,
      const m.Resume(why: m.ResumeCause.unit),
    );
    if (asked case m.Refused(:final reason)) {
      _log('chat $chatId stays paused, ${unit.name} waiting: $reason');
    }
  }

  /// Wakes the coordinator of member chat [chatId], [name] in team
  /// [teamId], once it rests in the `implementer` role, its own shells
  /// ended, with no unit in hand and none it can start now (S439): once a
  /// stretch, from then until it's handed a unit, which clears it
  /// ([_idleWakes]). Its line says what holds each unit of its queue, or
  /// that it has none ([_idleLine]), and gathers with the other wakes. A
  /// reviewer and the navigator rest by their nature, and wake no one.
  Future<void> _idleWake(int chatId, int teamId, String name) async {
    bool idle() =>
        !_idleWakes.containsKey(chatId) &&
        agents.chat(chatId)?.role == implementerRole &&
        agents.rests(chatId, m.StillRuns.nothing) &&
        _inHandOf(teamId, name) == null &&
        _nextToHand(teamId, name) == null;
    // Looked at with each of its moves: the lock only for a wake to write.
    if (!idle()) return;
    await _locked(() async {
      if (!idle()) return;
      final line = await withSession(
        (session) => _insertLine(
          session,
          UnitLine(
            chatId: teamId,
            at: _now().toUtc(),
            line: _idleLine(teamId, name),
            wakes: true,
            idleChatId: chatId,
          ),
        ),
      );
      _idleWakes[chatId] = line;
      _keep([line]);
    });
  }

  /// The role of a team's member who builds its units (S439), whose rest
  /// with nothing to start wakes its coordinator.
  static const implementerRole = 'implementer';

  /// The wake of member [name] of team [teamId], resting with no unit in
  /// hand and none it can start now (S439): each unit of its queue and
  /// what holds it ([_holdWords]), as `app-implementer rests with nothing
  /// to start: A275 waits for A273's land, 17th in line`; `server-
  /// implementer rests with no unit` for an empty queue.
  String _idleLine(int teamId, String name) {
    final held = [for (final unit in _queueOf(teamId, name)) _holdWords(unit)];
    return held.isEmpty
        ? '$name rests with no unit'
        : '$name rests with nothing to start: ${held.join('; ')}';
  }

  /// What holds [unit], in the queue of a member with none it can start
  /// (S439): its hold, plain or until a unit's land ([_landWords]), or the
  /// land of the unit it starts after.
  String _holdWords(TeamUnit unit) => switch (unit) {
    TeamUnit(status: UnitStatus.held, :final heldUntil?) =>
      '${unit.name} is held until '
          '${_landWords(unit.coordinatorChatId, heldUntil)}',
    TeamUnit(status: UnitStatus.held) => '${unit.name} is held',
    TeamUnit(:final afterLand?) =>
      '${unit.name} waits for '
          '${_landWords(unit.coordinatorChatId, afterLand)}',
    _ => '${unit.name} is ${_statusOf(unit)}',
  };

  /// The land of team [teamId]'s unit [name], as an idle member's wake
  /// names what holds its unit (S439), read from its coordinator's land
  /// queue as its state draws it ([stateLandsOf]): `A273's land, 17th in
  /// line`, by its place there; `A273's land, landing now` for one whose
  /// check or commit is under way; `A273's land: A273 is in review, round
  /// 2` for a unit no land takes now; `A273's land` for a name the team has
  /// no unit of.
  String _landWords(int teamId, String name) {
    final unit = _named(teamId, name);
    if (unit == null) return '$name\'s land';
    final lands = stateLandsOf(teamId);
    final at = lands.indexWhere(
      (land) => land.units.any((each) => each.name == unit.name),
    );
    if (at < 0) {
      return '${unit.name}\'s land: ${unit.name} is ${_statusOf(unit)}';
    }
    return lands[at].checking
        ? '${unit.name}\'s land, landing now'
        : '${unit.name}\'s land, ${_ordinal(at + 1)} in line';
  }

  /// The unit of the first line owed to member chat [chatId], [name] in
  /// its team, not told yet, a unit it holds, handed to it; null for none.
  /// A line of a unit it no longer holds, as a hold's or a land's ask to
  /// remove its trees, isn't one; but each line owed to the team's
  /// navigator is its work, a land's rows to check (S372;
  /// [_navigatorLine]), so it wakes it as a hand-off wakes its member.
  TeamUnit? _lineOwed(int chatId, String name) {
    final checks = agents.chat(chatId)?.role == navigatorRole;
    for (final line in _lines.values) {
      if (line.chatId != chatId || line.wakes) continue;
      final unit = _units[line.unitId];
      if (unit == null) continue;
      if (checks) return unit;
      if (unit.handedAt == null) continue;
      if (_holderOf(unit) == name) return unit;
    }
    return null;
  }

  /// Hands [unit] to member chat [chatId]: its fresh start first if its
  /// role says so (S125), which its record may hold for its next rest, as
  /// while a task of its runs, when the unit waits for it with nothing made
  /// (S368); then, for a review, its worktree made and its patches applied;
  /// else, unless it started fresh, its compaction if the settings say so,
  /// then, with [line], its line, written with it. Without [line], as
  /// `ruddr unit next` asks within the member's turn, a unit it starts
  /// fresh or compacts before isn't handed. A patch that no longer applies
  /// goes back to its member; a review that can't be made for another
  /// reason stays, tried again, and the next of the queue is handed
  /// ([_reviewUnmade]). Returns the unit handed, or null when it went back,
  /// stays, waits for a fresh start or a compaction, or changed meanwhile:
  /// another status, round or holder. None starts once the
  /// units close, and one under way ends before they do ([close]; L335),
  /// its wait for a fresh start or a compaction cut short.
  Future<TeamUnit?> _hand(
    int chatId,
    TeamUnit unit, {
    required bool line,
  }) async {
    if (_closed) return null;
    return _untilClosed(() => _handOn(chatId, unit, line: line));
  }

  /// What [steps] came to, waited for as the units close; null when that
  /// cut them short.
  Future<T?> _untilClosed<T>(Future<T?> Function() steps) async {
    final under = steps();
    final ended = under.then<void>((_) {}, onError: (Object _) {});
    _hands.add(ended);
    try {
      return await under;
    } on _Stopped {
      return null;
    } on RemakeStopped {
      return null;
    } finally {
      _hands.remove(ended);
    }
  }

  /// [_hand]'s steps.
  Future<TeamUnit?> _handOn(
    int chatId,
    TeamUnit unit, {
    required bool line,
  }) async {
    // A session about to be replaced isn't compacted first.
    final fresh = await _freshFirst(chatId, unit);
    final compacts = !fresh && _compactsFirst(chatId, unit);
    if ((fresh || compacts) && !line) return null;
    // The fresh session, which has had no turn, is handed it at its first
    // rest, whenever its record starts it (S368).
    if (fresh && !await _startFresh(chatId)) return null;
    // What was made again over HEAD of its own patch (S496; S759).
    RemadePatch? remade;
    if (unit.status == UnitStatus.review) {
      final made = await _reviewMade(unit);
      if (made == null) return null;
      remade = made.own;
    }
    if (compacts && !await _compact(chatId, unit)) return null;
    return _locked(() async {
      final current = _units[unit.id];
      if (current == null ||
          current.status != unit.status ||
          current.handedAt != null ||
          current.round != unit.round ||
          _holderOf(current) != agents.chat(chatId)?.memberName) {
        return null;
      }
      final at = _now().toUtc();
      final started = current.status == UnitStatus.queued;
      final rewrites =
          _laneOf(current).tests == 'reviewer' && !UnitRows.isReport(current);
      // The land that ended its hold, which its line names (S428).
      final released = line ? await _landReleased(current) : null;
      final landed = released == null ? '' : ' · $released';
      // What a land or a drop asked it to remove, first (L228).
      final carried = _carried.remove(chatId) ?? const [];
      final saved = await _write(
        current.copyWith(
          status: started ? UnitStatus.working : current.status,
          startedAt: started ? at : current.startedAt,
          handedAt: at,
          // Its hand ends its wait for it, the stall that told of it
          // (S360), and the wake it asked (S370).
          stalledAt: null,
          wokeAt: null,
        ),
        steps: [if (started) _stepOf(UnitStepKind.started, current.member)],
        lines: [
          for (final (_, asked) in carried)
            (chatId: chatId, line: asked, wakes: false),
          if (line)
            (
              chatId: chatId,
              line: switch (current.status) {
                UnitStatus.review =>
                  'unit ${current.name} to review, round ${current.round}, '
                      'from ${current.member}$landed'
                      '${remade == null ? '' : ' · ${remade.words}'}'
                      '${rewrites ? ' · its lane, ${current.lane}, has you '
                                'rewrite its tests' : ''} · ruddr unit next',
                _ when !started =>
                  'unit ${current.name} is released: '
                      '${released == null ? '' : '$released · '}put back the '
                      'work you kept, then ruddr unit next',
                _ =>
                  'unit ${current.name} is yours: ${current.title}$landed · '
                      'ruddr unit next',
              },
              wakes: false,
            ),
        ],
      );
      _changed(saved, consider: false);
      return saved;
    });
  }

  /// Makes [unit]'s review worktree, its patches applied, and returns what
  /// was made again there of its own, null for nothing; null when it
  /// isn't made: a patch that no longer applies sends it back to its member,
  /// and anything else leaves it in review ([_reviewUnmade]).
  Future<({RemadePatch? own})?> _reviewMade(TeamUnit unit) async {
    final teamId = unit.coordinatorChatId;
    final coordinator = agents.chat(teamId);
    if (coordinator == null) return null;
    final _Place place;
    try {
      place = await _placeOf(coordinator);
    } on AgentException catch (error) {
      await _reviewUnmade(unit, error.message);
      return null;
    }
    try {
      final patches = [
        ...await _patchesOf(_overChain(unit)),
        // A report has none (S794): it's read beside the code it's of.
        if (!UnitRows.isReport(unit))
          files.patchOf(teamId, unit.name, unit.round),
      ];
      // A report with no patch under it, in a folder with no commit of
      // git's: there's no code to lay out beside it, so it's read alone
      // (S794).
      if (patches.isEmpty &&
          await worktrees.homeWithHead(place.folder) == null) {
        _unmadeReviews.remove(unit.id)?.again.cancel();
        return (own: null);
      }
      final prepared = await worktrees.prepare(
        place.folder,
        unit.name,
        patches,
        generators: _generatorsOf(place.project),
      );
      _unmadeReviews.remove(unit.id)?.again.cancel();
      // The tree the worktree itself was laid out as, whose migration and
      // generated code are those made there (S679): what its reviewer's
      // tests are read against ([_withTests]), and its new files
      // ([laidOutIn]).
      await files.keepReviewTree(teamId, unit.name, unit.round, (
        tree: prepared.trees.lastOrNull ?? prepared.head,
        head: prepared.head,
      ));
      return (
        own: UnitRows.isReport(unit) ? null : prepared.remade.lastOrNull,
      );
    } on ReviewWorktreeException catch (error) {
      // A report has no patch of its own that its member could mend.
      if (error.patch == null || UnitRows.isReport(unit)) {
        await _reviewUnmade(unit, error.message);
        return null;
      }
      _unmadeReviews.remove(unit.id)?.again.cancel();
      await _bounce(
        unit,
        'its patch doesn\'t apply on ${place.head} now: ${error.message}'
        '${await _logNamed(unit, error)}',
      );
      return null;
    }
  }

  /// Over how many tokens [unit]'s holder compacts before it's handed
  /// [unit], as the team's settings say: a reviewer before a unit's first
  /// review, an implementer before a unit it starts; 0 always; null never.
  int? _thresholdFor(TeamUnit unit) {
    final workflow = settings.current;
    return switch (unit.status) {
      UnitStatus.review when unit.round == 1 => workflow.compactReviewer,
      UnitStatus.queued => workflow.compactImplementer,
      _ => null,
    };
  }

  /// Whether member chat [chatId] starts fresh before it's handed [unit]
  /// (S125): its role says `between-units`, [unit] is one it hasn't held,
  /// a unit's first review or one it starts, the moments [_thresholdFor]
  /// compacts at, and it has had a turn. A unit's later rounds come into
  /// the session as it stands.
  Future<bool> _freshFirst(int chatId, TeamUnit unit) async =>
      _mayStartFresh(chatId, unit) &&
      await agents.startsFresh(chatId) == StartsFresh.betweenUnits;

  /// Whether member chat [chatId] starts fresh before it's handed [unit]
  /// when its role says `between-units` ([_freshFirst]): [unit] is one it
  /// hasn't held, a unit's first review or one it starts, and it has had a
  /// turn. False for no [unit].
  bool _mayStartFresh(int chatId, TeamUnit? unit) {
    final first = switch (unit?.status) {
      UnitStatus.review => unit!.round == 1,
      UnitStatus.queued => true,
      _ => false,
    };
    return first && compactor?.list.lastTurnEndedAtOf(chatId) != null;
  }

  /// Starts member chat [chatId]'s agent fresh before its next unit, as its
  /// role says (S125), by Start fresh's own path, at its rest, as its
  /// record's fresh start goes ([AgentService.startFreshByRole]), as
  /// [_compact] goes in at it: then waits until the fresh agent rests, as
  /// [_compact] waits for a compaction's end. Returns whether its unit goes
  /// on now: not when its record holds it for its next rest, as when your
  /// message began a turn while its role was read, or a task of its runs
  /// (S156), which it's asked once (S368): its record starts it then, and
  /// the fresh session is handed its unit at its first rest. One that
  /// fails to start is logged, and its unit is handed on the session as it
  /// stands.
  Future<bool> _startFresh(int chatId) async {
    // Asked already: its record holds it (S368).
    if (agents.recordOf(chatId)?.choices.fresh ?? false) return false;
    try {
      if (!await _unlessClosed(agents.startFreshByRole(chatId))) {
        _log(
          'chat $chatId didn\'t rest to start fresh: its unit waits for its '
          'next rest',
        );
        return false;
      }
    } on _Stopped {
      rethrow;
    } on Object catch (error) {
      _log('chat $chatId didn\'t start fresh before its unit: $error');
      return true;
    }
    final rested = await _unlessClosed(
      agents.until(
        chatId,
        (record) =>
            !record.choices.fresh &&
            record.openMove == null &&
            record.phase == m.AgentPhase.resting,
        timeout: freshWait,
      ),
    );
    if (rested == null) {
      _log('chat $chatId didn\'t rest in time once fresh: its unit goes on');
    }
    return true;
  }

  /// Whether member chat [chatId] compacts before it's handed [unit]: the
  /// settings say so ([_thresholdFor]), it has had a turn, and its context
  /// is over the threshold.
  bool _compactsFirst(int chatId, TeamUnit unit) {
    final threshold = _thresholdFor(unit);
    final list = compactor?.list;
    if (threshold == null || list?.lastTurnEndedAtOf(chatId) == null) {
      return false;
    }
    return threshold == 0 || (list?.contextTokensOf(chatId) ?? 0) > threshold;
  }

  /// Compacts member chat [chatId]'s agent before it's handed [unit], as
  /// its record's compaction for it (compaction.md, One path): it goes in
  /// at its rest, then the unit waits for that record's one end, done or
  /// not seen, with no wait of its own. Returns whether the unit goes on:
  /// not when its record refused the ask, as with its switch off
  /// (compaction-path/p3 A), when it's handed as it stands.
  Future<bool> _compact(int chatId, TeamUnit unit) async {
    if (compactor == null) return true;
    final asked = await agents.ask(chatId, m.UnitCompact(unit.name));
    if (asked is! m.Moved) return true;
    // Its ask, the one it opened or the one it joined.
    bool asks(m.CompactionRec it) =>
        it.open &&
        it.asks.any(
          (ask) => ask.cause == m.CompactionFor.unit && ask.unit == unit.name,
        );
    await _unlessClosed(
      agents.until(chatId, (record) => !record.compactions.any(asks)),
    );
    return true;
  }

  /// How often a review that can't be made is tried again (S703).
  static const reviewAgainEvery = Duration(minutes: 1);

  /// The units whose review can't be made now (S703; [_reviewUnmade]), by
  /// their ids: the round it's of, why, whether their coordinator was told
  /// that of them, and their next try.
  final _unmadeReviews =
      <int, ({int round, String why, bool told, Timer again})>{};

  /// Whether [unit]'s review, of the round it's in, can't be made now
  /// ([_reviewUnmade]): it holds no other unit of its reviewer's queue
  /// ([_nextToHand]).
  bool _isUnmade(TeamUnit unit) =>
      unit.status == UnitStatus.review &&
      _unmadeReviews[unit.id]?.round == unit.round;

  /// Leaves [unit] in review, handed to no one, its review not made for
  /// [why], which says nothing of its patch (S703): git failed for a reason
  /// of its own, or its team's worktree isn't where its settings put it.
  /// Its member can't mend either, so it isn't sent back. It holds itself
  /// alone: its reviewer is handed the next of its queue whose review can
  /// be made, and this one keeps its place, tried again each minute
  /// ([_triedAgain]). Its coordinator is woken, once while it's for the
  /// same reason, and once for all the units that reason holds.
  Future<void> _reviewUnmade(TeamUnit unit, String why) => _locked(() async {
    final id = unit.id!;
    final teamId = unit.coordinatorChatId;
    final before = _unmadeReviews.remove(id);
    before?.again.cancel();
    // One held meanwhile is looked at anew once it's released.
    if (_closed || _units[id]?.status != UnitStatus.review) return;
    final toldBefore = before != null && before.why == why && before.told;
    final toldOfAnother = _unmadeReviews.entries.any(
      (each) =>
          each.value.told &&
          each.value.why == why &&
          _units[each.key]?.coordinatorChatId == teamId,
    );
    _unmadeReviews[id] = (
      round: unit.round,
      why: why,
      told: toldBefore || !toldOfAnother,
      again: _timer(reviewAgainEvery, () => unawaited(_triedAgain(id))),
    );
    _soonByName(teamId, unit.reviewer);
    if (toldBefore || toldOfAnother) return;
    await _writeLines(unit, [
      _wakeOf(
        unit,
        'unit ${unit.name}\'s review can\'t be made: $why · it stays in '
        'review, tried again each minute',
      ),
    ]);
  });

  /// Tries unit [id]'s review again, which couldn't be made
  /// ([_reviewUnmade]), whatever its reviewer does meanwhile: made, it's in
  /// its place in the queue again, and handed at its reviewer's next rest.
  /// One no longer in review, or handed in again since, is looked at as any
  /// other of the queue.
  Future<void> _triedAgain(int id) async {
    final unit = _units[id];
    if (_closed || unit == null) return;
    try {
      if (!_isUnmade(unit)) {
        _unmadeReviews.remove(id);
      } else if (await _untilClosed(() => _reviewMade(unit)) == null) {
        return;
      }
    } on Object catch (error) {
      _unmadeReviews.remove(id);
      _log('could not make unit ${unit.name}\'s review again: $error');
    }
    _soonByName(unit.coordinatorChatId, unit.reviewer);
  }

  /// Sends [unit]'s review back to its member, for [text]: its patch
  /// doesn't apply where its review is made now.
  Future<void> _bounce(TeamUnit unit, String text) => _locked(() async {
    final current = _units[unit.id];
    if (current == null || current.status != UnitStatus.review) return;
    final saved = await _write(
      current.copyWith(status: UnitStatus.fixing, handedAt: _now().toUtc()),
      steps: [_stepOf(UnitStepKind.findings, 'ruddr', text: text)],
      lines: [
        ?_lineTo(
          current.member,
          current,
          'unit ${current.name}: $text · bring it up to date, then ruddr '
          'unit done ${current.name} --patch <file>',
        ),
      ],
    );
    _changed(saved);
  });

  // The stall.

  /// Times the next stall: a unit in a member's hand with no step while
  /// the member rests, its own shells ended, and waits on nothing it
  /// recorded, for the settings' stall (S297): a wake it asked, until its
  /// line went in, its agent's open interruption, or its question or block
  /// on the unit, while it waits on its coordinator. Once a wait ends, the
  /// stall counts from then. A unit waiting for its hand, the next to hand
  /// to a member with none in hand, stalls as one in it does, from the
  /// latest of its member's rest, its hand coming free and its own last
  /// step; one in it counts from its hand at the earliest, as one whose
  /// hand came late (S360).
  ///
  /// The members looked at are those something moved for (S711): their
  /// units ([UnitRows.takeMoved]), their chat's row or record ([_soon]) or
  /// a wake they asked ([wakesMoved]); and those whose stall is due.
  void _timeStalls() {
    _stallTimer?.cancel();
    _stallTimer = null;
    if (_closed) return;
    final stall = settings.current.stall;
    if (stall == null) {
      _stallsFrom.clear();
      _untimed = true;
      return;
    }
    final now = _now();
    final members = {
      ..._units.takeMoved(),
      if (_untimed) ..._units.members,
      for (final MapEntry(key: member, value: from) in _stallsFrom.entries)
        if (!from.add(stall).isAfter(now)) member,
    };
    _untimed = false;
    for (final member in members) {
      if (_stallFrom(member, stall, now) case final from?) {
        _stallsFrom[member] = from;
      } else {
        _stallsFrom.remove(member);
      }
    }
    DateTime? soonest;
    for (final from in _stallsFrom.values) {
      if (soonest == null || from.isBefore(soonest)) soonest = from;
    }
    if (soonest != null) {
      _stallTimer = _timerAt(soonest.add(stall).difference(now), _timeStalls);
    }
  }

  /// Stalls each unit of [member]'s whose [stall] has passed [now], and
  /// returns since when the next of the others counts, null for none.
  DateTime? _stallFrom(UnitMember member, Duration stall, DateTime now) {
    final (:teamId, :name) = member;
    final units = [
      for (final unit in _units.of(member))
        if (_holderOf(unit) == name) unit,
    ];
    if (units.isEmpty) return null;
    final chatId = _chatNamed(teamId, name)?.id;
    if (chatId == null) return null;
    // Its next, while it has none in hand (S360).
    final next = _inHandOf(teamId, name) == null
        ? _nextToHand(teamId, name)?.id
        : null;
    DateTime? soonest;
    var looked = false;
    for (final unit in units) {
      final handed = unit.handedAt != null;
      if (handed) {
        _freeSince.remove(chatId);
      } else if (_inQueue(unit) && unit.id == next) {
        _freeSince.putIfAbsent(chatId, () => now);
      } else {
        continue;
      }
      if (unit.stalledAt != null || _asking.contains(unit.id)) continue;
      if (!looked) {
        looked = true;
        if (_waitsOn(chatId)) {
          _waiting.add(chatId);
        } else if (_waiting.remove(chatId) &&
            _restingSince.containsKey(chatId)) {
          _restingSince[chatId] = now;
        }
      }
      final since = _restingSince[chatId];
      if (since == null || _waiting.contains(chatId)) continue;
      final from = [
        since,
        unit.steppedAt,
        if (handed) unit.handedAt! else ?_freeSince[chatId],
      ].reduce((a, b) => a.isAfter(b) ? a : b);
      if (!from.add(stall).isAfter(now)) {
        unawaited(_stalled(unit, stall));
      } else if (soonest == null || from.isBefore(soonest)) {
        soonest = from;
      }
    }
    return soonest;
  }

  /// Whether [unit], not handed, stands in its holder's queue: one that
  /// may be its next to hand ([_nextToHand]).
  static bool _inQueue(TeamUnit unit) => switch (unit.status) {
    UnitStatus.queued ||
    UnitStatus.working ||
    UnitStatus.fixing ||
    UnitStatus.review => true,
    _ => false,
  };

  /// Whether [unit], not handed, waits for its hand: [holder] has none in
  /// hand, and [unit] is its next to hand (S360).
  bool _nextFor(TeamUnit unit, String holder) =>
      _inHandOf(unit.coordinatorChatId, holder) == null &&
      _nextToHand(unit.coordinatorChatId, holder)?.id == unit.id;

  /// A wake each of [chatIds] asked was asked, dropped or told (S297;
  /// [Wakes]): what a member's stall waits on moved, so its next stall is
  /// timed again, from now for one whose wait ended as it rests.
  void wakesMoved(Iterable<int> chatIds) {
    for (final chatId in chatIds) {
      if (agents.chat(chatId) case final chat?) _touch(chat);
    }
    _timeStalls();
  }

  /// Has member [chat]'s stall timed again ([_timeStalls]); nothing for a
  /// chat in no team.
  void _touch(Chat chat) {
    if ((chat.coordinatorChatId, chat.memberName) case (
      final teamId?,
      final name?,
    )) {
      _units.touch((teamId: teamId, name: name));
    }
  }

  /// Whether member chat [chatId] waits on what it recorded (S297): a wake
  /// it asked, waiting or fired with its line still owed, or its agent's
  /// own open interruption, which Ruddr tries again or which waits on you,
  /// as its record holds it, a failed login's included. Its question or
  /// block on its unit holds that unit alone ([_asking]).
  bool _waitsOn(int chatId) =>
      (wakes?.waitsFor(chatId) ?? false) ||
      agents.recordOf(chatId)?.interruption != null;

  /// What [unit]'s holder, chat [chatId], last waited on of the waits it
  /// recorded that ended since [unit] was handed (S297), in the stall's
  /// words: its wake, its line gone in or itself dropped then, asked before
  /// [unit] came or after, or its question or block on [unit], answered
  /// then; null for none. The one that ended last is the one it last
  /// waited on.
  Future<String?> _lastWaitOf(TeamUnit unit, int chatId) async {
    final since = unit.handedAt!;
    final holder = _holderOf(unit) ?? '';
    final (wakes, asked, answered) = await withSession(
      (session) async => (
        await WakeAsk.db.find(
          session,
          where: (t) =>
              t.chatId.equals(chatId) &
              // A review's waited on nothing (S712).
              t.kind.notEquals(WakeKind.review) &
              ((t.toldAt >= since) | (t.droppedAt >= since)),
        ),
        await UnitStep.db.findFirstRow(
          session,
          where: (t) =>
              t.unitId.equals(unit.id!) &
              t.kind.inSet({UnitStepKind.asked, UnitStepKind.blocked}) &
              t.by.equals(holder) &
              (t.at >= since),
          orderBy: (t) => t.at.desc(),
        ),
        await UnitStep.db.findFirstRow(
          session,
          where: (t) =>
              t.unitId.equals(unit.id!) &
              t.kind.equals(UnitStepKind.answered) &
              (t.at >= since),
          orderBy: (t) => t.at.desc(),
        ),
      ),
    );
    final waits = <({DateTime at, String what})>[
      for (final wake in wakes)
        if (wake.toldAt ?? wake.droppedAt case final ended?)
          (at: ended, what: '${Wakes.waitedOn(wake)}, by w${wake.id}'),
      if (asked != null)
        (
          // Its answer ends it; one asked after the last answer waits
          // still, and holds the unit ([_asking]).
          at: switch (answered) {
            final answer? when !answer.at.isBefore(asked.at) => answer.at,
            _ => asked.at,
          },
          what: asked.kind == UnitStepKind.blocked
              ? 'your answer to its block'
              : 'your answer to its question',
        ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    return waits.firstOrNull?.what;
  }

  Future<void> _stalled(TeamUnit unit, Duration stall) async {
    try {
      // What its holder last waited on, of the waits its rows keep, read
      // before the units' lock (S613): a hand or a holder that changed since
      // stalls it no more, as its next look times it again ([_timeStalls]).
      final looked = _units[unit.id];
      final lookedAt = looked?.handedAt;
      final lookedBy = looked == null
          ? null
          : _chatNamed(looked.coordinatorChatId, _holderOf(looked) ?? '')?.id;
      final last = looked == null || lookedAt == null || lookedBy == null
          ? null
          : await _lastWaitOf(looked, lookedBy);
      await _locked(() => _stalledAs(unit, stall, lookedAt, lookedBy, last));
    } finally {
      // One whose write didn't take is due still: its holder is looked at
      // again with the next move of any.
      if (_holderOf(unit) case final name?) {
        _units.touch((teamId: unit.coordinatorChatId, name: name));
      }
    }
  }

  /// [_stalled]'s write, within the units' lock: [unit]'s stall, once it
  /// still stalls as it was looked at, handed at [lookedAt] to chat
  /// [lookedBy], which last waited on [last].
  Future<void> _stalledAs(
    TeamUnit unit,
    Duration stall,
    DateTime? lookedAt,
    int? lookedBy,
    String? last,
  ) async {
    final current = _units[unit.id];
    if (current == null || current.stalledAt != null) return;
    final name = _holderOf(current) ?? '';
    // In its hand, or still the next to hand to it, its hand free.
    final handed = current.handedAt != null;
    if (!handed && !_nextFor(current, name)) return;
    final holder = _chatNamed(current.coordinatorChatId, name);
    // It still rests, and waits on nothing it recorded.
    if (holder == null ||
        !_restingSince.containsKey(holder.id) ||
        _waitsOn(holder.id!)) {
      return;
    }
    final String line;
    if (handed) {
      if (current.handedAt != lookedAt || holder.id != lookedBy) return;
      line =
          'unit ${current.name} stalls: $name rests with no step for '
          '${saidDuration(stall)}, waiting on nothing it recorded · '
          '${last == null ? 'it recorded no wait for ${current.name}' : 'it last waited on $last'}';
    } else {
      line =
          'unit ${current.name} stalls: $name has rested '
          '${saidDuration(stall)} and wasn\'t handed it · ruddr agent peek '
          '$name';
    }
    await _write(
      current.copyWith(stalledAt: _now().toUtc()),
      steps: [_stepOf(UnitStepKind.stalled, 'ruddr')],
      lines: [_wakeOf(current, line)],
    );
  }

  // The rows.

  /// Saves [unit]'s row whole, and keeps it: for a row whose place alone
  /// moves.
  Future<TeamUnit> _save(TeamUnit unit) async {
    final saved = await withSession(
      (session) => TeamUnit.db.updateRow(session, unit),
    );
    _units[saved.id!] = saved;
    _told(saved);
    // Its coordinator's Today and Next (S102).
    await state?.unitChanged(saved);
    return saved;
  }

  /// Writes [unit]'s row whole, a new one inserted, with its [steps], the
  /// [lines] they owe, and its item's line for where it stands now
  /// ([_itemOf]; [StateService.unitItem]), in one transaction, so a restart
  /// finds all of them or none: no file copies them (team/p7 C). Then keeps
  /// them, tells its coordinator's state of the unit (S102), and sends or
  /// gathers the lines, each after the item says it. A step but the
  /// stall's own clears its stall, and the wake it asked ([_wake]). What
  /// [also] writes goes in the same transaction, and the lines it owes
  /// with the unit's (S372: its rows). A hand clears the wake that told
  /// its holder rests with nothing to start (S439; [_idleWakes]), and
  /// deletes it while it still gathers, not told.
  ///
  /// A land that waits its turn ([_waits]) with [unit] in it, which isn't
  /// passed with the patch it was called with any more, held, dropped or
  /// given back, ends in the same transaction with no check, and wakes the
  /// coordinator, as a land refused at its commit does (L300; [_unpassed]).
  Future<TeamUnit> _write(
    TeamUnit unit, {
    List<_Step> steps = const [],
    List<_Line> lines = const [],
    ({List<int> units, String words, bool failed})? landEnds,
    UnitLand? land,
    Future<List<_Line>> Function(Session session, Transaction transaction)?
    also,
  }) async {
    final at = _now().toUtc();
    final unpassed = land == null ? _unpassed(unit, at) : null;
    final ended = unpassed == null
        ? unit
        : unit.copyWith(landFailed: unpassed.ends.words);
    final row = steps.any((step) => step.kind != UnitStepKind.stalled)
        ? ended.copyWith(steppedAt: at, stalledAt: null, wokeAt: null)
        : ended;
    final ending = land ?? unpassed?.land;
    final ends = landEnds ?? unpassed?.ends;
    final owing = [...lines, ?unpassed?.wake];
    // A hand ends its holder's stretch with nothing to start (S439): the
    // wake that told of it is cleared with it, so the next wakes again,
    // and one still gathering goes, as what it tells no longer stands.
    final handedTo =
        row.handedAt != null &&
            row.handedAt != (row.id == null ? null : _units[row.id]?.handedAt)
        ? _chatNamed(row.coordinatorChatId, _holderOf(row) ?? '')?.id
        : null;
    final idle = handedTo == null ? null : _idleWakes[handedTo];
    final gathering = idle != null && _lines.containsKey(idle.id);
    final state = this.state;
    // The asks to be woken its step fired, and the other units' rows a
    // failed land wrote, kept once it's committed.
    var woken = const <WakeAsk>[];
    final failedToo = <TeamUnit>[];
    // Its rows in as few statements as they allow, none read back but
    // what's new, whose ids are kept (S599).
    Future<(TeamUnit, List<UnitLine>)> written(
      Future<void> Function(Session session, Transaction transaction) item,
    ) => withSession(
      (session) => session.db.transaction((transaction) async {
        final TeamUnit saved;
        if (row.id == null) {
          saved = await TeamUnit.db.insertRow(
            session,
            row,
            transaction: transaction,
          );
        } else {
          await TeamUnit.db.update(
            session,
            [row],
            transaction: transaction,
            noReturn: true,
          );
          saved = row;
        }
        await UnitStep.db.insert(
          session,
          [
            for (final step in steps)
              UnitStep(
                unitId: saved.id!,
                at: at,
                kind: step.kind,
                by: step.by,
                round: step.round ?? saved.round,
                text: step.text,
                patchSha: step.patchSha,
                base: step.base,
                over: step.over,
              ),
          ],
          transaction: transaction,
          noReturn: true,
        );
        final owed = await _insertLines(
          session,
          [
            for (final line in [
              ...owing,
              ...?await also?.call(session, transaction),
            ])
              UnitLine(
                chatId: line.chatId,
                unitId: saved.id!,
                at: at,
                line: line.line,
                wakes: line.wakes,
              ),
          ],
          transaction: transaction,
        );
        await item(session, transaction);
        if (idle != null && gathering) {
          await UnitLine.db.deleteRow(session, idle, transaction: transaction);
        } else if (idle != null) {
          await UnitLine.db.updateRow(
            session,
            idle.copyWith(idleChatId: null),
            columns: (t) => [t.idleChatId],
            transaction: transaction,
          );
        }
        // The land that ends with it (S164).
        if (ending != null) {
          await _writeByKey(session, ending, transaction: transaction);
        }
        // The other units of a land that committed nothing keep its words
        // too ([row] keeps them for its own), in one batch.
        if (ends case (:final units, :final words, failed: true)) {
          failedToo.addAll([
            for (final id in units)
              if (id != saved.id && _units[id] != null)
                _units[id]!.copyWith(landFailed: words),
          ]);
          await TeamUnit.db.update(
            session,
            failedToo,
            columns: (t) => [t.landFailed],
            transaction: transaction,
            noReturn: true,
          );
        }
        // The asks waiting for a land that ends with it (S157).
        if ((wakes, ends) case (final wakes?, final ends?)) {
          woken = await wakes.firingLand(
            session,
            transaction,
            ends.units,
            (_) => ends.words,
          );
        }
        return (saved, owed);
      }),
    );
    // Where a parked one waits, as the parked step it's written with says,
    // else as its last park did, a hold since or not (S310).
    final parking = [
      for (final step in steps)
        if (step.kind == UnitStepKind.parked) step,
    ].lastOrNull;
    final parkedThere = parking == null
        ? _atCoordinator.contains(row.id)
        : parking.text == _parkedAtCoordinator;
    final atCoordinator = row.status == UnitStatus.parked && parkedThere;
    final (saved, owed) = state == null
        ? await written((_, _) async {})
        : await state.unitItem(
            row.coordinatorChatId,
            _itemOf(
              row,
              atCoordinator: atCoordinator,
              before: row.id == null ? null : _units[row.id],
            ),
            written,
          );
    _units[saved.id!] = saved;
    // With its row, before anything is waited for: the row's write has its
    // members' stalls timed again ([UnitRows.takeMoved]), and a look in
    // between would time them by a question already answered.
    for (final step in steps) {
      switch (step.kind) {
        case UnitStepKind.asked || UnitStepKind.blocked:
          _asking.add(saved.id!);
        case UnitStepKind.added || UnitStepKind.stalled:
          break;
        case _:
          _asking.remove(saved.id!);
      }
    }
    if (handedTo != null && idle != null) {
      _idleWakes.remove(handedTo);
      if (gathering) {
        // Its coordinator's wakes gather again from the first left, as
        // after those told ([given]): one younger would wait for none.
        _lines.remove(idle.id);
        _gathers.remove(idle.chatId)?.cancel();
        _gatherFor(idle.chatId);
      }
    }
    if (parking != null) {
      if (parkedThere) {
        _atCoordinator.add(saved.id!);
      } else {
        _atCoordinator.remove(saved.id!);
      }
    }
    for (final unit in failedToo) {
      _units[unit.id!] = unit;
    }
    if (unpassed != null) {
      _open.remove(unpassed.land.key);
      _uncount(unpassed.land.key);
      // Its head's check here, whose checker is free then (S885).
      if (_pullChecks.containsKey(unpassed.land.key)) {
        _run(() => _pullRunCancelled(unpassed.land));
      }
    }
    _told(saved);
    // Its coordinator's Today and Next, its steps' bars (S102).
    await state?.unitChanged(saved);
    _keep(owed);
    // The asks its step fired, owed once its own lines are kept, so those
    // its wakes gather take them along ([gathering]).
    wakes?.fired(woken);
    return saved;
  }

  /// The land that waits its turn ([_waits]) with [unit] in it, once
  /// [unit] isn't passed with the patch it was called with any more (L300):
  /// ended at [at], its words, and its coordinator's wake, which names the
  /// units of it still passed for their findings, as [_landEnded] does.
  /// Null when [unit] lands so still, or no land waits with it: one a
  /// checker took keeps its way, refused at its commit ([_landCommitted]).
  ({
    UnitLand land,
    ({List<int> units, String words, bool failed}) ends,
    _Line wake,
  })?
  _unpassed(TeamUnit unit, DateTime at) {
    final id = unit.id;
    if (id == null) return null;
    final waiting = _open.values
        .where((land) => _waits(land) == 1 && land.units.contains(id))
        .firstOrNull;
    if (waiting == null) return null;
    final entry = _entriesOf(
      waiting,
    ).where((each) => each.unit == id).firstOrNull;
    if (entry != null && _landsAs(entry, unit)) return null;
    final words =
        'not landed: ${unit.name} is ${_statusOf(unit)}, so nothing was '
        'checked';
    final units = [
      for (final each in waiting.units)
        if (each == id) unit else ?_units[each],
    ];
    final passed = [
      for (final each in units)
        if (each.id != id && each.status == UnitStatus.passed) each.name,
    ];
    return (
      land: waiting.copyWith(
        phase: LandPhase.failed,
        endedAt: at,
        words: words,
      ),
      ends: (units: waiting.units, words: words, failed: true),
      wake: _wakeOf(
        unit,
        [
          '${_landNamed(waiting)} $words',
          if (passed.isNotEmpty && !_isLine(waiting))
            'ruddr unit findings ${passed.join(' or ')} gives it back',
        ].join(' · '),
      ),
    );
  }

  /// [lines], owed on [unit] with no step of its: written as [_write]
  /// writes a step's (L228).
  Future<void> _writeLines(TeamUnit unit, List<_Line> lines) async {
    final at = _now().toUtc();
    final owed = await withSession(
      (session) => session.db.transaction(
        (transaction) => _insertLines(session, [
          for (final line in lines)
            UnitLine(
              chatId: line.chatId,
              unitId: unit.id!,
              at: at,
              line: line.line,
              wakes: line.wakes,
            ),
        ], transaction: transaction),
      ),
    );
    _keep(owed);
  }

  /// The coordinators whose teams land on project [name]'s own branch
  /// (S473), its row's id [projectId]: those of the units' rows, their
  /// chats alive and in that project, but a team's that its project's
  /// `teams:` give a branch of their own, by its name, or in a worktree
  /// beside the project's [folder] that isn't it, which is another
  /// repository's branch of that name, or no place at all (S571;
  /// [_placeOf]); in their chats' order. A project's nightly wakes them.
  List<int> coordinatorsLandingOn(
    int projectId,
    String name, {
    String? folder,
  }) {
    final land = settings.current.projects[name];
    final own = folder == null ? null : Repositories.trimmed(folder);
    final chats = <int>{};
    for (final unit in _units.values) {
      final chat = agents.chat(unit.coordinatorChatId);
      if (chat == null || chat.projectId != projectId) continue;
      final team = chat.name == null ? null : land?.teams[chat.name];
      if (team?.branch case final branch? when branch != land?.branch) {
        continue;
      }
      if (team?.worktree case final named?
          when own != null && named != own.split('/').last) {
        continue;
      }
      chats.add(unit.coordinatorChatId);
    }
    return chats.toList()..sort();
  }

  /// Writes [line], a wake owed to coordinator chat [chatId] on no unit's
  /// step, with what [write] writes, in one transaction, and keeps it to be
  /// told as the units' wakes go, gathered (S372: its rows; [RuleRows]).
  /// While [over]'s wake, one written so before, is owed still, it goes in
  /// its place, due when that one was, as [over]'s line says it (L535).
  /// Returns its id, and whether it went in that place.
  Future<({int id, bool inPlace})> wakeWith(
    int chatId,
    String line,
    Future<void> Function(Session session, Transaction transaction) write, {
    ({int id, String line})? over,
  }) => _locked(
    () async => (await _owedWake(chatId, line, write: write, over: over))!,
  );

  /// Writes [line], a wake owed to coordinator chat [chatId] on no unit's
  /// step, with what [write] writes, in one transaction, and keeps it to be
  /// told, in [over]'s place while that one is owed ([wakeWith]); with
  /// [once], none when that chat was owed that line on no unit's step
  /// before (S438). Returns what [wakeWith] does, null for none. Within
  /// the units' lock.
  ///
  /// One it takes the place of as that is typed in is told again with it:
  /// what it says is told twice at worst, never lost.
  Future<({int id, bool inPlace})?> _owedWake(
    int chatId,
    String line, {
    Future<void> Function(Session session, Transaction transaction)? write,
    ({int id, String line})? over,
    bool once = false,
  }) async {
    final at = _now().toUtc();
    // Read before the transaction, which holds the writer for its writes
    // alone (S599): no line is written but under the units' lock.
    if (once &&
        await withSession(
              (session) => UnitLine.db.findFirstRow(
                session,
                where: (t) =>
                    t.chatId.equals(chatId) &
                    t.unitId.equals(null) &
                    t.line.equals(line),
              ),
            ) !=
            null) {
      return null;
    }
    final before = over == null ? null : _lines[over.id];
    final owed = await withSession(
      (session) => session.db.transaction((transaction) async {
        await write?.call(session, transaction);
        if (before != null) {
          await UnitLine.db.deleteRow(
            session,
            before,
            transaction: transaction,
          );
        }
        return _insertLine(
          session,
          UnitLine(
            chatId: chatId,
            at: before?.at ?? at,
            line: before == null ? line : over!.line,
            wakes: true,
          ),
          transaction: transaction,
        );
      }),
    );
    if (before != null) _lines.remove(before.id);
    _keep([owed]);
    return (id: owed.id!, inPlace: before != null);
  }

  /// Keeps [owed], lines just written, until they're told: a member's due
  /// at once, and its member looked at, which wakes it while it's paused
  /// ([_consider], S344); a coordinator's wakes gathered.
  void _keep(List<UnitLine> owed) {
    for (final line in owed) {
      _lines[line.id!] = line;
    }
    for (final line in owed) {
      if (line.wakes) {
        _gatherFor(line.chatId);
      } else {
        if (!_owed.isClosed) _owed.add(line.chatId);
        _soon(line.chatId);
      }
    }
  }

  /// The land whose end handed [unit] on, as its release's step by Ruddr
  /// names it, `A244 landed as abc1234` (S428; [_releaseHeldUntil]), when
  /// that release is its last hold's or release's, and no done came since;
  /// else null, as for one handed on by [release], or a review's new round.
  Future<String?> _landReleased(TeamUnit unit) async => _landReleasedIn(
    await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) =>
            t.unitId.equals(unit.id!) &
            t.kind.inSet({
              UnitStepKind.held,
              UnitStepKind.released,
              UnitStepKind.done,
            }),
        orderBy: (t) => t.id,
      ),
    ),
  );

  /// What [steps], a unit's in their order, say of the land that ended its
  /// hold ([_landReleased]): the text of its last hold's, release's or
  /// done's step when that's a release by Ruddr; else null.
  static String? _landReleasedIn(List<UnitStep> steps) {
    final last = steps
        .where(
          (step) =>
              step.kind == UnitStepKind.held ||
              step.kind == UnitStepKind.released ||
              step.kind == UnitStepKind.done,
        )
        .lastOrNull;
    return last != null &&
            last.kind == UnitStepKind.released &&
            last.by == 'ruddr'
        ? last.text
        : null;
  }

  /// [unit]'s last step of [kind], or null.
  Future<UnitStep?> _lastStep(TeamUnit unit, UnitStepKind kind) async =>
      (await withSession(
        (session) => UnitStep.db.find(
          session,
          where: (t) => t.unitId.equals(unit.id!) & t.kind.equals(kind),
          orderBy: (t) => t.id,
        ),
      )).lastOrNull;

  /// After [unit] changed: its member and its reviewer each looked at for
  /// its next, unless not [consider], and the stall timed again.
  void _changed(TeamUnit unit, {bool consider = true}) {
    if (consider) {
      _soonByName(unit.coordinatorChatId, unit.member);
      _soonByName(unit.coordinatorChatId, unit.reviewer);
    }
    _timeStalls();
  }

  // The item: the coordinator's state's line for where a unit stands,
  // written with its rows.

  /// The line [unit]'s item takes for where it stands, which its write
  /// writes with its rows ([_write]), and where the item stands from all
  /// its units, [unit] as it is now among them ([_standingOf]); null for a
  /// unit with no item. A new item is the unit's: its title, a feature or
  /// a fix as it is (S102), parked [atCoordinator] or not. The line
  /// repeats when [before], the unit's row before the write, had the same
  /// item and the same line: a step that changes neither its status, its
  /// round, its reviewer nor where it's parked, which adds no line to the
  /// item's history (S331; state.md, An item's history).
  UnitItem? _itemOf(
    TeamUnit unit, {
    required bool atCoordinator,
    TeamUnit? before,
  }) {
    final block = unit.item;
    if (block == null) return null;
    final (:upNext, :done) = _standingOf(unit);
    final (:line, :who) = _itemLineOf(unit, atCoordinator: atCoordinator);
    return (
      block: block,
      unit: unit.name,
      line: line,
      repeats:
          before != null &&
          before.item == block &&
          _itemLineOf(
                before,
                atCoordinator:
                    before.status == UnitStatus.parked &&
                    _parkedAtItsCoordinator(before),
              ).line ==
              line,
      who: who,
      done: done,
      upNext: upNext,
      makes: (title: unit.title, kind: unit.kind),
    );
  }

  /// [unit]'s line on its item for where it stands, parked
  /// [atCoordinator] or not, and the members it puts on the item when it
  /// names them.
  ({String line, List<String>? who}) _itemLineOf(
    TeamUnit unit, {
    required bool atCoordinator,
  }) {
    ({String line, List<String>? who}) item(String line, {List<String>? who}) =>
        (line: line, who: who);
    return switch (unit.status) {
      UnitStatus.queued => item('${unit.name} · queued for ${unit.member}'),
      UnitStatus.working => item(
        '${unit.name} · ${unit.member} works on it',
        who: [unit.member],
      ),
      UnitStatus.review when unit.reviewer == null => item(
        '${unit.name} · with its coordinator, round ${unit.round}',
        who: [unit.member],
      ),
      UnitStatus.review => item(
        '${unit.name} · in review, round ${unit.round} · ${unit.reviewer}',
        who: [unit.member, ?unit.reviewer],
      ),
      UnitStatus.fixing => item(
        '${unit.name} · ${_roundsFindings(unit)} · ${unit.member} fixes them',
        who: [unit.member],
      ),
      UnitStatus.passed => item(
        '${unit.name} · ${_statusOf(unit)}',
        who: [unit.member, ?unit.reviewer],
      ),
      UnitStatus.parked when atCoordinator => item(
        '${unit.name} · parked, round ${unit.round}: its coordinator lands '
        'it with its flags, or splits it',
      ),
      UnitStatus.parked => item(
        '${unit.name} · parked, round ${unit.round}: waits for your decision',
      ),
      UnitStatus.held => item('${unit.name} · held'),
      UnitStatus.dropped => item('${unit.name} · dropped'),
      // Its report by a link, which the app draws as its file's chip, a
      // click away (S794).
      UnitStatus.landed when UnitRows.isReport(unit) => item(
        '${unit.name} · ${_endedAs(unit)} · '
        '[its report](${Uri.file(_reportOf(unit)).path})',
      ),
      UnitStatus.landed => item('${unit.name} · ${_endedAs(unit)}'),
    };
  }

  /// Where [unit]'s item stands from its units (S102; state.md, Today and
  /// Next), [unit] as it is now among them: done once each is landed or
  /// dropped; under way while one of them is started and neither landed
  /// nor dropped; else up next, one waiting to start, those landed beside
  /// it, as when a unit joins one done.
  ({bool upNext, bool done}) _standingOf(TeamUnit unit) {
    final under = [
      for (final other in _units.values)
        if (other.id != unit.id &&
            other.coordinatorChatId == unit.coordinatorChatId &&
            other.item == unit.item)
          other,
      unit,
    ];
    final open = [
      for (final each in under)
        if (each.status != UnitStatus.dropped) each,
    ];
    if (open.every((each) => each.status == UnitStatus.landed)) {
      return (upNext: false, done: true);
    }
    final underWay = open.any(
      (each) => each.status != UnitStatus.landed && !_waitsToStart(each),
    );
    return (upNext: !underWay, done: false);
  }

  // Who and which.

  /// Who calls a verb, every unit it may name read by then ([whole]).
  Future<Chat> _caller(String token) async {
    final caller = await team.callerOf(token);
    await whole;
    return caller;
  }

  Future<Chat> _coordinator(String token) async {
    final caller = await _caller(token);
    if (caller.coordinatorChatId != null) {
      throw _invalid('only your coordinator does that');
    }
    return caller;
  }

  Future<Chat> _member(String token) async {
    final caller = await _caller(token);
    if (caller.coordinatorChatId == null || caller.memberName == null) {
      throw _invalid('only a member of a team does that');
    }
    return caller;
  }

  static int _teamOf(Chat caller) => caller.coordinatorChatId ?? caller.id!;

  /// What team [teamId] calls the agent of chat [chatId]: its member's name,
  /// `coordinator` for its own; null for no live chat of its (S722).
  String? nameIn(int teamId, int chatId) => switch (agents.chat(chatId)) {
    final chat? when _teamOf(chat) == teamId => _nameOf(chat),
    _ => null,
  };

  static String _nameOf(Chat caller) =>
      caller.memberName ?? TeamService.coordinator;

  /// Team [teamId]'s member named [name], the newest, live ones first.
  Chat? _chatNamed(int teamId, String name) {
    final coordinator = agents.chat(teamId);
    if (coordinator == null) return null;
    try {
      return team.chatNamed(coordinator, name);
    } on AgentException {
      return null;
    }
  }

  /// Team [teamId]'s unit named [name], its case aside; null for none.
  TeamUnit? _named(int teamId, String name) => _units.named(teamId, name);

  /// Team [teamId]'s unit named [name]. Throws [AgentException] `notFound`
  /// for none.
  TeamUnit _unitIn(int teamId, String name) =>
      _named(teamId, name) ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: _name.hasMatch(name)
            ? 'no unit $name in your team'
            : 'no unit $name in your team: a unit is named as S79',
      ));

  /// The unit [caller] reviews named [unit], in review: its reviewer's, or
  /// the coordinator's at its gate for a light one.
  TeamUnit _reviewedBy(Chat caller, String unit) {
    final reviewed = _unitIn(_teamOf(caller), unit);
    final name = _nameOf(caller);
    final reviews = reviewed.reviewer == null
        ? caller.coordinatorChatId == null
        : reviewed.reviewer == name;
    if (!reviews) {
      throw _invalid(
        reviewed.reviewer == null
            ? '${reviewed.name} is light: the coordinator reviews it'
            : '${reviewed.name} is ${reviewed.reviewer}\'s to review',
      );
    }
    if (reviewed.status != UnitStatus.review) {
      throw _invalid(
        '${reviewed.name} is ${_statusOf(reviewed)}, not in '
        'review',
      );
    }
    return reviewed;
  }

  /// The passed unit named [unit] when [caller] is its coordinator, who
  /// gives it back with findings (S110); null for any other caller, or a
  /// unit not passed, which [_reviewedBy] takes.
  ///
  /// Throws [AgentException] `invalid` for one landing now, its land under
  /// way, and for one that goes in with others while their line waits its turn
  /// too: that line would land it still, as its reading there is its pass
  /// ([_landsAs]).
  TeamUnit? _passedOf(Chat caller, String unit) {
    if (caller.coordinatorChatId != null) return null;
    final named = _unitIn(_teamOf(caller), unit);
    if (named.status != UnitStatus.passed) return null;
    // One whose land waits its turn goes back, and its land leaves the
    // queue unchecked (L300; [_unpassed]).
    if (_landOfUnit(named.id!) case final land?
        when _waits(land) == 0 || _goesIn(named)) {
      throw _invalid('${named.name} ${_inLand(land, named)}');
    }
    return named;
  }

  /// The round from which a reviewer's findings park their unit at its
  /// coordinator, to land with its flags or split (S310; team/p15 A: "a
  /// unit at its fourth round comes to you"), as its parked step says
  /// ([_parkedAtCoordinator]); a repeat parks it earlier, for the owner.
  static const _parksAt = 4;

  /// The parked step's words for a unit parked at round [_parksAt] on.
  static const _parkedAtCoordinator =
      'at its coordinator: land it with its flags, or split it';

  /// Whether parked [unit] waits on its coordinator, as its last parked
  /// step says ([_atCoordinator]), rather than on the owner, for a repeat.
  bool _parkedAtItsCoordinator(TeamUnit unit) =>
      _atCoordinator.contains(unit.id);

  /// Refuses a reviewer's findings [text] of [unit] whose kinds hold no
  /// unit (S310; team/p15 A, design page 46, item 1): nits and flags alone,
  /// which ride the pass, and, from round 2, findings with no blocker, or
  /// a blocker that says neither `meets:`, how the owner meets it, nor
  /// `regression:`, the fix it broke ([saysHowItHolds]). Words with no
  /// kind's line go as findings on round 1 alone.
  ///
  /// Throws [AgentException] `invalid`, with the rule.
  void _heldByKind(TeamUnit unit, String text) {
    final items = findingsIn(text);
    final round = unit.round;
    final pass = "ruddr unit pass ${unit.name} <<'MD'";
    if (items.isNotEmpty &&
        items.every(
          (item) =>
              item.kind == FindingKind.nit || item.kind == FindingKind.flag,
        )) {
      throw _invalid(
        'nits and flags never hold a unit: they ride the pass, '
        '$pass',
      );
    }
    if (round < 2) return;
    final blockers = [
      for (final item in items)
        if (item.kind == FindingKind.blocker) item.text,
    ];
    if (blockers.isEmpty) {
      throw _invalid(
        "round $round's findings hold no blocker: from round 2, only a "
        'blocker holds a unit (team/p15 A), and the rest ride the pass, '
        '$pass',
      );
    }
    final unsaid = [
      for (final (at, blocker) in blockers.indexed)
        if (!saysHowItHolds(blocker)) '${at + 1}',
    ];
    if (unsaid.isEmpty) return;
    final one = unsaid.length == 1;
    throw _invalid(
      "round $round's blocker${one ? '' : 's'} ${wordList(unsaid)} "
      "say${one ? 's' : ''} neither how the owner meets "
      "${one ? 'it' : 'them'} (meets:) nor the fix ${one ? 'it' : 'they'} "
      'broke (regression:), as a blocker does from round 2 (team/p15 A): '
      "say one, or make ${one ? 'it a flag, which rides' : 'them flags, '
                'which ride'} the pass",
    );
  }

  void _mustBeMembers(TeamUnit unit, Chat caller) {
    if (unit.member != caller.memberName) {
      throw _invalid('${unit.name} is ${unit.member}\'s');
    }
  }

  /// The lane and the reviewer of a unit of [member]'s, its line in the
  /// settings' over its [role]'s (agents-cli/p1 2; [memberLane]), [review]
  /// naming another reviewer.
  ({String lane, String? reviewer}) _laneFor(
    String member,
    String? review,
    AgentRole? role,
  ) {
    final workflow = settings.current;
    final defaults = memberLane(workflow, member, role: role);
    final lane = defaults.lane;
    final settled = workflow.lanes[lane];
    if (settled == null) {
      throw _invalid('the team\'s settings have no lane $lane');
    }
    if (settled.byCoordinator) {
      if (review != null) {
        throw _invalid('$member\'s lane, $lane, is reviewed by you');
      }
      return (lane: lane, reviewer: null);
    }
    final reviewer = review ?? defaults.reviewer;
    if (reviewer == null) {
      throw _invalid(
        '$member has no reviewer in the team\'s settings: name '
        'one with --review',
      );
    }
    return (lane: lane, reviewer: reviewer);
  }

  /// `ruddr team check` (agents-cli/p1 2; SPEC §20): after an edit of
  /// `team.yaml` or a role, reads both as they are now, and prints what it
  /// read, each of the caller's members' lane and reviewer with where they
  /// come from, and each role whose file is yours and its project's and
  /// differs ([teamCheck]). It changes nothing: a unit's lane is read as
  /// it's added or moved.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, or naming each file it can't
  /// read, a line each.
  Future<String> checkTeam(String token) async {
    final caller = await _coordinator(token);
    final roles = agents.roles;
    final projectId = caller.projectId;
    final project = projectId == null
        ? null
        : await agents.templatesOf(projectId);
    try {
      return teamCheck(
        teamYaml: File(settings.path).existsSync(),
        teamYamlRefusal: settings.refusal,
        workflow: settings.current,
        roles: roles == null
            ? const []
            : await roles.readEach(project: project),
        members: [
          for (final member in await team.list(token))
            (name: member.name, role: member.role),
        ],
      );
    } on TeamCheckRefused catch (refused) {
      throw _invalid('$refused');
    }
  }

  /// The role [member] runs in, as its file holds it now, which gives its
  /// units' lane and reviewer unless the settings' line for it overrides
  /// them (agents-cli/p1 2); null for none.
  ///
  /// Throws [AgentException] `invalid` for a role whose file can't be
  /// read.
  Future<AgentRole?> _roleOf(Chat member) async =>
      (await agents.roleFileOf(member))?.role;

  Lane _laneOf(TeamUnit unit) =>
      settings.current.lanes[unit.lane] ??
      TeamWorkflow.fallback.lanes[unit.lane] ??
      TeamWorkflow.fallback.lanes['standard']!;

  /// Whether [unit] is over: landed or dropped.
  static bool _isOver(TeamUnit unit) => UnitRows.isOver(unit);

  /// Whether [unit] hasn't started: queued, or held before it started.
  static bool _waitsToStart(TeamUnit unit) =>
      unit.status == UnitStatus.queued ||
      (unit.status == UnitStatus.held && unit.heldFrom == UnitStatus.queued);

  /// Each open land's runs, by the lock its runner holds while its check,
  /// its after-land script or its after-step runs (S163; machine.md,
  /// Server and hc's parts; S227), as the land's own files name them
  /// ([_checkFiles], [_afterFiles], [_stepFiles]), beside its worktree,
  /// named by its key: the units it lands, and the command it runs, its
  /// checks' first lines as they run, one after another, its after-land
  /// script, or the after-step it's at.
  Map<String, ({List<String> units, String command})> get landRuns => {
    for (final land in _open.values)
      if (land.worktree != null) ...{
        _checkFiles(land).run.lock: (
          units: _landNames(land),
          command: [
            for (final check in land.checks)
              check.trim().split('\n').first.trim(),
          ].join(' && '),
        ),
        if (land.place.after case final after?)
          _afterFiles(land, land.afterRuns ?? 0).lock: (
            units: _landNames(land),
            command: after,
          ),
      },
    for (final land in _stepping.values)
      if ((land.worktree, land.steps?.elementAtOrNull(land.stepsRun ?? 0))
          case (_?, final step?))
        _stepFiles(land, step).lock: (
          units: _landNames(land),
          command: step.after ?? '',
        ),
  };

  /// Told each time an open land may have moved ([landsFor]; S892).
  void Function()? onLands;

  /// The coordinators whose lands Ruddr sees to now, by their chats (S892): its
  /// check, its merge and what comes after go on with no agent at work. Not
  /// one that waits for something that isn't its to bring: a merge GitHub
  /// refuses by a setting of `main`'s, or a CI it never started, each told to
  /// its coordinator once.
  Set<int> get landsFor => {
    for (final land in _open.values)
      if (land.pullRequest?.refusedAt == null &&
          land.pullRequest?.unstartedWoke != true)
        land.coordinatorChatId,
  };

  /// The unit the member in chat [chatId] has in hand, by name (S163):
  /// one it fixes, else one it works on or reviews, handed to it; null for
  /// none, or a chat that's no member.
  String? inHandOf(int chatId) => _heldIn(chatId)?.name;

  /// What the member in chat [chatId] is on, as its row tells it (A480):
  /// the unit [inHandOf] names, its title, and whether it reviews it.
  ChatUnit? onUnitOf(int chatId) => switch (_heldIn(chatId)) {
    final unit? => ChatUnit(
      name: unit.name,
      title: unit.title,
      reviews: unit.status == UnitStatus.review,
    ),
    null => null,
  };

  /// The unit the member in chat [chatId] has in hand ([_inHandOf]); null
  /// for none, or a chat that's no member.
  TeamUnit? _heldIn(int chatId) {
    final chat = team.agents.chat(chatId);
    final (coordinator, name) = (chat?.coordinatorChatId, chat?.memberName);
    if (coordinator == null || name == null) return null;
    return _inHandOf(coordinator, name);
  }

  /// The unit member [name] of team [teamId] has in hand: one it fixes, else
  /// one it works on or reviews, handed to it.
  TeamUnit? _inHandOf(int teamId, String name) {
    final inHand = _handedTo(teamId, name);
    return inHand
            .where((unit) => unit.status == UnitStatus.fixing)
            .firstOrNull ??
        inHand.firstOrNull;
  }

  /// The units handed to member [name] of team [teamId] that it fixes, works
  /// on or reviews, in the order they were added.
  List<TeamUnit> _handedTo(int teamId, String name) => [
    for (final unit in _units.of((teamId: teamId, name: name)))
      if (unit.handedAt != null &&
          ((unit.member == name &&
                  (unit.status == UnitStatus.working ||
                      unit.status == UnitStatus.fixing)) ||
              (unit.reviewer == name && unit.status == UnitStatus.review)))
        unit,
  ];

  /// The unit member [name] of team [teamId] is handed next: one released
  /// to it, else its first queued that waits for no land, else the first
  /// done waiting for its review, but one whose review can't be made now
  /// (S703; [_isUnmade]).
  TeamUnit? _nextToHand(int teamId, String name) {
    for (final unit in _queueOf(teamId, name)) {
      if (unit.handedAt != null || unit.status == UnitStatus.held) continue;
      if (unit.status == UnitStatus.queued && _waitsForLand(unit)) continue;
      if (_isUnmade(unit)) continue;
      return unit;
    }
    return null;
  }

  /// Whether [unit] waits for the land of the unit it starts after: until
  /// that one is landed, and its land's after-land script is done.
  bool _waitsForLand(TeamUnit unit) {
    final first = unit.afterLand;
    if (first == null) return false;
    final landed = _named(unit.coordinatorChatId, first);
    return landed?.status != UnitStatus.landed || _landEnding(landed!.id!);
  }

  /// Whether [unit] is its member's to build, now or in its turn: not in
  /// review or after it, nor held there.
  static bool _toBuild(TeamUnit unit) => switch (unit.status) {
    UnitStatus.queued || UnitStatus.working || UnitStatus.fixing => true,
    UnitStatus.held =>
      unit.heldFrom != UnitStatus.review &&
          unit.heldFrom != UnitStatus.passed &&
          unit.heldFrom != UnitStatus.parked,
    _ => false,
  };

  /// Member [name]'s queue in team [teamId]: what it has in hand, then the
  /// units it builds in their order, then those it reviews as they came.
  List<TeamUnit> _queueOf(int teamId, String name) {
    bool builds(TeamUnit unit) => unit.member == name && _toBuild(unit);
    bool reviews(TeamUnit unit) =>
        unit.reviewer == name &&
        (unit.status == UnitStatus.review ||
            (unit.status == UnitStatus.held &&
                unit.heldFrom == UnitStatus.review));
    final units = _units.of((teamId: teamId, name: name));
    final mine = [
      for (final unit in units)
        if (builds(unit)) unit,
    ]..sort((a, b) => a.place.compareTo(b.place));
    final toReview = [
      for (final unit in units)
        if (reviews(unit)) unit,
    ]..sort((a, b) => (a.doneAt ?? a.addedAt).compareTo(b.doneAt ?? b.addedAt));
    final all = [...mine, ...toReview];
    final inHand = _inHandOf(teamId, name);
    return [?inHand, ...all.where((unit) => unit.id != inHand?.id)];
  }

  /// The place after [after] in [member]'s queue, else after its last,
  /// the places after it moved down one: those of its units still queued
  /// or held alone (S597), in one statement and one tell, as no queue
  /// holds the others again.
  Future<int> _placeAfter(int teamId, String member, TeamUnit? after) async {
    final theirs = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId && unit.member == member) unit,
    ];
    if (after == null) {
      return theirs.fold<int>(
            0,
            (last, unit) => unit.place > last ? unit.place : last,
          ) +
          1;
    }
    final place = after.place + 1;
    final moved = [
      for (final unit in theirs)
        if (unit.place >= place && _placedAgain.contains(unit.status))
          unit.copyWith(place: unit.place + 1),
    ];
    if (moved.isEmpty) return place;
    await withSession(
      (session) => session.db.unsafeExecute(
        'UPDATE "team_unit" SET "place" = "place" + 1 '
        'WHERE "id" IN (SELECT "value" FROM json_each(\$1))',
        parameters: QueryParameters.positional([
          jsonEncode([for (final unit in moved) unit.id]),
        ]),
      ),
    );
    for (final unit in moved) {
      _units[unit.id!] = unit;
      _told(unit);
    }
    await state?.unitsChanged(moved);
    return place;
  }

  /// What a unit's add or move places again after it ([_placeAfter]):
  /// those still waiting to start, queued or held (S597).
  static const _placedAgain = {UnitStatus.queued, UnitStatus.held};

  /// The place before [member]'s first.
  Future<int> _placeFirst(int teamId, String member) async {
    final theirs = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId && unit.member == member) unit,
    ];
    return theirs.fold<int>(
          1,
          (first, unit) => unit.place < first ? unit.place : first,
        ) -
        1;
  }

  /// The unit of team [teamId] named [over] that a unit is built over, as
  /// `unit add --over` and `unit move --over` name it (L519): null for no
  /// [over]; for an [unit] there, never [unit] itself, nor one built over
  /// it, by way of others too ([_circleOf]).
  ///
  /// Throws [AgentException]: `notFound` for a unit the team hasn't;
  /// `invalid` for one landed or dropped, or one that would build [unit]
  /// over itself.
  TeamUnit? _baseOf(int teamId, String? over, {TeamUnit? unit}) {
    if (over == null) return null;
    final base = _unitIn(teamId, over);
    if (_isOver(base)) {
      throw _invalid(
        '${base.name} is ${_statusOf(base)}: build over a unit not landed '
        'yet',
      );
    }
    if (unit == null) return base;
    if (base.id == unit.id) {
      throw _invalid('${unit.name} isn\'t built over itself');
    }
    if (_circleOf(base, unit) case final via?) {
      throw _invalid(
        '${base.name} is built over ${unit.name}'
        '${via.isEmpty ? '' : ' by way of ${_namesOf(via)}'}: ${unit.name} '
        'isn\'t built over itself',
      );
    }
    return base;
  }

  /// The units [base] is built over on the way to [unit], [base] left out,
  /// when [base] is built over [unit] (L519): empty for one built over it
  /// directly; null for one not built over it at all.
  List<TeamUnit>? _circleOf(TeamUnit base, TeamUnit unit) {
    final via = <TeamUnit>[];
    final seen = {base.id};
    var at = base;
    while (at.overUnit != null) {
      final over = _named(at.coordinatorChatId, at.overUnit!);
      if (over == null) return null;
      if (over.id == unit.id) return via;
      if (!seen.add(over.id)) return null;
      via.add(over);
      at = over;
    }
    return null;
  }

  /// How long a done's refusal looks for the base its patch applies over
  /// ([_baseItAppliesOver]) before it goes out without one (L519): a done
  /// answers within the CLI's wait.
  static const _hintWithin = Duration(seconds: 5);

  /// The unit of [unit]'s team not landed yet that [patch], which doesn't
  /// apply on [place]'s HEAD [at] over [unit]'s [chain], as [conflict]
  /// says, applies over, its own chain first (L519): one with a patch that
  /// changes one of the files it conflicts in, as only such a patch can be
  /// what [patch] was made over, not [unit] nor one in [chain], nor one
  /// built over [unit] ([_circleOf]), the last done first; null for none,
  /// and once [_hintWithin] has passed.
  ///
  /// Nothing is made again for it, which outlasts it, so each is sorted
  /// ([MigrationRemake.sort]). But where it's the making that failed
  /// ([ReviewWorktreeException.unmade]), its sources merge over any unit:
  /// only one it applies over as it was written, nothing left out, is what
  /// it was made over (S759).
  Future<TeamUnit?> _baseItAppliesOver(
    TeamUnit unit,
    List<TeamUnit> chain,
    String patch,
    ReviewWorktreeException conflict,
    _Place place,
    String at,
  ) async {
    final files = conflict.files;
    if (files.isEmpty) return null;
    final looking = Stopwatch()..start();
    final skip = {unit.id, for (final each in chain) each.id};
    final candidates = <TeamUnit>[];
    for (final each in _units.openIn(unit.coordinatorChatId)) {
      if (each.round == 0 ||
          skip.contains(each.id) ||
          _circleOf(each, unit) != null) {
        continue;
      }
      final String text;
      try {
        text = await File(await _patchToLand(each)).readAsString();
      } on FileSystemException {
        continue;
      }
      if (patchedFilesOf(text).any(
        (file) => files.contains(file.to) || files.contains(file.from),
      )) {
        candidates.add(each);
      }
    }
    candidates.sort(
      (a, b) => (b.doneAt ?? b.addedAt).compareTo(a.doneAt ?? a.addedAt),
    );
    for (final base in candidates) {
      if (looking.elapsed >= _hintWithin) return null;
      final String? words;
      try {
        words = await worktrees.check(
          place.folder,
          [
            ...await _patchesOf([..._overChain(base), base]),
            patch,
          ],
          at: at,
          what: ReviewWorktrees.reviewOf([unit.name]),
          migrations: conflict.unmade
              ? MigrationRemake.none
              : MigrationRemake.sort,
          generators: _generatorsOf(place.project),
        );
      } on ReviewWorktreeException {
        // Git's own failure (S703): no hint.
        return null;
      }
      if (words == null) return base;
    }
    return null;
  }

  /// The units [unit] is built over, base first, whose patches apply before
  /// its own: the one it names, the one that one names, and so on, while
  /// each hasn't landed and has a patch. One whose result is a report has
  /// none to apply, reported or not, and those under it still do (S794).
  List<TeamUnit> _overChain(TeamUnit unit) {
    final chain = <TeamUnit>[];
    final seen = {unit.id};
    var at = unit;
    while (at.overUnit != null) {
      final over = _named(at.coordinatorChatId, at.overUnit!);
      if (over == null || over.round == 0 || !seen.add(over.id)) break;
      if (!UnitRows.isReport(over)) {
        if (over.status == UnitStatus.landed) break;
        chain.insert(0, over);
      }
      at = over;
    }
    return chain;
  }

  /// The patch each unit in [chain] lands now ([_patchToLand]).
  Future<List<String>> _patchesOf(List<TeamUnit> chain) async => [
    for (final unit in chain) await _patchToLand(unit),
  ];

  /// The patch [unit] lands, its round's (S513): the one its pass made
  /// with its reviewer's tests ([UnitFiles.passedPatchOf]) when its sha256
  /// is the unit's, else its done's ([landingPatchOf]). A member's next
  /// round builds on it.
  Future<String> _patchToLand(TeamUnit unit) =>
      landingPatchOf(unit, unit.round, sha: unit.patchSha);

  /// [chain]'s names, as `S79 and S80`.
  static String _namesOf(List<TeamUnit> chain) =>
      wordList([for (final unit in chain) unit.name]);

  /// What [entries] commit, listed ([wordList]): each unit by its name, and
  /// your own commit by its message's first line.
  String _entriesNamed(List<LandEntry> entries) => wordList([
    for (final entry in entries)
      switch (entry.unit) {
        null => 'your commit "${entry.message.split('\n').first}"',
        final id => _units[id]?.name ?? '#$id',
      },
  ]);

  /// Who has [unit] in hand while it's handed: its reviewer in review, else
  /// its member.
  static String? _holderOf(TeamUnit unit) =>
      unit.status == UnitStatus.review ? unit.reviewer : unit.member;

  // What's printed.

  /// What `ruddr unit next` prints of [unit] for [caller], the member it's
  /// handed to.
  Future<String> _nextOf(TeamUnit unit, Chat caller) async {
    final way = programOf(caller.agentKind)?.textWay ?? TextWay.piped;
    final teamId = unit.coordinatorChatId;
    final brief = await files.readBrief(teamId, unit.name);
    final steps = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) => t.unitId.equals(unit.id!),
        orderBy: (t) => t.id,
      ),
    );
    String? last(UnitStepKind kind) =>
        steps.where((step) => step.kind == kind).lastOrNull?.text;
    final review = unit.status == UnitStatus.review;
    final coordinator = agents.chat(teamId);
    final over = _overChain(unit);
    final applied = [
      if (over.isNotEmpty)
        '${wordList([for (final each in over) '${each.name}\'s'])} '
            'patch${over.length > 1 ? 'es' : ''}',
      if (!UnitRows.isReport(unit)) 'its patch',
    ];
    final name = review ? unit.reviewer ?? unit.member : unit.member;
    final rulings = _rulingsIn(steps);
    final missed = review ? _missedBy(name, steps) : const <UnitStep>[];
    return [
      _headOf(unit),
      // The land that ended its hold, as its hand-off's line names it
      // (S428).
      if (_landReleasedIn(steps) case final released?)
        'its hold ended: $released',
      'brief ${files.briefOf(teamId, unit.name)}',
      ..._queueAfter(teamId, name, unit),
      if (review) ...[
        // A report's may have needed none ([_reviewMade]).
        if (coordinator != null &&
            (!UnitRows.isReport(unit) ||
                await files.readReviewTree(teamId, unit.name, unit.round) !=
                    null))
          if (await _placeOf(coordinator, checked: false) case final place)
            'worktree ${await worktrees.pathOf(place.folder, unit.name)}, '
                'at ${place.head}${applied.isEmpty ? '' : ' with '
                          '${wordList(applied)} applied'}',
        if (unit.patchSha case final sha?)
          'patch ${files.patchOf(teamId, unit.name, unit.round)} · sha256 $sha',
        ?_reportLine(unit),
        if (_laneOf(unit).tests == 'reviewer' && !UnitRows.isReport(unit))
          'its lane, ${unit.lane}: you rewrite its tests',
        if (unit.reviewer != null && unit.round >= 2)
          'from this round on: a blocker says meets: how the owner meets it, '
              'or regression: the fix it broke; the rest are flags, which '
              'ride the pass',
        if (unit.round >= 3)
          'from this round on: a blocker that repeats what an earlier round '
              'fixed goes with --repeats',
        if (unit.reviewer != null && unit.round >= _parksAt)
          'from this round on: findings park it at its coordinator, to land '
              'with its flags or split',
        if (missed.isNotEmpty) ...[
          'before its review came to you:',
          for (final step in missed) ..._stepLinesOf(unit, step, whole: true),
        ],
        for (final ruled in rulings)
          'its ruling, on its release for round ${ruled.round}: review '
              'against it, and raise no finding it overrules\n${ruled.ruling}',
        if (last(UnitStepKind.done) case final note?) 'its note:\n$note',
      ] else if (unit.status == UnitStatus.fixing) ...[
        for (final ruled in rulings)
          '${_rulingHead(ruled.round)}\n${ruled.ruling}',
        // The patch its pass made with its reviewer's tests (S513).
        if (await _patchToLand(unit) case final passed
            when passed != files.patchOf(teamId, unit.name, unit.round))
          'its patch that passed, with its reviewer\'s tests: $passed · '
              'sha256 ${unit.patchSha?.substring(0, 12)}: build your next '
              'round on it',
        'findings${_inRound(unit)}:\n${last(UnitStepKind.findings) ?? ''}',
      ],
      '',
      brief?.trimRight() ?? '(its brief is gone)',
      '',
      if (!review && unit.reportSha == null)
        'where its result is a report, with nothing to land, hand that file '
            'in: --report <file> in place of --patch',
      // Its texts given as the agent it's handed to gives one (S609).
      way.read(
        review
            ? "then: ruddr unit findings ${unit.name} <<'MD', or ruddr unit "
                  "pass ${unit.name} <<'MD', its nits and flags if any"
            : "then: ${_doneAgain(unit)} <<'MD', its note and flags; a "
                  "question: ruddr unit ask ${unit.name} <<'MD'",
      ),
    ].join('\n');
  }

  /// The start of a release's step's text that carries a ruling (L205),
  /// the ruling after it.
  static const _ruledFix = 'another fix, with this ruling: ';

  /// What comes before a ruling, for the member, on a release for round
  /// [round] (L205).
  static String _rulingHead(int round) =>
      'Released for round $round with this ruling. Where a finding below '
      'disagrees with it, the ruling stands.';

  /// The rulings [steps], a unit's, were released with (L205), in order,
  /// each with the round it was released for.
  static List<({int round, String ruling})> _rulingsIn(List<UnitStep> steps) =>
      [
        for (final step in steps)
          if (step.kind == UnitStepKind.released)
            if (step.text case final text? when text.startsWith(_ruledFix))
              (round: step.round + 1, ruling: text.substring(_ruledFix.length)),
      ];

  /// The steps on a unit, of its [steps], that its reviewer [reviewer]
  /// missed as its review moved to it (S395): its findings and its
  /// questions with their answers before its last move to [reviewer], and
  /// the answers given since to a question asked before it, a correction
  /// too, which its old reviewer's session held, until [reviewer] gives
  /// its own findings or pass on it; none for a review that didn't move to
  /// it.
  static List<UnitStep> _missedBy(String reviewer, List<UnitStep> steps) {
    final moved = steps.lastIndexWhere(
      (step) =>
          step.kind == UnitStepKind.moved &&
          reviewMoveIn(step.text)?.to == reviewer,
    );
    if (moved < 0) return const [];
    final since = steps.skip(moved + 1).toList();
    final reviewed = since.any(
      (step) =>
          step.by == reviewer &&
          (step.kind == UnitStepKind.findings ||
              step.kind == UnitStepKind.passed),
    );
    if (reviewed) return const [];
    // An answer answers the last question before it ([answer]): those
    // since the move, before any question since, answer one before it.
    final answeredSince = since
        .takeWhile(
          (step) =>
              step.kind != UnitStepKind.asked &&
              step.kind != UnitStepKind.blocked,
        )
        .where((step) => step.kind == UnitStepKind.answered);
    return [
      for (final step in steps.take(moved))
        if (step.kind
            case UnitStepKind.findings ||
                UnitStepKind.asked ||
                UnitStepKind.blocked ||
                UnitStepKind.answered)
          step,
      ...answeredSince,
    ];
  }

  /// Where [unit]'s report of its last done is kept, and its sha256 (S794),
  /// as `ruddr unit show` and its reviewer's `ruddr unit next` say them;
  /// null for a done with none.
  String? _reportLine(TeamUnit unit) => switch (unit.reportSha) {
    final sha? => 'report ${_reportOf(unit)} · sha256 $sha',
    null => null,
  };

  /// Where the report of [unit]'s last done is kept (S794).
  String _reportOf(TeamUnit unit) =>
      files.reportOf(unit.coordinatorChatId, unit.name, unit.round);

  /// [unit]'s [step]'s lines in `ruddr unit show`: its time, kind, who and
  /// round, then its text. A question, blocking or not, and its answer print
  /// whole, indented under that line (L307): the member and its reviewer agree
  /// on the map a question holds; with [whole], any step does, as `--notes`
  /// asks (S794), and as a review's move gives its new reviewer the findings it
  /// missed (S395). A pass gives its note's first line on that line, and the
  /// rest, its nits and flags (S310), indented under it. Any other step gives
  /// its text's first line on that line. A whole text keeps its lines as they
  /// were written, but the empty ones around them.
  List<String> _stepLinesOf(
    TeamUnit unit,
    UnitStep step, {
    bool whole = false,
  }) {
    // The one that ended a report is a land's, for what waits for one
    // (S794; [_ends]).
    final kind = step.kind == UnitStepKind.landed && UnitRows.isReport(unit)
        ? _reported
        : step.kind.name;
    final head =
        '  ${timeNamed(step.at, null)} $kind by ${step.by}'
        '${step.round > 0 ? ', round ${step.round}' : ''}';
    final text = step.text;
    if (text == null) return [head];
    final question = switch (step.kind) {
      UnitStepKind.asked ||
      UnitStepKind.blocked ||
      UnitStepKind.answered => true,
      _ => false,
    };
    if (whole || question) {
      return [
        '$head:',
        for (final line
            in text
                .trimRight()
                .replaceFirst(RegExp(r'^(?:[ \t]*\n)+'), '')
                .split('\n'))
          line.trim().isEmpty ? '' : '    $line',
      ];
    }
    if (step.kind == UnitStepKind.passed) {
      return [
        '$head: ${text.split('\n').first}',
        for (final line in text.split('\n').skip(1)) '    $line',
      ];
    }
    return ['$head: ${text.split('\n').first}'];
  }

  /// [unit]'s first line: its name, title, status and people.
  String _headOf(TeamUnit unit) => [
    'unit ${unit.name} · ${unit.title}',
    _statusOf(unit),
    '${unit.lane}: ${unit.member}'
        '${unit.reviewer == null ? ', at the coordinator\'s gate' : ', reviewed by ${unit.reviewer}'}',
    if (unit.overUnit case final over?) 'over $over',
    if (unit.item case final item?) 'item $item',
  ].join(' · ');

  /// Member [name]'s queue in team [teamId] after [unit], as `ruddr unit
  /// next` says it, from the rows (team/p7 C): a line for each, its name,
  /// its status and its title; none for none.
  List<String> _queueAfter(int teamId, String name, TeamUnit? unit) {
    final after = [
      for (final queued in _queueOf(teamId, name))
        if (queued.id != unit?.id)
          '  ${queued.name} · ${_statusOf(queued)} · ${queued.title}',
    ];
    return [
      if (after.isNotEmpty) ...[
        unit == null ? 'your queue:' : 'your queue after it:',
        ...after,
      ],
    ];
  }

  /// Where [unit] stands, in words.
  String _statusOf(TeamUnit unit) => switch (unit.status) {
    UnitStatus.queued when _waitsForLand(unit) =>
      'queued, after ${unit.afterLand}\'s land',
    UnitStatus.review => 'in review, round ${unit.round}',
    UnitStatus.fixing => 'fixing ${_roundsFindings(unit)}',
    UnitStatus.passed when _goesIn(unit) =>
      'passed · goes in with ${unit.goesInWith}',
    UnitStatus.passed => 'passed, round ${unit.round}',
    UnitStatus.parked => 'parked, round ${unit.round}',
    UnitStatus.held when unit.heldUntil != null =>
      'held until ${unit.heldUntil} lands',
    UnitStatus.held => 'held',
    UnitStatus.landed when UnitRows.isReport(unit) => _reported,
    final status => status.name,
  };

  /// [unit]'s round after what came of it, as `, round 2`; nothing for one
  /// never handed in here, as one read by mail alone (S1031).
  static String _inRound(TeamUnit unit) =>
      unit.round == 0 ? '' : ', round ${unit.round}';

  /// [unit]'s findings by their round, as `round 2's findings`; `its findings`
  /// for one never handed in here, as one read by mail alone (S1031).
  static String _roundsFindings(TeamUnit unit) =>
      unit.round == 0 ? 'its findings' : 'round ${unit.round}\'s findings';

  /// How a unit whose result is a report reads once it passed (S794),
  /// where one whose patch landed reads as landed.
  static const _reported = 'reported';

  /// How landed [unit] ended, in words: `landed as c4c1659`; `landed` with
  /// no commit known; `reported` for one whose result is a report (S794).
  String _endedAs(TeamUnit unit) => UnitRows.isReport(unit)
      ? _reported
      : switch (_landedAs[unit.id]) {
          final commit? => 'landed as $commit',
          null => 'landed',
        };

  static String _ordinal(int n) => switch (n % 100) {
    11 || 12 || 13 => '${n}th',
    _ => switch (n % 10) {
      1 => '${n}st',
      2 => '${n}nd',
      3 => '${n}rd',
      _ => '${n}th',
    },
  };

  /// Forgets what's kept here of [chatIds], deleted (S101; agents.md,
  /// Delete), whose rows went with their chats': a coordinator's units and
  /// their files, each one's lines, and the timers and marks of them.
  ///
  /// Within the units' lock, what's kept in memory, and the delete of each
  /// land of theirs that ended, written in one statement; after it, those
  /// lands' worktrees by git and their rows ([_deleteByKey]), then their
  /// units' folders (S613). Their lands that ended are read before the
  /// lock, by the columns it takes (S613): once their chats' delete began,
  /// a land of theirs ends no more ([_Forgotten]).
  Future<void> forgetChats(Iterable<int> chatIds) async {
    final ids = chatIds.toSet();
    final ended = await withSession(
      (session) => _landRows(
        session,
        where:
            '${_columnOf(UnitLand.t.coordinatorChatId)} IN '
            '(SELECT "value" FROM json_each(@chats)) AND '
            '${_columnOf(UnitLand.t.phase)} IN (@landed, @failed, @split)',
        parameters: {
          'chats': jsonEncode([...ids]),
          'landed': LandPhase.landed.name,
          'failed': LandPhase.failed.name,
          'split': LandPhase.split.name,
        },
      ),
    );
    final gone = await _locked(() async {
      // Their names, as their worktrees' work is named, before the units
      // go.
      final gone = [
        for (final land in ended) (land: land, names: _unitNames(land.units)),
      ];
      final units = [
        for (final unit in _units.values)
          if (ids.contains(unit.coordinatorChatId)) unit.id!,
      ];
      for (final id in units) {
        _units.remove(id);
        _asking.remove(id);
        _landedAs.remove(id);
        _atCoordinator.remove(id);
        _coded.remove(id);
      }
      // Their open lands are let go as the run reaches them ([_letGo]);
      // those that ended go now, with what they made (S164), their delete
      // written first.
      final at = _now().toUtc();
      try {
        await withSession(
          (session) => session.db.transaction(
            (transaction) => _markDeleted(
              session,
              [
                for (final land in ended)
                  if (!land.deleted) land.key,
              ],
              at,
              transaction: transaction,
            ),
          ),
        );
      } on Object catch (error) {
        // Their coordinators' chats gone, the next start deletes them
        // still ([_deleteGone]).
        _log('could not write the delete of their lands: $error');
      }
      _lines.removeWhere((_, line) => ids.contains(line.chatId));
      // The idle wakes of the members and coordinators deleted, whose
      // rows' marks went with their chats (S439).
      _idleWakes.removeWhere(
        (member, line) => ids.contains(member) || ids.contains(line.chatId),
      );
      for (final chatId in ids) {
        _gathers.remove(chatId)?.cancel();
        _restingSince.remove(chatId);
        _waiting.remove(chatId);
        _freeSince.remove(chatId);
        _handing.remove(chatId);
        _again.remove(chatId);
      }
      return gone;
    });
    for (final (:land, :names) in gone) {
      await _deleteByKey(land.key, land.folder, names, marked: true);
    }
    for (final chatId in ids) {
      final folder = Directory(files.folderOf(chatId));
      try {
        if (await folder.exists()) await folder.delete(recursive: true);
      } on FileSystemException catch (error) {
        _log('could not remove ${folder.path}: $error');
      }
    }
  }

  /// Runs [write] under the units' lock, as their own writes do (S157):
  /// what the agents' asks to be woken write, so none comes between a
  /// land's check of its asks and its step.
  Future<T> locked<T>(Future<T> Function() write) => _locked(write);

  /// Team [teamId]'s unit [name] as it stands (S157).
  ///
  /// Throws [AgentException] `notFound` for a unit the team hasn't.
  TeamUnit unitNamed(int teamId, String name) => _unitIn(teamId, name);

  /// The commit [unit] landed as, as its landed step says; null for one
  /// that says none (S157).
  String? landedAs(TeamUnit unit) => _landedAs[unit.id];

  /// The words of [unit]'s last land, `not landed: the project's check
  /// failed with exit 3, …`, when it ended with nothing committed and no land of it was
  /// called since, as its row keeps them; else null (S157).
  String? landFailed(TeamUnit unit) =>
      _landsNow(unit.id!) ? null : _units[unit.id]?.landFailed;

  /// Whether chat [chatId]'s agent rests, for whoever waits until it does
  /// (S157): its turn over, nothing waiting on it and none of its own runs going
  /// on, a Codex's too (S896), or left at rest with no process, as Resume all or
  /// a restart leaves one (S884; [AgentService.asleep]). A unit starts one so
  /// left before it's handed to it ([_wake]), so that goes by [_rests] alone.
  bool rests(int chatId) =>
      agents.rests(chatId, m.StillRuns.nothing) || agents.asleep(chatId);

  /// Whether chat [chatId]'s wakes gather now, kept and not yet due: what
  /// comes for it meanwhile goes with them (S157).
  bool gathering(int chatId) {
    final lines = [
      for (final line in _lines.values)
        if (line.chatId == chatId) line,
    ];
    return lines.any((line) => line.wakes) &&
        _dueFor(chatId).length < lines.length;
  }

  /// Runs [write] within the units' lock, every unit read by then ([whole]).
  Future<T> _locked<T>(Future<T> Function() write) => _writes.run(() async {
    await whole;
    return await write();
  });

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  /// A verb that did nothing, as [what] says, git having failed for a reason
  /// of its own, in its [words], which say nothing of the patch (S703).
  static AgentException _gitFailed(String what, String words) => AgentException(
    kind: AgentErrorKind.failed,
    message:
        '$what, as git failed for a reason of its own: $words\n'
        'try again once it\'s mended',
  );

  /// A call that Ruddr's own stop cut short, [what] saying what it didn't do
  /// and what to do again: no refusal of what it was asked (L540).
  static AgentException _restarting(String what) => AgentException(
    kind: AgentErrorKind.unavailable,
    message: 'Ruddr is restarting, so $what again once it\'s back',
  );
}

/// A land that stops where it stands, as the units close (S164): it writes
/// nothing more, and the server, started again, takes it up.
final class _Stopped implements Exception {
  const _Stopped();
}

/// A land whose coordinator's chat was deleted (S164): it writes nothing
/// more, and is let go.
final class _Forgotten implements Exception {
  const _Forgotten();
}

/// The check here of a pull request's head (S885), in [pool], on [checker]:
/// what its [stop] waits for, once asked, and what completes as it [ended],
/// stopped or not.
final class _PullCheck {
  _PullCheck(this.pool, this.checker);

  final String pool;
  final String checker;
  Future<void>? stop;
  final ended = Completer<void>();
}

/// A land by pull request whose merge was asked and couldn't be read
/// (S425): it stays committing, read again in a minute ([_mergeUnread]).
final class _MergeUnread implements Exception {
  const _MergeUnread();
}

/// A land by pull request that ended while its pull request was read, its
/// unit no longer passed, or taken out of the queue (S425): it writes
/// nothing more.
final class _Ended implements Exception {
  const _Ended();
}

/// A land's failure in its own [words], with [tail], the last lines of
/// what failed (S164).
final class _LandEnds implements Exception {
  const _LandEnds(this.words, [this.tail = '']);

  final String words;
  final String tail;
}

/// A land's check that failed, its patches not applying included, in its
/// own [words] (S227): [tail], the last lines of what failed, for the
/// coordinator; [lines], the failing lines, for the findings that give
/// its unit back; [log], its log, when it ran; and [patch], the first of
/// its patches that didn't apply after those before it, when one didn't
/// (S361).
final class _CheckFails implements Exception {
  const _CheckFails(
    this.words, {
    this.tail = '',
    this.lines = '',
    this.log,
    this.patch,
    this.itsOwn = false,
  });

  final String words;
  final String tail;
  final String lines;
  final String? log;

  /// The patch whose unit it is, when it's one's: one that doesn't apply,
  /// unless [itsOwn].
  final String? patch;

  /// Whether [words] are [patch]'s unit's own, as a pinned test it changes
  /// with no `Changes:` (S373), else that its patch doesn't apply.
  final bool itsOwn;
}

/// What a member takes up next ([Units._aheadOf], L254).
sealed class _Ahead {
  const _Ahead();
}

/// A unit in the member's hand, which it goes on with.
final class _InHand extends _Ahead {
  const _InHand(this.unit);

  final TeamUnit unit;
}

/// A unit waiting to be handed the member, which comes as a line at its
/// rest.
final class _Waiting extends _Ahead {
  const _Waiting(this.unit);

  final TeamUnit unit;
}

/// Nothing for the member to take now.
final class _NothingAhead extends _Ahead {
  const _NothingAhead();
}

/// The open lands, by their keys ([Units._open]; S164), which tell [moved]
/// each coordinator whose land queue a change of them may move (S367): a
/// land put, saved again or taken out.
final class _OpenLands extends MapBase<String, UnitLand> {
  _OpenLands(this.moved, this.left);

  final void Function(int coordinatorChatId) moved;

  /// Told of each land removed that never moved its branch (S456): it
  /// ended without landing, or went with its chat.
  final void Function(UnitLand land) left;
  final _lands = <String, UnitLand>{};

  @override
  UnitLand? operator [](Object? key) => _lands[key];

  @override
  void operator []=(String key, UnitLand land) {
    _lands[key] = land;
    moved(land.coordinatorChatId);
  }

  @override
  void clear() {
    final coordinators = {
      for (final land in _lands.values) land.coordinatorChatId,
    };
    _lands.clear();
    coordinators.forEach(moved);
  }

  @override
  Iterable<String> get keys => _lands.keys;

  @override
  UnitLand? remove(Object? key) {
    final land = _lands.remove(key);
    if (land != null) {
      moved(land.coordinatorChatId);
      if (land.movedAt == null) left(land);
    }
    return land;
  }
}
