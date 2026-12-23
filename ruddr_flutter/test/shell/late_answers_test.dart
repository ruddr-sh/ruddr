import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/bring_in.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart'
    show chatActionsProvider;
import 'package:ruddr_flutter/src/shell/chat_links.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/new_project.dart';
import 'package:ruddr_flutter/src/shell/new_team.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/project_rename.dart';

import '../support/agents_page_fixtures.dart';
import '../support/bring_in.dart';
import '../support/fixtures.dart';
import '../support/new_project_fixtures.dart';
import 'roles_view_test.dart' show basaltReviewer;

// Late answers never land where you've moved on (A144; SPEC §12.5): the
// reads and asks found beside the guarded ones, each on the one keyed read,
// as the view that holds them sees it.

/// The app's state over [backend], as the window holds it.
ProviderContainer containerOver(FakeBackend backend) => ProviderContainer.test(
  overrides: [backendProvider.overrideWithValue(backend)],
);

/// The sync demo's link, as it went by in Design pages.
final demoLink = ChatLink(
  url: 'http://localhost:5173/#/uploads',
  at: DateTime(2026, 11, 6, 14, 18),
  title: 'Sync demo',
  local: true,
);

/// The docs' link, as it went by in Design pages.
final docsLink = ChatLink(
  url: 'https://docs.flutter.dev/testing',
  at: DateTime(2026, 11, 6, 14, 2),
  title: 'Testing Flutter apps',
);

/// The dashboard's link, as it goes by in Design pages after the others.
final dashboardLink = ChatLink(
  url: 'http://localhost:9100/',
  at: DateTime(2026, 11, 6, 14, 30),
  title: 'Dashboard',
  local: true,
);

void main() {
  test(
    "Given Design pages' Pages listing the sync demo's link and the docs', the server slow to list them again, "
    "when the dashboard's link goes by, the sync demo's link is removed, and the lists then come, "
    "then Pages lists the dashboard's link and the docs'.",
    () async {
      final held = Completer<void>();
      final backend = FakeBackend(chats: ChatState.atRest)
        ..chatLinks[ChatState.designPages.id] = ChatLinks(
          links: [demoLink, docsLink],
        );
      final container = containerOver(backend);
      container.listen(chatLinksProvider(ChatState.designPages.id), (_, _) {});
      await pumpEventQueue();
      backend.linksHeld = held.future;

      backend.linkGoesBy(ChatState.designPages.id, dashboardLink);
      await pumpEventQueue();
      container
          .read(chatLinksProvider(ChatState.designPages.id).notifier)
          .remove(demoLink.url);
      await pumpEventQueue();
      held.complete();
      await pumpEventQueue();

      expect(
        [
          for (final link
              in container
                  .read(chatLinksProvider(ChatState.designPages.id))
                  .links)
            link.url,
        ],
        [dashboardLink.url, docsLink.url],
      );
    },
  );

  test(
    "Given Design pages' Pages listing the sync demo's link and the docs', the server slow to take a link off, "
    "when the sync demo's link is removed and the dashboard's link goes by before the server took it off, "
    "then Pages lists the docs' link alone meanwhile.",
    () async {
      final removal = Completer<void>();
      addTearDown(removal.complete);
      final backend = FakeBackend(chats: ChatState.atRest)
        ..chatLinks[ChatState.designPages.id] = ChatLinks(
          links: [demoLink, docsLink],
        )
        ..removalsWait.add(removal.future);
      final container = containerOver(backend);
      container.listen(chatLinksProvider(ChatState.designPages.id), (_, _) {});
      await pumpEventQueue();

      container
          .read(chatLinksProvider(ChatState.designPages.id).notifier)
          .remove(demoLink.url);
      backend.linkGoesBy(ChatState.designPages.id, dashboardLink);
      await pumpEventQueue();

      expect(
        [
          for (final link
              in container
                  .read(chatLinksProvider(ChatState.designPages.id))
                  .links)
            link.url,
        ],
        [docsLink.url],
      );
    },
  );

  test('Given the server running s1 as the app starts, slow to say so, '
      'when the server runs s2, the app reconnects and hears it, and the first answer then comes, '
      'then Changes says the server runs s2.', () async {
    final first = Completer<void>();
    final backend = FakeBackend(
      serverRuns: const ServerChanges(build: 's1', changes: []),
    )..serverChangesWait.add(first.future);
    final container = containerOver(backend);
    container.listen(changesProvider, (_, _) {});
    await pumpEventQueue();

    backend
      ..serverRuns = const ServerChanges(build: 's2', changes: [])
      ..relist(backend.chats);
    await pumpEventQueue();
    first.complete();
    await pumpEventQueue();

    expect(container.read(changesProvider).serverBuild, 's2');
  });

  test(
    "Given the app starting with no chat, kestrel's agent running, the server slow to say what it finds at launch, "
    'when Bring in is opened from + and left before that answer, and the answer then comes, '
    'then Bring in stays closed.',
    () async {
      final launch = Completer<void>();
      final backend = FakeBackend(found: [BringInPage.kestrel])
        ..foundWait.add(launch.future);
      final container = containerOver(backend);
      container.listen(bringInProvider, (_, _) {});
      await pumpEventQueue();

      final bringIn = container.read(bringInProvider.notifier)..open();
      await pumpEventQueue();
      bringIn.leave();
      launch.complete();
      await pumpEventQueue();

      expect(container.read(bringInProvider), isNull);
    },
  );

  test('Given New project open, the server slow to list its folders, '
      'when it is cancelled and opened again, the second list comes, and the first then fails, '
      'then it offers weather_app, its list not failed.', () async {
    final first = Completer<void>();
    final backend = FakeBackend(newProjectFolders: ProjectOfYourOwn.folders)
      ..foldersWait.add(first.future);
    final container = containerOver(backend);
    final newProject = container.read(newProjectProvider.notifier)..open();
    await pumpEventQueue();

    newProject
      ..leave()
      ..open();
    await pumpEventQueue();
    first.completeError(StateError('the connection dropped'));
    await pumpEventQueue();

    final shown = container.read(newProjectProvider);
    expect(
      (folder: shown?.folder?.name, failed: shown?.failure != null),
      (folder: ProjectOfYourOwn.weatherApp.name, failed: false),
    );
  });

  test(
    "Given New team open on Empty in kestrel, as a new chat's Role opens it, the server slow to list the roles, "
    'when it is cancelled and opened again, the second lists come, and the first then fail, '
    "then it stands open with the roles it read, saying nothing of those it couldn't.",
    () async {
      final first = Completer<void>();
      final backend = FakeBackend(projects: Projects.all)
        ..rolesWait.add(first.future);
      final container = containerOver(backend);
      final newTeam = container.read(newTeamProvider.notifier)
        ..openOn(
          null,
          project: Projects.kestrel,
          folder: Projects.kestrel.folder,
        );
      await pumpEventQueue();

      newTeam
        ..leave()
        ..openOn(
          null,
          project: Projects.kestrel,
          folder: Projects.kestrel.folder,
        );
      await pumpEventQueue();
      first.completeError(StateError('the connection dropped'));
      await pumpEventQueue();

      final shown = container.read(newTeamProvider);
      expect(
        (
          open: shown != null,
          read: shown?.roles != null,
          failed: shown?.failure != null,
        ),
        (open: true, read: true, failed: false),
      );
    },
  );

  test('Given kestrel renamed herd, the server slow to answer, '
      'when it is renamed kestrel-app before that answers, and the first answer then comes, '
      'then kestrel-app still shows as asked.', () async {
    final first = Completer<void>();
    final second = Completer<void>();
    final backend = FakeBackend(projects: Projects.all)
      ..renamesWait.addAll([first.future, second.future]);
    addTearDown(second.complete);
    final container = containerOver(backend);
    final renames = container.read(projectRenamesProvider.notifier);
    unawaited(renames.rename(Projects.kestrel.id, 'herd'));
    await pumpEventQueue();

    unawaited(renames.rename(Projects.kestrel.id, 'kestrel-app'));
    await pumpEventQueue();
    first.complete();
    await pumpEventQueue();

    expect(
      container.read(projectRenamesProvider)[Projects.kestrel.id],
      const RenameAsked.asked('kestrel-app'),
    );
  });

  test("Given Search's agent asked to pause, the server slow to answer, "
      'when it is asked to resume before that answers, and the pause then answers, '
      'then Search still shows resuming.', () async {
    final paused = Completer<void>();
    final resumed = Completer<void>();
    addTearDown(resumed.complete);
    final backend = FakeBackend(chats: ChatState.atRest)
      ..pausesWait.add(paused.future)
      ..resumesWait.add(resumed.future);
    final container = containerOver(backend);
    final listening = container.listen(chatsProvider, (_, _) {});
    addTearDown(listening.close);
    await pumpEventQueue();
    final actions = container.read(chatActionsProvider);
    actions.pause(ChatState.search.id);
    await pumpEventQueue();

    actions.resume(ChatState.search.id);
    await pumpEventQueue();
    paused.complete();
    await pumpEventQueue();

    final search = container
        .read(chatsProvider)
        .requireValue
        .singleWhere((chat) => chat.id == ChatState.search.id);
    expect(pauseOfferOf(search), PauseOffer.resuming);
  });

  test("Given a new chat in kestrel, its roles' listing held, "
      "when it moves to Basalt upkeep, Basalt upkeep's roles come, and kestrel's then come, "
      "then it offers Basalt upkeep's reviewer.", () async {
    final kestrels = Completer<void>();
    final basalts = Completer<void>();
    final backend = TemplatesPage.backend(basaltRoles: [basaltReviewer])
      ..rolesWait.addAll([Future.value(), kestrels.future, basalts.future]);
    final container = containerOver(backend);
    final newChat = container.read(newChatProvider.notifier);
    newChat
      ..open()
      ..moveTo(Projects.kestrel);
    await pumpEventQueue();

    newChat.moveTo(Projects.basalt);
    await pumpEventQueue();
    basalts.complete();
    await pumpEventQueue();
    kestrels.complete();
    await pumpEventQueue();

    expect([
      for (final role in container.read(newChatProvider)?.roles ?? <Role>[])
        role.path,
    ], contains(basaltReviewer.path));
  });
}
