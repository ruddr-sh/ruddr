// Whether a process still runs, as the reader's follower asks of the
// server it follows for (`reader.mjs`; S276's, for Cursor's): as `kill -0`
// asks it, but one that runs as another user, which the asker may not
// signal, still runs.
export function runs(pid) {
  try {
    process.kill(pid, 0);
    return true;
  } catch (error) {
    return error?.code === 'EPERM';
  }
}
