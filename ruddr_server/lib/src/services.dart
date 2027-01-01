import 'account/cloud_account.dart';
import 'agents/agent_service.dart';
import 'agents/found_agents.dart';
import 'agents/model_lists.dart';
import 'agents/owner_voice.dart';
import 'agents/queue_pulls.dart';
import 'agents/version_moves.dart';
import 'approvals/approval_service.dart';
import 'calls/call_service.dart';
import 'calls/devices.dart';
import 'changes/baked_changes.dart';
import 'chats/auto_resume.dart';
import 'chats/chat_deletes.dart';
import 'chats/background_views.dart';
import 'chats/chat_finds.dart';
import 'chats/chat_list.dart';
import 'chats/chat_models.dart';
import 'chats/chat_streams.dart';
import 'chats/compactions.dart';
import 'chats/pauses.dart';
import 'chats/picks.dart';
import 'chats/pictures.dart';
import 'chats/place_drafts.dart';
import 'decisions/decision_service.dart';
import 'feedback/answer_reports.dart';
import 'feedback/reported_answers.dart';
import 'generated/protocol.dart' show DraftPlace;
import 'github/github_pictures.dart';
import 'machine/app_restart.dart';
import 'machine/awake.dart';
import 'machine/core_start.dart';
import 'machine/disk_service.dart';
import 'machine/late_start.dart';
import 'machine/machine_adds.dart';
import 'machine/machine_service.dart';
import 'machine/plan_questions.dart';
import 'machine/status_lines.dart';
import 'machine/sign_ins.dart';
import 'machine/subscriptions.dart';
import 'pairing/here_key.dart';
import 'pairing/pairing.dart';
import 'pairing/wifi_listener.dart';
import 'projects/project_archives.dart';
import 'projects/project_deletes.dart';
import 'projects/project_places.dart';
import 'projects/project_renames.dart';
import 'projects/project_service.dart';
import 'projects/rail_numbers.dart';
import 'roles/roles.dart';
import 'routines/routines.dart';
import 'star/star_asks.dart';
import 'state/state_service.dart';
import 'team/housekeeping.dart';
import 'team/member_answers.dart';
import 'team/team_service.dart';
import 'terminals/chat_terminals.dart';
import 'files/files_service.dart';
import 'threads/thread_service.dart';
import 'timing/frame_times.dart';
import 'transcripts/said_files.dart';
import 'transcripts/last_words.dart';
import 'transcripts/transcript_service.dart';
import 'rows/rule_rows.dart';
import 'units/units.dart';
import 'units/tries.dart';
import 'units/wakes.dart';

/// The services the endpoints share, set up by `run` (lib/server.dart), or
/// by a test.
abstract final class RuddrServices {
  /// Who may speak for the owner (§20, Only the app speaks for you): the
  /// calls that do refuse an agent's process. Reads this machine's
  /// processes until `run` or a test sets another.
  static OwnerVoice ownerVoice = OwnerVoice();

  /// Which calls of this computer are of the account Ruddr runs in (S956):
  /// every one until `run` gives the installed server's key.
  static HereKey hereKey = const HereKey.anyAccount();

  static CloudAccount? _account;

  /// This machine's Ruddr account (S418). Throws [StateError] before `run`
  /// set it up.
  static CloudAccount get account =>
      _account ?? (throw StateError('the account is not set up'));

  static set account(CloudAccount? account) => _account = account;

  static BakedChanges? _changes;

  /// The server's build and its changes, as its install baked them (S90).
  /// Throws [StateError] before `run` set them up.
  static BakedChanges get changes =>
      _changes ?? (throw StateError('the changes are not set up'));

  static set changes(BakedChanges? changes) => _changes = changes;

  static AnswerReports? _feedback;

  /// The agents' answers you report to Ruddr's makers (S581). Throws
  /// [StateError] before `run` set it up.
  static AnswerReports get feedback =>
      _feedback ?? (throw StateError('feedback is not set up'));

  static set feedback(AnswerReports? feedback) => _feedback = feedback;

  static ReportedAnswers? _reportedAnswers;

  /// The agents' answers people reported, as an admin's own `ruddr feedback`
  /// reads them (S652). Throws [StateError] before `run` set them up.
  static ReportedAnswers get reportedAnswers =>
      _reportedAnswers ??
      (throw StateError('the reported answers are not set up'));

  static set reportedAnswers(ReportedAnswers? reportedAnswers) =>
      _reportedAnswers = reportedAnswers;

  static StarAsks? _star;

  /// Whether Ruddr asks you for a star on GitHub, and the star (S642).
  /// Throws [StateError] before `run` set it up.
  static StarAsks get star =>
      _star ?? (throw StateError('the star\'s ask is not set up'));

  static set star(StarAsks? star) => _star = star;

  static AgentService? _agents;

  /// The agents. Throws [StateError] before `run` set it up.
  static AgentService get agents =>
      _agents ?? (throw StateError('the agent service is not running'));

  static set agents(AgentService? service) => _agents = service;

  /// The agents when `run` set them up; none before.
  static AgentService? get agentsIfSet => _agents;

  static LastWords? _lastWords;

  /// The agents' last words their own records can't take (S749). Throws
  /// [StateError] before `run` set them up.
  static LastWords get lastWords =>
      _lastWords ?? (throw StateError('the last words are not set up'));

  static set lastWords(LastWords? words) => _lastWords = words;

  static TranscriptService? _transcripts;

  /// The chats' transcripts. Throws [StateError] before `run` set it up.
  static TranscriptService get transcripts =>
      _transcripts ??
      (throw StateError('the transcript service is not running'));

  static set transcripts(TranscriptService? service) => _transcripts = service;

  static BackgroundViews? _background;

  /// What runs beside each chat's turns, as you look at it (S976).
  static BackgroundViews get background =>
      _background ?? (throw StateError('the background views did not start'));

  static set background(BackgroundViews? background) =>
      _background = background;

  static ChatFinds? _finds;

  /// The searches of what was said in a chat (S758). Throws [StateError]
  /// before `run` set them up.
  static ChatFinds get finds =>
      _finds ?? (throw StateError('the finds in a chat are not set up'));

  static set finds(ChatFinds? finds) => _finds = finds;

  static ChatStreams? _chats;

  /// The chats' pages and live streams. Throws [StateError] before `run`
  /// set it up.
  static ChatStreams get chats =>
      _chats ?? (throw StateError('the chat streams are not running'));

  static set chats(ChatStreams? service) => _chats = service;

  static ChatModels? _chatModels;

  /// Every listed chat's model, one stream per device (S154). Throws
  /// [StateError] before `run` set it up.
  static ChatModels get chatModels =>
      _chatModels ?? (throw StateError('the chats\' models are not running'));

  static set chatModels(ChatModels? service) => _chatModels = service;

  static PlaceDrafts? _drafts;

  /// What you're writing in every box but a chat's own and an issue's, and
  /// all the boxes' pictures (S748). Throws [StateError] before `run` set it
  /// up.
  static PlaceDrafts get drafts =>
      _drafts ?? (throw StateError('the drafts are not set up'));

  static set drafts(PlaceDrafts? drafts) => _drafts = drafts;

  /// The pictures you send, on their way up and down (S795): the drafts'.
  static Pictures get pictures => drafts.pictures;

  static GitHubPictures? _gitHubPictures;

  /// The pictures in words on GitHub (S1037). Throws [StateError] before `run`
  /// set it up.
  static GitHubPictures get gitHubPictures =>
      _gitHubPictures ??
      (throw StateError('the pictures of GitHub are not set up'));

  static set gitHubPictures(GitHubPictures? pictures) =>
      _gitHubPictures = pictures;

  /// What [send] gives, a message sent from your box at [box], which it
  /// empties once it's taken ([PlaceDrafts.sending]); one that names no box,
  /// as an app before S748 sends, asks nothing of the drafts.
  static Future<T> sentFrom<T>(
    DraftPlace? box,
    String? sendId,
    Future<T> Function() send,
  ) => box == null ? send() : drafts.sending(box, sendId, send);

  static ChatTerminals? _terminals;

  /// The chats' own terminals (S378). Throws [StateError] before `run` set
  /// them up.
  static ChatTerminals get terminals =>
      _terminals ?? (throw StateError('the chats\' terminals are not set up'));

  static set terminals(ChatTerminals? service) => _terminals = service;

  static RailNumbers? _railNumbers;

  /// Each project's numbers in the rail (S621). Throws [StateError] before
  /// `run` set them up.
  static RailNumbers get railNumbers =>
      _railNumbers ?? (throw StateError('the rail\'s numbers are not set up'));

  static set railNumbers(RailNumbers? service) => _railNumbers = service;

  static ChatList? _chatList;

  /// The rail's rows. Throws [StateError] before `run` set it up.
  static ChatList get chatList =>
      _chatList ?? (throw StateError('the chat list is not running'));

  static set chatList(ChatList? service) => _chatList = service;

  static ApprovalService? _approvals;

  /// The approvals' answers. Throws [StateError] before `run` set it up.
  static ApprovalService get approvals =>
      _approvals ?? (throw StateError('the approval service is not running'));

  static set approvals(ApprovalService? service) => _approvals = service;

  static Roles? _roles;

  /// The role files. Throws [StateError] before `run` set them up.
  static Roles get roles =>
      _roles ?? (throw StateError('the roles are not set up'));

  static set roles(Roles? roles) => _roles = roles;

  static ModelLists? _models;

  /// What a chat's card lists to pick, and each model's name (S85, S98).
  /// Throws [StateError] before `run` set them up.
  static ModelLists get models =>
      _models ?? (throw StateError('the model lists are not set up'));

  static set models(ModelLists? models) => _models = models;

  /// What the card lists, or null before `run` set it up: an agent is
  /// described without it too, as its models never read (S534).
  static ModelLists? get modelsIfSet => _models;

  static MemberAnswers? _memberAnswers;

  /// A coordinator's answers to its members' asks (S55). Throws
  /// [StateError] before `run` set them up.
  static MemberAnswers get memberAnswers =>
      _memberAnswers ??
      (throw StateError('the members\' answers are not set up'));

  static set memberAnswers(MemberAnswers? answers) => _memberAnswers = answers;

  static QueuePulls? _pulls;

  /// Up taking a chat's queue back into the composer (S57). Throws
  /// [StateError] before `run` set it up.
  static QueuePulls get pulls =>
      _pulls ?? (throw StateError('the queue\'s pulls are not set up'));

  static set pulls(QueuePulls? pulls) => _pulls = pulls;

  static FoundAgents? _found;

  /// Your sessions, found by repository for Bring in (S100). Throws
  /// [StateError] before `run` set them up.
  static FoundAgents get found =>
      _found ?? (throw StateError('the found sessions are not set up'));

  static set found(FoundAgents? found) => _found = found;

  static TeamService? _team;

  /// The agents' team. Throws [StateError] before `run` set it up.
  static TeamService get team =>
      _team ?? (throw StateError('the team is not set up'));

  static set team(TeamService? team) => _team = team;

  static Compactor? _compactor;

  /// The `/compact`s the server sends (§22). Throws [StateError] before
  /// `run` set it up.
  static Compactor get compactor =>
      _compactor ?? (throw StateError('the compactor is not set up'));

  static set compactor(Compactor? compactor) => _compactor = compactor;

  static Pauses? _pauses;

  /// Pause and resume (§21). Throws [StateError] before `run` set it up.
  static Pauses get pauses =>
      _pauses ?? (throw StateError('pause is not set up'));

  static set pauses(Pauses? pauses) => _pauses = pauses;

  static AutoResume? _autoResume;

  /// The agents that resume on their own after a lost connection, capacity,
  /// a usage limit or a login (S146). Throws [StateError] before `run` set
  /// it up.
  static AutoResume get autoResume =>
      _autoResume ?? (throw StateError('auto resume is not set up'));

  static set autoResume(AutoResume? autoResume) => _autoResume = autoResume;

  static VersionMoves? _versionMoves;

  /// The agents' moves onto a newer Claude Code or Codex at their rest
  /// (S147). Throws [StateError] before `run` set them up.
  static VersionMoves get versionMoves =>
      _versionMoves ?? (throw StateError('version moves are not set up'));

  static set versionMoves(VersionMoves? moves) => _versionMoves = moves;

  static ChatDeletes? _deletes;

  /// Delete, which forgets a chat (S101). Throws [StateError] before `run`
  /// set it up.
  static ChatDeletes get deletes =>
      _deletes ?? (throw StateError('delete is not set up'));

  static set deletes(ChatDeletes? deletes) => _deletes = deletes;

  static Routines? _routines;

  /// The routines agents set (S682). Throws [StateError] before `run` set
  /// them up.
  static Routines get routines =>
      _routines ?? (throw StateError('the routines are not set up'));

  static set routines(Routines? routines) => _routines = routines;

  static Housekeeping? _housekeeping;

  /// Your housekeeping, done by an agent on your ask (S358). Throws
  /// [StateError] before `run` set it up.
  static Housekeeping get housekeeping =>
      _housekeeping ?? (throw StateError('housekeeping is not set up'));

  static set housekeeping(Housekeeping? housekeeping) =>
      _housekeeping = housekeeping;

  static Picks? _picks;

  /// Your picks of what an agent runs on, typed into its session (S85).
  /// Throws [StateError] before `run` set them up.
  static Picks get picks =>
      _picks ?? (throw StateError('the picks are not set up'));

  static set picks(Picks? picks) => _picks = picks;

  static ProjectService? _projects;

  /// The projects and their notes (§19). Throws [StateError] before `run`
  /// set them up.
  static ProjectService get projects =>
      _projects ?? (throw StateError('the projects are not set up'));

  static set projects(ProjectService? projects) => _projects = projects;

  static ProjectRenames? _renames;

  /// A project's rename, its folder and its agents with it (S129). Throws
  /// [StateError] before `run` set it up.
  static ProjectRenames get renames =>
      _renames ?? (throw StateError('renames are not set up'));

  static set renames(ProjectRenames? renames) => _renames = renames;

  static ProjectArchives? _archives;

  /// A project's Archive and its Reopen (S837). Throws [StateError] before
  /// `run` set it up.
  static ProjectArchives get archives =>
      _archives ?? (throw StateError('project archives are not set up'));

  static set archives(ProjectArchives? archives) => _archives = archives;

  static ProjectDeletes? _projectDeletes;

  /// A project's Delete (S837). Throws [StateError] before `run` set it up.
  static ProjectDeletes get projectDeletes =>
      _projectDeletes ?? (throw StateError('project deletes are not set up'));

  static set projectDeletes(ProjectDeletes? deletes) =>
      _projectDeletes = deletes;

  static ProjectPlaces? _places;

  /// Where a project whose folder is gone could point (S837). Throws
  /// [StateError] before `run` set it up.
  static ProjectPlaces get places =>
      _places ?? (throw StateError('project places are not set up'));

  static set places(ProjectPlaces? places) => _places = places;

  static StatusLines? _statusLines;

  /// Claude's status lines as their hook sends them (S268). Throws
  /// [StateError] before `run` set them up.
  static StatusLines get statusLines =>
      _statusLines ?? (throw StateError('the status lines are not set up'));

  static set statusLines(StatusLines? lines) => _statusLines = lines;

  static DecisionService? _decisions;

  /// The decisions (§25). Throws [StateError] before `run` set them up.
  static DecisionService get decisions =>
      _decisions ?? (throw StateError('the decisions are not set up'));

  static set decisions(DecisionService? decisions) => _decisions = decisions;

  /// The pages (§25), which go with the decisions. Throws [StateError]
  /// before `run` set the decisions up.
  static PageService get pages => decisions.pages;

  /// The reviews (§27; S115), which go with the pages. Throws
  /// [StateError] before `run` set the decisions up.
  static ReviewService get reviews => decisions.reviews;

  static ThreadService? _threads;

  /// The chats' threads (S94). Throws [StateError] before `run` set them
  /// up.
  static ThreadService get threads =>
      _threads ?? (throw StateError('the threads are not set up'));

  static set threads(ThreadService? threads) => _threads = threads;

  /// The files of what was said in each chat, for the agent that takes it
  /// over (S649). Null before `run` sets them up.
  static SaidFiles? said;

  static FilesService? _files;

  /// Files, the projects' repositories read as they stand (S132). Throws
  /// [StateError] before `run` set it up.
  static FilesService get files =>
      _files ?? (throw StateError('Files is not set up'));

  static set files(FilesService? files) => _files = files;

  static StateService? _state;

  /// The chats' state (quiet.md, The state). Throws [StateError] before
  /// `run` set it up.
  static StateService get state =>
      _state ?? (throw StateError('the state is not set up'));

  static set state(StateService? state) => _state = state;

  static Units? _units;

  /// The coordinators' units and their handing on (S79). Throws
  /// [StateError] before `run` set them up.
  static Units get units =>
      _units ?? (throw StateError('the units are not set up'));

  static set units(Units? units) => _units = units;

  static Wakes? _wakes;

  /// The agents' asks to be woken (S157). Throws [StateError] before `run`
  /// set them up.
  static Wakes get wakes =>
      _wakes ?? (throw StateError('the wakes are not set up'));

  static set wakes(Wakes? wakes) => _wakes = wakes;

  static Tries? _tries;

  /// The members' tests on GitHub's machines (S679). Throws [StateError]
  /// before `run` set them up.
  static Tries get tries =>
      _tries ?? (throw StateError('the tries are not set up'));

  static set tries(Tries? tries) => _tries = tries;

  static RuleRows? _rows;

  /// The settled rules as rows (S372). Throws [StateError] before `run`
  /// set them up.
  static RuleRows get rows =>
      _rows ?? (throw StateError('the rows are not set up'));

  static set rows(RuleRows? rows) => _rows = rows;

  static Subscriptions? _subscriptions;

  /// Claude's subscriptions besides Main (S203). Throws [StateError]
  /// before `run` set them up.
  static Subscriptions get subscriptions =>
      _subscriptions ?? (throw StateError('the subscriptions are not kept'));

  static set subscriptions(Subscriptions? subscriptions) =>
      _subscriptions = subscriptions;

  static MachineAdds? _adds;

  /// What Ruddr adds to this machine while it runs, hc and the agents
  /// (S580). Throws [StateError] before `run` set it up.
  static MachineAdds get adds =>
      _adds ?? (throw StateError('the machine\'s adds are not set up'));

  static set adds(MachineAdds? adds) => _adds = adds;

  static SignIns? _signIns;

  /// The sign-ins of new subscriptions from Ruddr (S351), and of each
  /// agent's own login (S580). Throws [StateError] before `run` set them
  /// up.
  static SignIns get signIns =>
      _signIns ?? (throw StateError('the sign-ins are not set up'));

  static set signIns(SignIns? signIns) => _signIns = signIns;

  static PlanQuestions? _planQuestions;

  /// The server's own question of each subscription's plan, and the plan
  /// its row sets (S222). Throws [StateError] before `run` set it up.
  static PlanQuestions get planQuestions =>
      _planQuestions ?? (throw StateError('the plan questions are not set up'));

  static set planQuestions(PlanQuestions? questions) =>
      _planQuestions = questions;

  static MachineService? _machine;

  /// The machine and each vendor's remaining (§23). Throws [StateError]
  /// before `run` set it up.
  static MachineService get machine =>
      _machine ?? (throw StateError('the machine is not watched'));

  static set machine(MachineService? machine) => _machine = machine;

  static Awake? _awake;

  /// What keeps this computer awake while your agents work (S892). Throws
  /// [StateError] before `run` set it up.
  static Awake get awake =>
      _awake ?? (throw StateError('the computer isn\'t held awake'));

  static set awake(Awake? awake) => _awake = awake;

  /// The restart a Mac app newer than the server it carries asks for
  /// (S309); none before `run` sets it up, which a server asked then
  /// answers as one that doesn't restart.
  static AppRestart? appRestart;

  /// The late start after a boot (S278): the app's `machine.watch` tells it
  /// an app connected. None before `run` set it up, as in a test.
  static LateStart? lateStart;

  static CoreStart? _core;

  /// The start of hc's core when none answers (S232), as the foot's "start
  /// it" asks. Throws [StateError] before `run` set it up.
  static CoreStart get core =>
      _core ?? (throw StateError('hc\'s core has no start set up'));

  static set core(CoreStart? core) => _core = core;

  static DiskService? _disk;

  /// Where the disk goes, by project (S144). Throws [StateError] before
  /// `run` set it up.
  static DiskService get disk =>
      _disk ?? (throw StateError('the disk is not measured'));

  static set disk(DiskService? disk) => _disk = disk;

  static Devices? _devices;

  /// The phones calls are pushed to (§24). Throws [StateError] before `run`
  /// set it up.
  static Devices get devices =>
      _devices ?? (throw StateError('the devices are not set up'));

  static set devices(Devices? devices) => _devices = devices;

  static FrameTimes? _frameTimes;

  /// What each paired device counted of its frames (S965). Throws
  /// [StateError] before `run` set it up.
  static FrameTimes get frameTimes =>
      _frameTimes ?? (throw StateError('the frames are not kept'));

  static set frameTimes(FrameTimes? frameTimes) => _frameTimes = frameTimes;

  static Pairing? _pairing;

  /// The apps paired to answer as you (S269). Throws [StateError] before
  /// `run` set it up.
  static Pairing get pairing =>
      _pairing ?? (throw StateError('the pairing is not set up'));

  static set pairing(Pairing? pairing) => _pairing = pairing;

  /// The pairing when `run` set it up; none before.
  static Pairing? get pairingIfSet => _pairing;

  /// The server's listener for a phone on your Wi-Fi (S448), once it
  /// listens; none where it doesn't.
  static WifiListener? wifi;

  static CallService? _calls;

  /// The calls (§24). Throws [StateError] before `run` set them up.
  static CallService get calls =>
      _calls ?? (throw StateError('the calls are not set up'));

  static set calls(CallService? calls) => _calls = calls;
}
