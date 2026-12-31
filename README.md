# Ruddr

**Manage decisions, not agents.**

Ruddr is a workspace for coding agents built around decisions. Your Claude Code, Codex, Antigravity and Grok agents work in silence, and reach you only with a decision to take, a design to approve or a blocker to lift.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/decide.dark.webp">
  <img src=".github/readme/decide.light.webp" alt="Ruddr's window: the chats on the left, a gold 1 on the one that needs you; its agent's words and a decision's card in the middle; and on the right the decision, Where do recent searches sit?, with its options and their captures">
</picture>

## A place between terminals and bots

Terminal managers keep your hands on every agent, and autonomous bots run without you. Each is right for some work. Ruddr is the place between them: agents do the work, and you make the decisions. It's made for work that goes to other people: a team, an open-source project, a carefully crafted product.

## What it does

- **Silence while they work.** Nothing calls you for a step along the way, a handoff between agents or a passing test. A gold count marks a chat that needs you; when there's no count, nothing does.
- **Decisions ready to answer.** A question comes with its options side by side, pictured when there's something to see, and the agent's recommendation. Answer with a click, at your desk or on your phone, and the work goes on.
- **Pages before code.** Designs, plans and reports come as pages. Pin a note on anything you see: the agent answers in its thread, and the page's next version answers the note.
- **A blocker to lift.** When an agent needs your permission, you see the command it wants to run. Allow it or deny it right there, and the agent goes on with your answer.
- **Agents that come back by themselves.** After a crash or a lost connection, they go on where they stopped. When a subscription reaches its limit, they go on with your next one, or as soon as it resets. They also update between turns, with no step of yours.
- **A chat that becomes a team.** When the work needs more hands, an implementer builds, a reviewer reviews each round, and you keep talking to the same chat. Each role runs on the agent you pick, so one vendor's work can be reviewed by another's.
- **Review beside the work.** Open a chat's branch or a pull request beside its chat. A note on a line goes to the agent whose work it is.
- **Your own agents.** Ruddr runs them from the TUIs you installed, just as you would: signed in as you, on your own plans with their makers. Each one's terminal opens live from its chat. Leave Ruddr, and your sessions resume without it.
- **Your own computer.** Your code and chats stay there and on your phone, encrypted end to end between the two, so we never see them. What you give an agent goes to its maker, as it does without Ruddr. Ruddr is an app and a server, both on your computer: close the app, and the server keeps your agents working.

## Get it

**Ruddr is being released in the coming weeks.** Leave your email at [ruddr.sh](https://ruddr.sh/?ref=github), and you get a message when it opens. Unsubscribe any time.

It will be free on your own machines, with no account, your phone on your own Wi-Fi or Tailscale included. [Anywhere](https://ruddr.sh/#pricing), the plan we sell, will reach your computer from your phone wherever you are, with a push when something waits on you.

**You can build it today.** It takes Flutter, at [the version our checks run](.github/actions/setup/action.yml), and cargo for one of the server's parts. Start with [the server's README](ruddr_server/README.md), on the machine your agents run on, then [the app's](ruddr_flutter/README.md).

## What's here

| Folder | What it is | Licence |
|---|---|---|
| [`ruddr_flutter`](ruddr_flutter) | The app, in Flutter, for macOS, Linux, Windows with WSL, Android and iPhone. | [PolyForm Shield 1.0.0](ruddr_flutter/LICENSE) |
| [`ruddr_server`](ruddr_server) | The server, in Serverpod. It runs your agents on your own machine: macOS, Linux or WSL. | [MIT](ruddr_server/LICENSE) |
| [`ruddr_client`](ruddr_client) | What the two speak, and `ruddr`, the command your agents reach you with. | [MIT](ruddr_client/LICENSE) |
| [`tool`](tool), [`.github`](.github) | The checks, and the changelog's tool. | [MIT](tool/LICENSE) |

Each agent runs in [herdr-core](https://herdr.dev/core), through [hc_client](https://pub.dev/packages/hc_client), the open-source Dart client we wrote for it. herdr keeps our terminals; Ruddr is what you look at instead.

## Built with itself

Ruddr has built itself since its fourth day, and this history is that build. [CHANGELOG.md](CHANGELOG.md) says what each version brought.

## Licences

**The app is source available.** Under [PolyForm Shield 1.0.0](ruddr_flutter/LICENSE) you can read it, build it and use it, at work too. You can't use it to provide a product that competes with Ruddr, or with anything we make with it, free or paid.

The server, the client and the tools are under MIT.

## Bugs and features

Pull requests are limited to our own team, so you help best with an issue in great detail. We check it, and order it with the rest of our work.

- **A bug:** [open an issue](https://github.com/ruddr-sh/ruddr/issues) with what you did, what you saw and what you expected.
- **A feature:** [open an issue](https://github.com/ruddr-sh/ruddr/issues) with what you want to do and what gets in the way.
- **A question:** [start a discussion](https://github.com/ruddr-sh/ruddr/discussions).
- **Something about security:** follow [SECURITY.md](SECURITY.md), and don't open an issue.

[CONTRIBUTING.md](CONTRIBUTING.md) says what else a report needs.

---

Claude Code, Codex, Antigravity and Grok are their makers' products. Ruddr runs them as you've installed them, and isn't made or endorsed by their makers.
