import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

/// Your home folder as the app is told it (L649), in each way its paths are
/// written on this computer, by which it says that words for GitHub name a
/// folder of yours.
void main() {
  /// The projects of a server whose home folder is [home], [windowsHome]
  /// asking the Windows beside it (mechanics only).
  ProjectService projectsIn(
    String home, {
    Future<List<String>> Function()? windowsHome,
  }) => ProjectService(
    withSession: <T>(action) => throw StateError('none is read'),
    home: home,
    windowsHome: windowsHome,
  );

  test('Given a server with no Windows beside it, your home folder /home/you, '
      'when the app asks your home folder, '
      'then it is /home/you alone.', () async {
    final projects = projectsIn('/home/you');

    final folders = await projects.homeFolders();

    expect(folders, ['/home/you']);
  });

  test(
    r'Given a server in WSL, your home folder /home/you there and C:\Users\you on Windows, '
    'when the app asks your home folder, '
    'then it is each, Windows\' as both write it.',
    () async {
      final projects = projectsIn(
        '/home/you',
        windowsHome: () async => [r'C:\Users\you', '/mnt/c/Users/you'],
      );

      final folders = await projects.homeFolders();

      expect(folders, ['/home/you', r'C:\Users\you', '/mnt/c/Users/you']);
    },
  );

  test(
    'Given a server in WSL whose Windows did not answer as the app first asked your home folder, '
    'when the app asks it again and Windows answers, '
    'then its folder there is among them.',
    () async {
      var answers = const <String>[];
      final projects = projectsIn(
        '/home/you',
        windowsHome: () async => answers,
      );
      await projects.homeFolders();
      answers = [r'C:\Users\you'];

      final folders = await projects.homeFolders();

      expect(folders, ['/home/you', r'C:\Users\you']);
    },
  );
}
