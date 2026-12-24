import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// What you haven't posted on GitHub (S709; github.md, *What you haven't
/// posted*): your reviews and your replies to issues that wait here for
/// Post, as a project's Unposted tab lists them. Nothing here writes to
/// GitHub. Errors are [AgentException]s.
class UnpostedEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each call checks
  /// ([OwnerVoice]), or an agent's own, which each one refuses.
  @override
  bool get requireLogin => true;

  /// What waits in project [projectId], of every repository it holds words
  /// for: a snapshot with a row for each PR and each issue that holds
  /// something of yours to post, then each row as it changes, comes or
  /// goes. With no project, every project's. It reads what's kept here, with
  /// no call to GitHub. An unknown project is an error on the stream.
  Stream<UnpostedEvent> watch(Session session, int? projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.reviews.unposted(projectId),
      );

  /// Delete: takes away all that's kept here of row [key], for every device:
  /// a review's comments, replies and summary, or a reply, on its card and
  /// in its box. A review begun on GitHub is left as it is, and its row
  /// stays; one with nothing kept here is refused. Returns what [restore]
  /// takes. An agent's process is refused.
  Future<String> drop(Session session, String key) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.dropUnposted(key);
      });

  /// Undo of the [drop] that returned [dropped]: each draft back as it
  /// stood, its words, its author and its time. Where something newer was
  /// written meanwhile, that stays. Refused once the server forgot it, as
  /// after its restart. An agent's process is refused.
  Future<void> restore(Session session, String dropped) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.restoreUnposted(dropped);
      });
}
