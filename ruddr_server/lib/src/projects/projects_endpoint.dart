import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The projects (SPEC §19): the rail's Projects view lists them, and New
/// project makes one with its name and its colour (S106; agents.md, A
/// project of your own). Errors are [AgentException]s.
class ProjectsEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

  /// Every project, in the order they were made, each with its notes'
  /// count.
  Future<List<ProjectView>> list(Session session) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.projects.list(),
      );

  /// Project [projectId]'s artifacts (S113; pages/p2 A): every one its
  /// chats' records tell, as each chat's Pages lists them, each naming its
  /// chat, the newest first, for the project's Pages and for the fold of
  /// the project's others under a chat's Pages, answered from what the
  /// server keeps (S171). None for a project with no chat.
  Future<List<ArtifactLink>> artifacts(Session session, int projectId) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.chatList.artifacts.of(projectId),
      );

  /// Project [projectId]'s artifacts, as [artifacts] answers them, at once,
  /// then each chat's as they change (S171): as its record tells a new one
  /// or another version, as it joins the project or leaves it, and as it's
  /// deleted. Nothing for a line that tells none. With [cards], its pages
  /// and their questions come as their cards read them, then what moved of
  /// each, as `chats.watchModels`' do (S527); an app from before names none.
  Stream<ArtifactsEvent> watchArtifacts(
    Session session,
    int projectId, {
    bool? cards,
  }) => RuddrServices.ownerVoice.checkedStream(
    session,
    () => RuddrServices.chatList.artifacts.watch(
      projectId,
      cards: cards ?? false,
    ),
  );

  /// [words] as GitHub gets them in a post for project [projectId] (L645),
  /// for the box that writes them and for what shows them before Post: each
  /// file picked in them, `#` and its whole path, as code by its path from
  /// its project's top, another project's after that project's name, and
  /// one in no project by its own name alone; each chat mentioned in them,
  /// `@` and its number, by its name alone; anything else as it is.
  Future<String> gitHubWords(Session session, int projectId, String words) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.projects.gitHubWords(projectId, words),
      );

  /// Your home folder on the server's computer, in each way its paths are
  /// written there (L649): `/home/you`, or `/Users/you` on a Mac, and under
  /// WSL Windows' `C:\Users\you` and `/mnt/c/Users/you` too.
  Future<List<String>> homeFolders(Session session) => RuddrServices.ownerVoice
      .checked(session, RuddrServices.projects.homeFolders);

  /// Project [projectId]'s numbers, as its views show them in the rail
  /// (S621): how many of its pages, of its decisions and of its work's rows
  /// wait on you, and whether one of its terminals printed, at once, then
  /// again each time one changes, with none of the lists they count.
  Stream<ProjectNumbersEvent> watchNumbers(Session session, int projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.railNumbers.watch(projectId),
      );

  /// Every project, in the order they were made, then each one made and
  /// each colour picked, on every device at once (S106).
  Stream<ProjectEvent> watch(Session session) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.projects.watch(),
      );

  /// New project: the project of [folder], absolute or under `~`, before
  /// any agent runs there, named [name], its folder's when blank, in
  /// [color], `#rrggbb`, or none. A folder a project holds already, or a
  /// worktree or a clone of its repository, answers that project as it
  /// is. A folder that isn't there is made first with [makeFolder], as you
  /// confirmed it (L243), and refused without it, as an app from before
  /// sends none. An agent's process is refused (§20, Only the app speaks
  /// for you).
  Future<ProjectView> make(
    Session session,
    String folder,
    String name, {
    String? color,
    bool? makeFolder,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.projects.make(
      folder,
      name: name,
      color: color,
      makeFolder: makeFolder ?? false,
    );
  });

  /// Gives project [projectId] [color], `#rrggbb`, every avatar of its
  /// agents redrawn in it, and answers it as it is now. An agent's process
  /// is refused (§20, Only the app speaks for you).
  Future<ProjectView> setColor(
    Session session,
    int projectId,
    String color,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.projects.setColor(projectId, color);
  });

  /// Project [projectId]'s two repositories as its door opens (S673;
  /// github.md, Which repository a project reads): its [GitHubFork]'s
  /// source, then its fork, each with how many PRs it has open, read from
  /// GitHub now. None for a project with no [GitHubFork]. A count GitHub
  /// can't give now is null, and the door still opens.
  Future<List<RepositoryPulls>> openPulls(Session session, int projectId) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.projects.openPulls(projectId),
      );

  /// Reads [repository], `owner/name`, for project [projectId] from now
  /// on, one of its [GitHubFork]'s two (S673: a click on the other one):
  /// kept with the project on every device, over the rule, until you pick
  /// again or its folder loses that remote. Answers the project as it is
  /// now, and [watch] tells it on every device, as its PRs' watches move to
  /// it. A repository that isn't one of the two is refused, and so is an
  /// agent's process (§20, Only the app speaks for you).
  Future<ProjectView> pickGitHub(
    Session session,
    int projectId,
    String repository,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.projects.pickGitHub(projectId, repository);
  });

  /// Renames project [projectId] to [name], its folder's new name in the
  /// same parent, its agents pausing while it moves and resuming there as
  /// they ran (S129; agents.md, Rename), and answers it as the rename
  /// ends; [watch] tells its `renaming` meanwhile. A name that isn't a
  /// folder's, or is taken, is refused before anything moves, and a step
  /// that fails takes back what moved. An agent's process is refused (§20,
  /// Only the app speaks for you).
  Future<ProjectView> rename(
    Session session,
    int projectId,
    String name,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.renames.rename(projectId, name);
  });

  /// New project's folders: the repositories on this machine with no
  /// project yet, as Bring in finds them, each by its name and its folder.
  Future<List<ProjectFolder>> folders(Session session) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.found.folders(),
      );

  /// `ruddr project new <folder>`, your housekeeping on your ask (S358;
  /// SPEC §20): the project of [folder], named [name], its folder's when
  /// blank, as [make] makes it, a folder that isn't there refused. Returns
  /// the CLI's line, as `project 3 · made`.
  Future<String> makeByAgent(
    Session session,
    String token,
    String folder,
    String name,
  ) => RuddrServices.housekeeping.makeProject(token, folder, name);

  /// `ruddr project rename <project>` (S358): renames [project], by its
  /// name or its folder, to [name], as [rename] does, answering once the
  /// rename is under way. Returns the CLI's line, as
  /// `project 3 · renaming`.
  Future<String> renameByAgent(
    Session session,
    String token,
    String project,
    String name,
  ) => RuddrServices.housekeeping.renameProject(token, project, name);

  /// `ruddr project colour <project> <colour>` (S358): gives [project]
  /// [colour], `#rrggbb`, as [setColor] does. Returns the CLI's line, as
  /// `project 3 · recoloured`.
  Future<String> colourByAgent(
    Session session,
    String token,
    String project,
    String colour,
  ) => RuddrServices.housekeeping.colourProject(token, project, colour);

  /// `ruddr project note <project>` (S358): a new note of yours on
  /// [project] from [markdown], its first line with words its title.
  /// Returns the CLI's line, as `project 3 · note written`.
  Future<String> noteByAgent(
    Session session,
    String token,
    String project,
    String markdown,
  ) => RuddrServices.housekeeping.writeNote(token, project, markdown);

  /// The folder you typed or pasted, [typed], as this machine names it
  /// (L697): one as Windows names it, as the server reaches it in WSL; any
  /// other, and one it can't turn, as typed.
  Future<String> folderHere(Session session, String typed) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.projects.folderHere(typed),
      );

  /// Another folder…'s completion: the folders under what you've typed,
  /// absolute or under `~`, at most a few dozen, hidden ones only once
  /// their dot is typed.
  Future<List<String>> complete(Session session, String typed) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.projects.complete(typed),
      );
}
