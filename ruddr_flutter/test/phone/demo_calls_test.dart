import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;

// How the demo answers each of the backend's calls (A651; phone.md, *A
// demo*): from its own world, as the app's fake does, or refused in words. A
// call the app gains stands in none of the three, and fails here by its name
// until somebody says which it is: before, the demo took it from the fake
// unseen, as a stream that never told anything or a list with nothing in it.

/// The calls the demo answers from its own world: what it gives the fake as
/// it opens, or its own reading of it, with what you did since.
const fromItsWorld = {
  // Its chats, their threads and their agents' turns.
  'watchChats',
  'watchModels',
  'model',
  'history',
  'item',
  'message',
  'page',
  'send',
  'interrupt',
  'answer',
  'launch',
  'startTeam',
  'findInChat',
  'findInMessages',
  'filesNamed',
  'watchShortcuts',
  'watchShortcutsFor',
  'setRole',
  'undoFresh',
  // Its side threads, and its States.
  'threadPage',
  'startThread',
  'writeInThread',
  'readThread',
  'stateBlock',
  'askState',
  // Its terminals.
  'terminal',
  'startChatTerminal',
  'chatTerminal',
  // Its projects and its roles.
  'watchProjects',
  'watchProjectNumbers',
  'watchProjectKept',
  'roles',
  'roleFile',
  'agents',
  // Its decisions, and its page.
  'watchDecisions',
  'watchDecision',
  'findDecisions',
  'capture',
  'noteDecision',
  'answerDecision',
  'watchAgentPages',
  'watchAgentPage',
  'agentPageFile',
  'agentPageFilePart',
  'noteOnPage',
  'writeInPageNote',
  'sendPageNotes',
  'readPageNote',
  // Its reviews, and its code.
  'watchReview',
  'watchWork',
  'markReview',
  'markReviewFile',
  'markReviewCommit',
  'reviewChanges',
  'reviewChangeCommits',
  'reviewLines',
  'reviewCommitDiff',
  'reviewFindNames',
  'reviewFindLines',
  'filesWorktrees',
  'watchFilesTree',
  'watchFile',
  'filesWriter',
  'filesFile',
  'filesCode',
  'filesFind',
  'filesNote',
  'filesPage',
  'watchFilesNotes',
};

/// The calls the demo refuses, in the words its press shows, each made with
/// what the demo has.
final refusedInWords = <String, Future<Object?> Function(DemoBackend demo)>{
  'openReview': (demo) => demo.openReview(DemoWorld.docsPassId),
  'machineFolder': (demo) => demo.machineFolder('~/'),
  'pickGitHub': (demo) => demo.pickGitHub(DemoWorld.atlas.id, 'atlas/atlas'),
  'openPull': (demo) => demo.openPull(DemoWorld.atlas.id, 7),
  'reviewPostSheet': (demo) => demo.reviewPostSheet(DemoWorld.searchReviewId),
  'postIssue': (demo) => demo.postIssue('n1', title: 'Tiles', body: ''),
  'replyToIssue': (demo) => demo.replyToIssue(DemoWorld.atlas.id, 7, 'Yes.'),
  'issuePostSheet': (demo) => demo.issuePostSheet(DemoWorld.atlas.id, 7),
  'postIssueReply': (demo) =>
      demo.postIssueReply(DemoWorld.atlas.id, 7, words: 'Yes.'),
  'seenIssue': (demo) => demo.seenIssue(DemoWorld.atlas.id, 7, 1),
};

/// The calls the demo answers as the app's fake does, which is right.
const asTheFakeDoes = {
  // What you do to a chat, a project, a note, a decision, a page or a role,
  // which stands for as long as the demo does.
  'rename',
  'pick',
  'pickAgent',
  'pinSubscription',
  'setAutoCompact',
  'pause',
  'resume',
  'startFresh',
  'archive',
  'reopen',
  'deleteChat',
  'pullQueue',
  'pullQueueOf',
  'cancel',
  'sendAgain',
  'sendFate',
  'stage',
  'bringBack',
  'discardStaged',
  'endChatTerminal',
  'resolveThread',
  'retitleThread',
  'seeChat',
  'makeProject',
  'setProjectColour',
  'renameProject',
  'archiveProject',
  'reopenProject',
  'projectDeletion',
  'deleteProject',
  'notes',
  'setNoteTitle',
  'setNoteWords',
  'saveNote',
  'addNotePicture',
  'takeNotePicture',
  'deleteNote',
  'moveNote',
  'deleteDecisionNote',
  'editDecisionNote',
  'seeDecision',
  'resolvePageNote',
  'setPageNotes',
  'deletePageNote',
  'editPageNote',
  'seeAgentPage',
  'seeState',
  'openState',
  'readState',
  'closeState',
  'setReviewAsk',
  'setNotesLine',
  'giveReview',
  'startReviewer',
  'takeReviewBack',
  'markReviewTests',
  'seeReview',
  'reopenReview',
  'openedReview',
  'seenReviewGitHub',
  'setReviewBox',
  'saveRole',
  'moveRole',
  'watchRoles',
  'teams',
  'saveTeam',
  'moveTeam',
  'saveTeamFrom',
  'saveMarkdownPage',
  'filesSave',
  // Your drafts and your pictures, on the phone alone.
  'setDraft',
  'watchDrafts',
  'setBoxDraft',
  'putUpImage',
  'putUpImages',
  'readPicture',
  'pictures',
  // What each view says of a world with none: no routine, no link, no
  // agent to bring in, no folder to complete, no definition of a name, no
  // review still on its way, and so no package of one to prepare, or prepare
  // again, and no unit that a State left out.
  'earlierUnits',
  'watchReviewArrival',
  'tellsReviewSteps',
  'preparePackagesAgain',
  'preparePackages',
  'watchSubagents',
  'watchSubagentRun',
  'subagentRunPage',
  'watchCommandRun',
  'findInSubagentRun',
  'watchRoutines',
  'watchRoutinesWith',
  'links',
  'watchOn',
  'removeLink',
  'artifactPicture',
  'watchFound',
  'bringIn',
  'projectFolders',
  'folderHere',
  'completeFolder',
  'homeFolders',
  'gitHubWords',
  'fill',
  'watchChatTerminals',
  'watchProjectTerminals',
  'reviewDefinition',
  'reviewUses',
  'reviewHover',
  'reviewPlaces',
  'reviewSymbolsNamed',
  'reviewBlame',
  'reviewCommitTexts',
  'reviewLinked',
  'reviewPicture',
  'reviewCommitCode',
  'reviewTests',
  'filesPlaces',
  'filesBlame',
  'filesHover',
  'filesDefinition',
  'filesUses',
  'filesPageFile',
  'filesPageFilePart',
  'filesLinked',
  // What a phone kept as Ruddr was last behind: the demo keeps nothing.
  'asKept',
  'machineKept',
  'decisionsKept',
  // The kit's own look, and how the app draws a page.
  'pageKit',
  'agentPagePicture',
  'pagesStyle',
  'keepPagesStyle',
  'agentModels',
  'lookForAgents',
  'agentsMoved',
  // What an agent has for you comes as its own call ([DemoBackend]).
  'watchCalls',
  // No door of the demo reaches these: its projects are on no GitHub, and none
  // of their folders is gone; it has no routine, no subscription and no context
  // to compact, and its band stands where your PC's figures, its agents and its
  // account would.
  'unlink',
  'folderFits',
  'pointProjectAt',
  'setRoutineActive',
  'deleteRoutine',
  'undeleteRoutine',
  'pickSubscription',
  'compact',
  'pauseAll',
  'resumeAll',
  'watchPauseAll',
  'setResumesAfterRestart',
  'resumeInterrupted',
  'resumeAllInterrupted',
  'updateAll',
  'watchPullRequests',
  'openPulls',
  'pinPullRequest',
  'ignorePullRequest',
  'watchReviewCheck',
  'reviewCheckLines',
  'findInReviewCheck',
  'reviewCheckFiles',
  'watchIssuePages',
  'readPagesAgain',
  'watchIssues',
  'lookedAtIssues',
  'findIssues',
  'giveIssue',
  'startIssueCoordinator',
  'takeIssueBack',
  'watchCollaborators',
  'movePull',
  'askForReview',
  'takeAskBack',
  'pullPeople',
  'addCollaborator',
  'removeCollaborator',
  'watchIssue',
  'openIssue',
  'noteToIssue',
  'askIssueDraft',
  'setIssueDraft',
  'keepIssueBox',
  'watchUnposted',
  'dropUnposted',
  'dropDraft',
  'dropIssueReply',
  'restoreUnposted',
  'showReviewFile',
  'showReviewCommits',
  'askReviewSummary',
  'noteOnGitHub',
  'askDraft',
  'editDraft',
  'makeItTheDraft',
  'resolveHere',
  'resolveOnGitHub',
  'commentOnGitHub',
  'commentOnLines',
  'commentOnLinesNow',
  'draftOnLines',
  'postReview',
  'watchMachine',
  'watchAccount',
  'signIn',
  'cancelSignIn',
  'signOut',
  'readPlan',
  'planPageLink',
  'checkoutLink',
  'anywherePrice',
  'watchStarAsk',
  'star',
  'closeStar',
  'reach',
  'watchDisk',
  'measureDisk',
  'startCore',
  'setAwakePick',
  'awakeHeld',
  'goesToSleep',
  'wokeUp',
  'addToMachine',
  'signInAgent',
  'readAgentSignIn',
  'cancelAgentSignIn',
  'restartServer',
  'startLoop',
  'readProviders',
  'resetUsage',
  'addSubscription',
  'setSubscriptionPlan',
  'signInSubscription',
  'removeSubscription',
  'registerDevice',
  'tellScrolled',
  'pairing',
  'pairedToken',
  'pairWith',
  'pairThisApp',
  'pairOnWiFi',
  'pairedPc',
  'pcAnswers',
  'keyAt',
  'pairedUntold',
  'pairedTold',
  'pairPhone',
  'pairedPhones',
  'unpairPhone',
  'leave',
  'renameMachine',
  'serverChanges',
  'reportAnswer',
};

/// The names of every call and value the backend's interface declares, as
/// [source], its file, writes them.
Set<String> callsIn(String source) {
  final start = source.indexOf('abstract interface class Backend');
  final body = source
      .substring(start, source.indexOf('\n}\n', start))
      .replaceAll(RegExp('//.*'), '');
  final names = <String>{};
  final said = StringBuffer();
  var depth = 0;
  for (final char in body.substring(body.indexOf('{') + 1).split('')) {
    if ('({['.contains(char)) depth++;
    if (')}]'.contains(char)) depth--;
    said.write(char);
    if (char != ';' || depth != 0) continue;
    final call = said.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    said.clear();
    if (call.startsWith('static')) continue;
    final name =
        RegExp(r'\bget (\w+);').firstMatch(call) ??
        RegExp(r'\bset (\w+)\(').firstMatch(call) ??
        RegExp(r'(\w+)\(').firstMatch(call)!;
    names.add(name[1]!);
  }
  return names;
}

void main() {
  group(
    "Given the backend's calls, and how the demo answers each: from its own world, as the app's fake does, or refused in words,",
    () {
      late Set<String> calls;

      setUpAll(() {
        calls = callsIn(
          File('lib/src/backend/backend.dart').readAsStringSync(),
        );
      });

      test('when the two are read side by side, '
          'then no call is without its answer.', () {
        final answered = {
          ...fromItsWorld,
          ...refusedInWords.keys,
          ...asTheFakeDoes,
        };

        expect(calls.difference(answered), <String>{});
      });

      test('when the two are read side by side, '
          'then no answer is for a call the backend no longer has.', () {
        final answered = {
          ...fromItsWorld,
          ...refusedInWords.keys,
          ...asTheFakeDoes,
        };

        expect(answered.difference(calls), <String>{});
      });

      test('when the two are read side by side, '
          'then no call has two answers.', () {
        expect({
          ...fromItsWorld.intersection(asTheFakeDoes),
          ...fromItsWorld.intersection({...refusedInWords.keys}),
          ...asTheFakeDoes.intersection({...refusedInWords.keys}),
        }, <String>{});
      });
    },
  );

  test('Given the demo opened at 14:31 on 21 December 2026, '
      'when each call it refuses is made, '
      'then each is refused with words to show.', () async {
    final demo = DemoBackend(
      clock: Clock.fixed(DateTime(2026, 12, 21, 14, 31)),
    );

    final said = <String, String?>{};
    for (final MapEntry(key: name, value: make) in refusedInWords.entries) {
      try {
        await make(demo);
        said[name] = null;
      } on Refused catch (refusal) {
        said[name] = refusal.reason;
      }
    }

    expect({
      for (final MapEntry(:key, :value) in said.entries)
        if (value == null || value.trim().isEmpty) key,
    }, <String>{});
  });

  group(
    'Given the demo opened at 14:31 on 21 December 2026, its chats at work each on a command,',
    () {
      late DemoBackend demo;

      setUp(() {
        demo = DemoBackend(clock: Clock.fixed(DateTime(2026, 12, 21, 14, 31)));
      });

      test('when a new chat of each agent lists what its box offers, '
          'then each list comes.', () async {
        final listed = [
          for (final kind in [AgentKind.claude, AgentKind.codex])
            await demo
                .watchShortcutsFor(kind, DemoWorld.atlas.folder)
                .first
                .timeout(const Duration(seconds: 10)),
        ];

        expect(listed.map((lists) => lists.skills.length), [2, 2]);
      });

      test("when every chat's box lists what its agent offers, "
          'then each list comes.', () async {
        final listed = [
          for (final chat in demo.chats)
            await demo
                .watchShortcuts(chat.id)
                .first
                .timeout(const Duration(seconds: 10)),
        ];

        expect(listed.map((lists) => lists.skills.length), everyElement(2));
      });
    },
  );
}
