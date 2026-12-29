import 'dart:io';

import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart' show gitInit, gitRepository;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/github_projects.dart';

/// How a file picked with `#` and a chat mentioned with `@` read in words for
/// GitHub (L645), one kind at a time: each way the words go is
/// github_words_test's.
void main() {
  withServerpod('A file in words for GitHub', (sessionBuilder, _) {
    group('Given project atlas, a repository in your home folder,', () {
      late String home;
      late String atlas;
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        home = (await scratchFolder()).path;
        projects = await projectsOn(sessionBuilder, home: home);
        atlas = await gitRepository(name: 'atlas', within: home);
        projectId = (await projects.make(atlas, name: 'atlas')).id;
      });

      test('when a file whose path holds a space is picked, '
          'then it reads whole, with no quotes.', () async {
        await Directory('$atlas/sea charts').create();
        final said = await projects.gitHubWords(
          projectId,
          'See #"$atlas/sea charts/north.md", then answer.',
        );

        expect(said, 'See `sea charts/north.md`, then answer.');
      });

      test('when a file of another worktree of its is picked, '
          'then it reads from that worktree\'s top.', () async {
        final worktree = '$home/atlas-map';
        await gitIn(atlas, [
          'worktree', 'add', '-q', worktree, '-b', 'map', //
        ]);
        final said = await projects.gitHubWords(
          projectId,
          '#$worktree/lib/map.dart is new.',
        );

        expect(said, '`lib/map.dart` is new.');
      });

      test('when atlas\'s own folder is picked, '
          'then it reads as atlas.', () async {
        final said = await projects.gitHubWords(projectId, 'All of #$atlas.');

        expect(said, 'All of `atlas`.');
      });

      test('when a file of your home folder that\'s gone since is picked, '
          'then it reads by its name alone.', () async {
        final said = await projects.gitHubWords(
          projectId,
          'It was in #$home/old/plan.md.',
        );

        expect(said, 'It was in `plan.md`.');
      });

      test('when two files are picked, one against the other and a word, '
          'then each reads by its path in atlas.', () async {
        final said = await projects.gitHubWords(
          projectId,
          'both#$atlas/a.md#$atlas/b.md',
        );

        expect(said, 'both`a.md``b.md`');
      });

      test('when a file is picked inside bold words, '
          'then they stay bold around it.', () async {
        final said = await projects.gitHubWords(
          projectId,
          'Only **#$atlas/a.md** matters.',
        );

        expect(said, 'Only **`a.md`** matters.');
      });

      test('when you type a file\'s whole path yourself, '
          'then it stays as you wrote it.', () async {
        final said = await projects.gitHubWords(
          projectId,
          'It logs to $atlas/a.log.',
        );

        expect(said, 'It logs to $atlas/a.log.');
      });

      test('when you write #12, #/components/schemas/Pet and #lib/map.dart, '
          'then each stays, as none is a path of this computer.', () async {
        final said = await projects.gitHubWords(
          projectId,
          'As #12 says, #/components/schemas/Pet is in #lib/map.dart.',
        );

        expect(
          said,
          'As #12 says, #/components/schemas/Pet is in #lib/map.dart.',
        );
      });

      test(
        'when a chat is mentioned beside a login you typed, '
        'then the chat reads by its name alone and the login stays.',
        () async {
          final said = await projects.gitHubWords(
            projectId,
            '@octocat, @Night watch (chat 12) found it.',
          );

          expect(said, '@octocat, Night watch found it.');
        },
      );

      test('when words it gave are given to it again, '
          'then they stay as they are.', () async {
        final said = await projects.gitHubWords(
          projectId,
          'See #$atlas/a.md, @Night watch (chat 12).',
        );
        final again = await projects.gitHubWords(projectId, said);

        expect(
          (said, again),
          ('See `a.md`, Night watch.', 'See `a.md`, Night watch.'),
        );
      });
    });

    group(
      'Given your home folder a project, a repository for your dotfiles, with project Notes in its folder "~/notes" and project atlas, a repository, in it,',
      () {
        late String home;
        late ProjectService projects;
        late int atlasId;

        setUpAll(() async {
          home = (await scratchFolder()).path;
          await gitInit(home);
          projects = await projectsOn(sessionBuilder, home: home);
          await projects.make(home, name: 'Home');
          await projects.make('~/notes', name: 'Notes', makeFolder: true);
          final atlas = await gitRepository(name: 'atlas', within: home);
          atlasId = (await projects.make(atlas, name: 'atlas')).id;
        });

        test('when a file of Notes is picked in atlas, '
            'then it reads by its path in Notes, after that name.', () async {
          final said = await projects.gitHubWords(
            atlasId,
            'See #$home/notes/plan.md.',
          );

          expect(said, 'See `Notes/plan.md`.');
        });

        test('when a file of a folder with no project of its own is picked, '
            'then it reads by its path in your home\'s.', () async {
          final said = await projects.gitHubWords(
            atlasId,
            'See #$home/drafts/plan.md.',
          );

          expect(said, 'See `Home/drafts/plan.md`.');
        });
      },
    );
  });
}
