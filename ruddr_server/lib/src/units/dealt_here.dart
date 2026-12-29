import 'dart:isolate';

import 'ci_deal.dart';
import 'test_file_tags.dart';
import 'try_deal.dart';

/// How [asked] is dealt in [folder], a worktree whose tree asked for holds
/// the files [held] (S733; [tryDeal]), read apart from the server's own
/// isolate: a whole part's tests are over a thousand files.
///
/// Throws [FlakesException] as [tryDeal] does, and for an annotation of a
/// file's that dart test couldn't read either.
Future<TryDeal> dealtHere(
  String folder,
  TryAsked asked, {
  required Set<String> held,
}) => Isolate.run(() => tryDeal(folder, asked, read: readHere, held: held));

/// Those of [files], paths from [folder], whose tests don't run on this
/// machine ([runsHere]), for the record of a check here (S885), read apart
/// from the server's own isolate too.
Future<List<String>> elsewhereOf(String folder, List<String> files) =>
    files.isEmpty
    ? Future.value(const [])
    : Isolate.run(
        () => [
          for (final file in files)
            if (!runsHere('$folder/$file')) file,
        ],
      );

/// What test files say of where they run ([TestFilesRead]), read in place.
({Map<String, String> notRun, List<String> hc}) readHere(
  String root,
  String package,
  List<String> files,
) {
  final folder = '$root/$package';
  final apart = package == hcTests.package;
  try {
    return (
      notRun: testFilesNotRun(
        folder,
        files,
        os: tryMachinesRun,
        but: apart ? hcTests.but : null,
      ).map((file, why) => MapEntry(file, why.replaceAll(RegExp(r'\s+'), ' '))),
      hc: [
        if (apart)
          ...testFilesApart(
            folder,
            files,
            os: tryMachinesRun,
            tag: hcTests.tag,
            but: hcTests.but,
          ),
      ],
    );
  } on TestBatchesException catch (error) {
    throw FlakesException(error.message);
  }
}
