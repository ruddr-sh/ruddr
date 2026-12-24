// What WebKit starts in bwrap's place, to put each page in its sandbox
// (beside.patch): bwrap itself, by the one path WebKit knows it at. It stands
// beside the app as page-sandbox, for a system that lets a program make a
// sandbox by its path, as Ubuntu 24.04's AppArmor does: allow-pages.sh names
// this one alone, which leaves the app, and what your agents run, as they were.
// The system reads that as a program starts, so it holds from the next page on,
// with Ruddr open.

#include <stdio.h>
#include <unistd.h>

int main(int argc, char** argv) {
  static char bwrap[] = "/usr/bin/bwrap";
  argv[0] = bwrap;
  execv(bwrap, argv);
  perror(bwrap);
  return 127;
}
