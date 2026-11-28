import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';

/// Claude's stored login's plan (S222; subscriptions.md, A subscription's
/// plan), as its config, `.claude.json`, names it in its `oauthAccount`:
/// its `planDisplayName`, Pro, Max or Ultra, else its
/// `organizationRateLimitTier`, `default_claude_max_20x` Ultra's and
/// `default_claude_max_5x` Max's. Those two fields alone are read: the
/// file holds the owner's own details, and nothing else of it is kept.
abstract final class ClaudeLoginPlan {
  /// The plan [config], the config's JSON decoded, names; null for none.
  static SubscriptionPlan? of(Object? config) {
    if (config case {'oauthAccount': final Map account}) {
      final shown = switch (account['planDisplayName']) {
        final String name => _shown[name.trim().toLowerCase()],
        _ => null,
      };
      return shown ?? _tiers[account['organizationRateLimitTier']];
    }
    return null;
  }

  /// The plan the config at [path] names; null for none, or a file it
  /// can't read or decode.
  static Future<SubscriptionPlan?> read(String path) async {
    try {
      return of(jsonDecode(await File(path).readAsString()));
    } on Object {
      return null;
    }
  }

  static const _shown = {
    'pro': SubscriptionPlan.pro,
    'max': SubscriptionPlan.max,
    'ultra': SubscriptionPlan.ultra,
  };

  static const _tiers = {
    'default_claude_max_20x': SubscriptionPlan.ultra,
    'default_claude_max_5x': SubscriptionPlan.max,
  };
}
