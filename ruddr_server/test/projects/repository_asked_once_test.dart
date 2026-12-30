import 'dart:io';

import 'package:test/test.dart';

/// Which repository a folder is in is said in one place (S845;
/// ProjectService.repositoryIn): your home holds itself alone, a repository
/// for your dotfiles too, which git doesn't know. So nothing else asks git for
/// a folder's top, or takes what git says of it as a chat's.
void main() {
  /// The server's lines of code that hold [words], each with its file.
  List<String> linesWith(RegExp words) => [
    for (final entry in Directory('lib/src').listSync(recursive: true))
      if (entry is File &&
          entry.path.endsWith('.dart') &&
          !entry.path.startsWith('lib/src/generated/'))
        for (final line in entry.readAsLinesSync())
          if (!line.trimLeft().startsWith('//') && words.hasMatch(line))
            '${entry.path.substring('lib/src/'.length)}: ${line.trim()}',
  ]..sort();

  test(
    'Given the server\'s code, '
    'when each line that has git name a folder\'s top is read, '
    'then only the projects\' reader does, and a review\'s git for a question of git\'s own.',
    () {
      expect(linesWith(RegExp('--show-(toplevel|prefix|cdup)')), [
        'projects/repositories.dart: \'--show-toplevel\',',
        'reviews/review_git.dart: final result = await _run(folder, [\'rev-parse\', \'--show-toplevel\']);',
      ]);
    },
  );

  test(
    'Given the server\'s code, '
    'when each line that takes git\'s word for a folder\'s repository is read, '
    'then each gives it to the projects, but for an agent\'s trust, which has the rule too, a commit\'s holder, and a page\'s folder, kept as it was opened.',
    () {
      expect(linesWith(RegExp(r'epositories\.(of|saidOf)\b')), [
        'agents/found_agents.dart: ? repositories.of',
        'agents/found_agents.dart: projects.repositoryFor(folder, read: repositories.of),',
        'decisions/decision_service.dart: final there? => (await pages._repositories.of(there))?.gitDir,',
        'decisions/pages.dart: (await _repositories.saidOf(folder))?.worktree ?? folder;',
        'decisions/pages.dart: final around = await _repositories.of(kept);',
        'decisions/pages.dart: return switch (await _decisions._repositoryIn(folder, _repositories.of)) {',
        'decisions/reviews.dart: final repository = await _pages._repositories.saidOf(at);',
        'projects/agent_keeps.dart: final top = (await repositories.of(folder))?.top;',
        'projects/project_service.dart: final repository = await (read ?? repositories.of)(folder);',
        'projects/project_service.dart: final repository = await repositories.of(project.folder);',
        'projects/project_service.dart: final said = await (read ?? repositories.of)(folder);',
        'team/worktrees.dart: final asked = _repositories.saidOf;',
        'units/review_worktrees.dart: await Directory(cwd).exists() ? _in(cwd, _repositories.saidOf) : null;',
      ]);
    },
  );
}
