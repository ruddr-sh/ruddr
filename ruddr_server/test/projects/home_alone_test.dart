import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import 'support/folders.dart';

/// Your home holds itself alone (S831), as a project's folder and as a
/// repository of your dotfiles, as an agent's trust has it (S604): what you
/// make in it is a project of its own, with your name and your colour.
void main() {
  withServerpod('Your home, a project', (builder, _) {
    late String home;
    late ProjectService projects;

    ProjectService projectsOn({String? home}) => ProjectService(
      withSession: <T>(action) => action(builder.build()),
      home: home,
      environment: scratchGit,
    );

    setUp(() async {
      home = await scratchFolder('home');
      projects = projectsOn(home: home);
      await projects.start();
    });

    group('Given your home a project, as a chat of yours ran in it,', () {
      late int yours;

      setUp(() async => yours = (await projects.projectFor(home))!);

      test(
        'when New project makes the folder "~/notes" its own, named Notes, in #24898a, '
        'then it\'s Notes, at that folder, in that colour.',
        () async {
          final made = await projects.make(
            '~/notes',
            name: 'Notes',
            color: '#24898a',
            makeFolder: true,
          );

          expect(
            (made.name, made.folder, made.color),
            ('Notes', '$home/notes', '#24898a'),
          );
        },
      );

      test(
        'when another chat starts in your home, '
        'then it joins your home\'s project.',
        () async {
          expect(await projects.projectFor(home), yours);
        },
      );

      test(
        'when a chat starts in a folder "~/drafts" of no repository, '
        'then its project is its own, named after it.',
        () async {
          await Directory('$home/drafts').create();

          final id = await projects.projectFor('$home/drafts');

          final project = await projects.project(id!);
          expect(
            (project.name, project.folder),
            ('drafts', '$home/drafts'),
          );
        },
      );

      test(
        'when a file is looked for in "~/drafts", which has no project of its own, '
        'then it\'s found in your home\'s.',
        () async {
          await Directory('$home/drafts').create();

          expect(await projects.projectHolding('$home/drafts'), yours);
        },
      );
    });

    test(
      'Given your home a project, and "~/notes" another, '
      'when a chat starts in "~/notes/week", '
      'then it joins the project of "~/notes".',
      () async {
        await projects.projectFor(home);
        await Directory('$home/notes/week').create(recursive: true);
        final notes = await projects.projectFor('$home/notes');

        final joined = await projects.projectFor('$home/notes/week');

        expect(joined, notes);
      },
    );

    test(
      'Given a chat in "~/notes", in your home\'s project since before a folder in it stood apart, '
      'when the server starts again, and New project makes a project of "~/notes", '
      'then the chat is still in your home\'s.',
      () async {
        // Told no home, the projects hold a folder in it as they did.
        final before = projectsOn();
        await before.start();
        final yours = await before.projectFor(home);
        final notes = await Directory('$home/notes').create();
        final first = await ChatWorld.start(builder, projects: before);
        final agent = await first.agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: notes.path),
        );
        await first.close();
        final after = projectsOn(home: home);
        final world = await ChatWorld.start(
          builder,
          core: first.core,
          terminals: first.terminals,
          projects: after,
        );

        final made = await after.make(notes.path, name: 'Notes');

        expect(
          (
            world.agents.chat(agent.chatId)!.projectId,
            made.folder,
          ),
          (yours, notes.path),
        );
      },
    );

    group('Given your home a git repository, for your dotfiles,', () {
      setUp(() => gitInit(home));

      test(
        'when New project makes the folder "~/notes" its own, named Notes, '
        'then it\'s Notes, at that folder, in no repository.',
        () async {
          final made = await projects.make(
            '~/notes',
            name: 'Notes',
            makeFolder: true,
          );

          expect(
            (made.name, made.folder, made.repository),
            ('Notes', '$home/notes', false),
          );
        },
      );

      test(
        'when a chat starts in your home, '
        'then its project is your home, that repository.',
        () async {
          final id = await projects.projectFor(home);

          final view = (await projects.list()).singleWhere(
            (view) => view.id == id,
          );
          expect((view.folder, view.repository), (home, true));
        },
      );

      test(
        'when a chat starts in a worktree of it, "~/code/dotfiles-shell", '
        'then it joins your home\'s project.',
        () async {
          final yours = await projects.projectFor(home);
          final worktree = '$home/code/dotfiles-shell';
          await gitIn(home, ['worktree', 'add', '-q', worktree]);

          final joined = await projects.projectFor(worktree);

          expect(joined, yours);
        },
      );

      test(
        'when a chat starts in "~/code/harbor", a repository of its own, '
        'then its project is that repository.',
        () async {
          final harbor = '$home/code/harbor';
          await Directory(harbor).create(recursive: true);
          await gitInit(harbor);

          final id = await projects.projectFor(harbor);

          expect((await projects.project(id!)).folder, harbor);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
