/// What the server's copy of a repository's open pull requests, or of its
/// open issues, says of how it stands to GitHub: its [rows], whether a
/// reading of them ended since it was opened ([read]), when it last matched
/// GitHub ([readAt]), and whether GitHub was [reached] the last time it was
/// read (S579; S672).
mixin GitHubCopy {
  List<Object> get rows;
  bool get read;
  DateTime? get readAt;
  bool get reached;

  /// Whether a read of them from GitHub has ended. Until one has, the rows
  /// told are those its first read has brought so far, each on its own, its
  /// end last.
  bool get everRead => reached || readAt != null;

  /// Whether none has, the last one having failed, and there's no row yet:
  /// nothing is known of them, not that there are none.
  bool get neverRead => read && !everRead && rows.isEmpty;

  /// Since when they stand while GitHub is out of reach; null while it's
  /// reached, and for a copy that never matched it, which has no time to
  /// say.
  DateTime? get outOfReachSince => reached ? null : readAt;
}
