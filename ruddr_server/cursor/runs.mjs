// Whether an agent's process still runs, as its reader's follower and its
// readiness's watcher both ask (`reader.mjs`, `hook.mjs`; S276): as
// `kill -0` asks it, but one that runs as another user, which the asker
// may not signal, still runs.
export function runs(pid) {
  try {
    process.kill(pid, 0);
    return true;
  } catch (error) {
    return error?.code === 'EPERM';
  }
}
