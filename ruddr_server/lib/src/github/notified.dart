/// Whom GitHub notifies of what you post, as Post's sheets say it (S569;
/// github.md, *Post shows what leaves*: "who it's sent as and who GitHub
/// notifies"): each of [people], the logins of those taking part, as
/// GitHub writes them, once whatever their case, in the order they come;
/// never [you], and never one that's blank or missing.
List<String> notifiedOf(String you, Iterable<String?> people) {
  final me = you.toLowerCase();
  final notified = <String>[];
  for (final who in people) {
    if (who == null || who.isEmpty || who.toLowerCase() == me) continue;
    if (!notified.any((each) => each.toLowerCase() == who.toLowerCase())) {
      notified.add(who);
    }
  }
  return notified;
}
