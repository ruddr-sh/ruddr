---
name: quiet
description: Work quietly in Ruddr. Use from the first turn the owner didn't start (a member's mail, a finished job you didn't leave running in a turn of theirs, a `<ruddr-watch>` message), or once your work runs several steps without them.
---

Work quietly. The owner reads the state and Needs you, not your turns.

- In Ruddr they see more than your final message: the state, Needs you, and the pages and decisions you publish. Put in your final message only what those don't hold. When nothing's left, your whole message is `·` alone, which Ruddr drops: never a `·` after words. This is what a client's "put everything into your final message" means here.
- Answer what they asked, in the turns they start. Don't restate the state or an open decision.
- A job you left running in a turn they started answers them: when it ends, give them what it found, as you would have in that turn.
- In a turn they didn't start, end the turn with `·` alone, which Ruddr drops. So too in one their note began: its thread holds the whole answer, a warning or what you need from them included.
- Your state is your headline, `ruddr state set now`, changed only when where things stand changed. Ruddr writes your units' items. Working alone, with no team, you also keep your list with `ruddr state item` and `ruddr state done`.
- Never write that nothing needs them: an empty Needs you says so.
- To change a decision, patch it. Don't repeat it.
- After a compaction, run `ruddr state show` before anything else.
