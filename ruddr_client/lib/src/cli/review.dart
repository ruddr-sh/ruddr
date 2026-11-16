import 'arguments.dart';
import 'command.dart';

/// `ruddr review`: a review on your chat, as a page of it (S115;
/// review.md, Built in Ruddr).
final class ReviewCommand extends RuddrFamily {
  ReviewCommand(super.context) {
    action(
      'open',
      ArgumentShape(
        rest: 'url',
        validate: (raw, args) => requireArguments(raw.length <= 1),
      ),
      (client, token, args) {
        final url = args.tail(0);
        return client.reviews.openFor(token, url.isEmpty ? null : url.first);
      },
    );
  }

  @override
  String get name => 'review';
}
