import '../generated/protocol.dart';
import '../units/packed_patches.dart';
import '../units/team_units.dart';
import 'review_git.dart';

/// [blame], git's of the file at [path], as the app reads it (S199;
/// review.md, Round 4, Blame on the cursor's line): each line's commit,
/// its author, when they wrote it and its subject; one of [uncommitted],
/// or git's for a line not committed yet ([ReviewGit.notCommittedSha]),
/// as not committed, none of those; and one a land of Ruddr's team made
/// naming the units that landed it, as [units] tell them
/// ([TeamUnits.landedIn]). A land of one names it. Of a land of several,
/// a line names the unit whose patch wrote it, their patches applied again
/// in [folder], the repository's top, with [git]
/// ([ReviewGit.linesByPatch]), once more than one of them changed the
/// file the line was in there, its path in the land's commit, as a rename
/// since leaves it, which git reads in their patches
/// ([ReviewGit.pathsOfPatch]); else those whose patches changed it, else
/// all of them. Such a land is in its commits once for each of its units
/// its lines name, each with its title and whether you landed it
/// ([reviewLandedOf]; S374), by your Git identity in [yours], else in
/// [folder]. [local] is the file's path from that top, [head] the commit
/// its lines were blamed at. No lines for no blame, as git couldn't give
/// one.
Future<ReviewBlame> reviewBlameOf(
  GitBlame? blame, {
  required String path,
  required String local,
  String? head,
  Set<String> uncommitted = const {},
  TeamUnits? units,
  required ReviewGit git,
  required String folder,
  String? yours,
}) async {
  if (blame == null || blame.lines.isEmpty) {
    return ReviewBlame(
      path: path,
      head: head,
      commits: const [],
      lines: const [],
    );
  }
  bool committed(String sha) =>
      sha != ReviewGit.notCommittedSha && !uncommitted.contains(sha);
  final landed =
      await units?.landedIn({
        for (final sha in blame.lines.values)
          if (committed(sha)) sha,
      }) ??
      const {};
  // Your email, read in [yours], else [folder], and the one each land's
  // commit names its author by, as the commit holds it, which tell a land
  // you made (S374): a blame's own follow the folder's .mailmap, as
  // neither does.
  final you = landed.isEmpty ? null : await git.userEmail(yours ?? folder);
  final authors = you == null
      ? const <String, String>{}
      : await git.authorEmailsOf(folder, [
          for (final MapEntry(key: sha, value: units) in landed.entries)
            if (units.isNotEmpty) sha,
        ]);
  // Of each land of several and each path its lines were at there, each
  // line's unit, by its number in the land's commit, and the units a line
  // of none names.
  final lands = <String, Future<_Land>>{};
  Future<_Land> landOf(
    String sha,
    String at,
    List<({TeamUnit unit, String patch})> all,
    // A land's patches may be packed away by now (S863).
  ) => PackedPatches.reading([for (final each in all) each.patch], (
    patches,
  ) async {
    final touching = [
      for (final (place, patch) in patches.indexed)
        if ((await git.pathsOfPatch(folder, patch)).contains(at)) place,
    ];
    final byLine = touching.length > 1
        ? await git.linesByPatch(folder, sha, patches, at)
        : null;
    return (
      byLine: byLine ?? const <int, int>{},
      rest: touching.isEmpty
          ? [for (var at = 0; at < all.length; at++) at]
          : touching,
    );
  });

  // The units that landed line [number]'s commit [sha] there; null for a
  // commit no land made.
  Future<List<ReviewLanded>?> namedOf(String sha, int number) async {
    final all = landed[sha];
    if (all == null || all.isEmpty) return null;
    final List<int> named;
    if (all.length == 1) {
      named = const [0];
    } else {
      final origin = blame.origins[number];
      final at = origin?.path ?? local;
      final land = await (lands['$sha $at'] ??= landOf(sha, at, all));
      final wrote = land.byLine[origin?.line];
      named = wrote == null ? land.rest : [wrote];
    }
    return [
      for (final at in named)
        reviewLandedOf(
          all[at].unit,
          email: authors[sha],
          you: you,
        ),
    ];
  }

  final commits = <ReviewBlameCommit>[];
  final placeOf = <String, int>{};
  final last = blame.lines.keys.reduce((a, b) => a > b ? a : b);
  final lines = <int>[];
  for (var number = 1; number <= last; number++) {
    final sha = blame.lines[number];
    if (sha == null) {
      lines.add(-1);
      continue;
    }
    final isCommitted = committed(sha);
    final named = isCommitted ? await namedOf(sha, number) : null;
    final key = [sha, ...?named?.map((each) => each.unit)].join(' ');
    lines.add(
      placeOf[key] ??=
          (commits..add(
                isCommitted
                    ? ReviewBlameCommit(
                        sha: sha,
                        author: blame.commits[sha]?.author,
                        at: blame.commits[sha]?.at,
                        subject: blame.commits[sha]?.subject,
                        landed: named,
                      )
                    : ReviewBlameCommit(sha: sha, uncommitted: true),
              ))
              .length -
          1,
    );
  }
  return ReviewBlame(path: path, head: head, commits: commits, lines: lines);
}

/// A land of several units as a file's blame reads it: the unit whose
/// patch wrote each of its lines, by its number in the land's commit, its
/// place among the land's units; and those a line none wrote names.
typedef _Land = ({Map<int, int> byLine, List<int> rest});

/// [unit] as a commit it landed names it (S199; review.md, Round 4, Blame
/// on the cursor's line): its name, its member, its round, its title
/// (S374), its team's coordinator (L364), and whether you landed it:
/// whether its land's commit, its author's [email] as the commit holds it,
/// a `.mailmap` aside, names you, [you], the `user.email` of the folder
/// it's read in ([ReviewGit.userEmail]), whatever their letters' case.
ReviewLanded reviewLandedOf(
  TeamUnit unit, {
  required String? email,
  required String? you,
}) => ReviewLanded(
  unit: unit.name,
  member: unit.member,
  round: unit.round,
  title: unit.title,
  coordinatorChatId: unit.coordinatorChatId,
  byYou:
      email != null &&
      you != null &&
      email.trim().toLowerCase() == you.trim().toLowerCase(),
);
