import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show pngBytes, pngImage;
import '../github/support/fake_github.dart' show FakeGh, FakeGitHub, clientOf;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart'
    show failureOf, gitOrigin, gitRepository;
import 'support/folders.dart';
import 'support/github_projects.dart';

/// A note with a picture that you post as an issue keeps its picture (A618):
/// GitHub takes none, so the note stays, the issue's page after its words.
void main() {
  withServerpod('Notes with pictures, posted', (builder, _) {
    late FakeGitHub gitHub;
    late ProjectService projects;
    late int projectId;

    const issue = 'https://github.com/acme/rocket-sled/issues/1';

    /// A project on acme/rocket-sled, its notes' pictures kept in a folder.
    setUp(() async {
      gitHub = await FakeGitHub.start(token: 'gho_yours', login: 'you');
      final gh = await FakeGh.make(token: 'gho_yours');
      final repository = await gitRepository(name: 'sled-pictures');
      await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
      projects = await projectsOn(
        builder,
        gitHub: clientOf(gitHub, gh, now: DateTime.now, log: []),
        images: ChatImages(directory: await scratchFolder('images')),
      );
      projectId = (await projects.projectFor(repository))!;
    });

    /// Saves the note [id], [text] with one picture.
    Future<void> noteWithPicture(String id, String text) => projects.save(
      NoteView(
        id: id,
        projectId: projectId,
        title: 'Retry chip',
        text: text,
        images: [''],
      ),
      images: [pngImage('pasted-1.png')],
    );

    /// What the project's one note reads.
    Future<String> noteReads() async =>
        (await projects.notes(projectId)).single.text;

    group('Given a note "It stays red [image 1] on Mondays",', () {
      const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4c01';

      setUp(() => noteWithPicture(id, 'It stays red [image 1] on Mondays'));

      test(
        'when you post it as an issue, '
        "then it stays, its picture too, the issue's page after its words.",
        () async {
          final posted = await projects.postIssue(id, 'Retry chip', 'Red');

          final note = (await projects.notes(projectId)).single;
          final picture = await projects.image(id, note.images!.single);
          expect(
            (
              stays: posted.noteStays,
              reads: note.text,
              picture: picture.lengthInBytes,
            ),
            (
              stays: true,
              reads: 'It stays red [image 1] on Mondays\n\n$issue',
              picture: pngBytes('pasted-1.png').length,
            ),
          );
        },
      );

      test('when GitHub refuses the issue you post, '
          'then it stays as it was.', () async {
        gitHub.answerNext(
          422,
          path: '/repos/acme/rocket-sled/issues',
          body: {'message': 'Issues are disabled for this repo'},
        );

        await failureOf(() => projects.postIssue(id, 'Retry chip', 'Red'));

        expect(await noteReads(), 'It stays red [image 1] on Mondays');
      });
    });

    group('Given a note of a picture alone,', () {
      const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4c02';

      setUp(() => noteWithPicture(id, '[image 1]'));

      test('when you post it as an issue, '
          "then it stays, the issue's page under its picture.", () async {
        await projects.postIssue(id, 'Retry chip', '');

        expect(await noteReads(), '[image 1]\n\n$issue');
      });
    });

    group('Given a note whose picture is still on its way,', () {
      const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4c03';

      setUp(
        () => projects.save(
          NoteView(
            id: id,
            projectId: projectId,
            title: 'Retry chip',
            text: 'It stays red',
          ),
        ),
      );

      test('when the app posts it, saying it holds a picture, '
          'then it stays, for its picture to come to.', () async {
        await projects.postIssue(id, 'Retry chip', 'Red', holdsPictures: true);

        expect(await noteReads(), 'It stays red\n\n$issue');
      });
    });
  });
}
