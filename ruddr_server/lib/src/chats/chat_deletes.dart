import '../agents/agent_service.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../pages/save_lines.dart';
import '../routines/routines.dart';
import '../state/state_service.dart';
import '../team/member_asks.dart';
import '../threads/thread_service.dart';
import '../transcripts/kept_words.dart';
import '../transcripts/last_words.dart';
import '../transcripts/said_files.dart';
import '../transcripts/transcript_service.dart';
import '../units/units.dart';
import '../units/wakes.dart';
import 'chat_list.dart';
import 'met_goals.dart';
import 'place_drafts.dart';

/// Delete (S101; agents.md, A chat's menu, Delete, p3 A): Ruddr forgets a
/// chat, any chat, archived or not: its messages, its name and its face,
/// and a coordinator's takes its members. What it made, its pages and
/// decisions, stays with the project, and its session is never deleted:
/// its agent ends, the session stays Claude's or Codex's, where it ran,
/// and Bring in can find it again.
///
/// Each service that keeps something of a chat forgets it, in turn: the
/// agents first, which end its agent, keep its row as its id's alone and
/// drop what goes with it, its images but its decisions' and pages', then
/// the rail's row, its transcripts, threads, state, units, asks, asks
/// to be woken, the lines your saves owe it (S408), the file of what was
/// said in it (S649), its words kept for Find (S836), its routines (S682),
/// the lines of its goals met (S534), what you were writing in it, its
/// pictures too (S748), and the last words your PC's disk couldn't take
/// (S749). A service this server doesn't run keeps nothing to forget.
final class ChatDeletes {
  ChatDeletes({
    required this.agents,
    required this.list,
    required this.decisions,
    this.transcripts,
    this.threads,
    this.state,
    this.units,
    this.asks,
    this.wakes,
    this.saves,
    this.said,
    this.words,
    this.routines,
    this.drafts,
    this.lastWords,
    this.metGoals,
  });

  final AgentService agents;
  final ChatList list;

  /// The decisions and pages, which stay, and whose images, kept with
  /// their chat's (S84), stay with them.
  final DecisionService decisions;
  final TranscriptService? transcripts;
  final ThreadService? threads;
  final StateService? state;
  final Units? units;
  final MemberAsks? asks;
  final Wakes? wakes;
  final SaveLines? saves;
  final SaidFiles? said;
  final KeptWords? words;
  final LastWords? lastWords;
  final Routines? routines;
  final PlaceDrafts? drafts;
  final MetGoals? metGoals;

  /// Deletes chat [chatId], a coordinator's members first, as Delete does.
  /// Completes once each service has forgotten them. Returns the chats it
  /// deleted.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `running` while one of them is launching or coming back, when
  /// nothing is deleted.
  Future<List<int>> delete(int chatId) async {
    await agents.untilRead();
    final ids = agents.goingWith(chatId);
    if (ids.isEmpty) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final pictures = drafts?.picturesOfChats(ids);
    await agents.forget(
      ids,
      keepImages: {for (final id in ids) id: await decisions.imagesOf(id)},
    );
    await list.forgetChats(ids);
    await transcripts?.forgetChats(ids);
    await threads?.forgetChats(ids);
    await state?.forgetChats(ids);
    await units?.forgetChats(ids);
    await asks?.forgetChats(ids);
    await wakes?.forgetChats(ids);
    await saves?.forgetChats(ids);
    for (final id in ids) {
      await said?.forget(id);
    }
    await words?.forget(ids);
    await routines?.forgetChats(ids);
    await lastWords?.forgetChats(ids);
    metGoals?.forgetChats(ids);
    await decisions.forgetChats(ids);
    await drafts?.forgetChats(ids, pictures: pictures!);
    return ids;
  }
}
