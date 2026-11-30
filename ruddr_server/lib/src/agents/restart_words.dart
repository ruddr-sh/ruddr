/// What a restart's pause line says stopped its agent's terminal (S233;
/// startup.md, The agents after a restart; design page 41, section 4,
/// "Paused at 14:33 · WSL restarted"): hc's reason for a terminal it lost
/// (HcTerminal.lost), in words, by where the server runs.
///
/// | hc's reason          | in WSL              | elsewhere               |
/// |----------------------|---------------------|-------------------------|
/// | `stopped_by_restart` | WSL restarted       | hc restarted            |
/// | `host_shutdown`      | WSL shut down       | logged out or shut down |
/// | `holder_lost`        | hc's holder stopped | hc's holder stopped     |
///
/// hc tells `stopped_by_restart` of a terminal that wasn't running any more
/// once it started again, which in WSL is WSL's restart; `host_shutdown`
/// when the host shut down or its user logged out, which in WSL is WSL
/// shutting down; `holder_lost` when its holder, the process that keeps
/// its terminals, died. Null for any other reason, and for none: a
/// terminal hc no longer lists says nothing of why.
String? restartWords(String? reason, {required bool onWsl}) => switch (reason) {
  'stopped_by_restart' => onWsl ? 'WSL restarted' : 'hc restarted',
  'host_shutdown' => onWsl ? 'WSL shut down' : 'logged out or shut down',
  'holder_lost' => "hc's holder stopped",
  _ => null,
};
