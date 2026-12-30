// The mod by which a live run hands its Claude a message with no typing (S914;
// tool/live/way_in.dart): code Claude Code runs inside its session, from the
// run's own copy of Ruddr's plugin. It takes each message from the session's
// folder, `way-in/<n>.json`, in order, and writes what the call answered beside
// it, `way-in/<n>.answer.json`.

let taken = 0
let looking = false

// The next message, once it's there: one look at a time, so none is taken twice.
async function next($) {
  if (looking) return null
  looking = true
  try {
    const asked = `way-in/${taken + 1}.json`
    if (!(await $.fs.exists(asked))) return null
    const { text, inTurn } = JSON.parse(await $.fs.read(asked))
    taken += 1
    return { text, inTurn, answered: `way-in/${taken}.answer.json` }
  } finally {
    looking = false
  }
}

async function look($) {
  const message = await next($)
  if (message === null) return
  const { text, inTurn, answered } = message
  let answer
  try {
    answer = inTurn
      ? await $.prompt.submit({ text, asUser: true, wait: false })
      : await $.prompt.submit({ text, asUser: true })
  } catch (error) {
    answer = { drop: String(error?.message ?? error) }
  }
  await $.fs.write(answered, JSON.stringify(answer))
}

export function register(on) {
  on('session.start', async ($, e, goOn) => {
    $.clock.every(250, () => look($))
    await $.fs.write('way-in/ready', '')
    return goOn(e)
  })
}
