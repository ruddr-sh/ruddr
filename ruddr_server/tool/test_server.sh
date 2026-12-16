#!/bin/sh
# Prints the path of the server the tests run as a process, compiled from
# the current sources with `dart build cli`, building it first when those
# sources have no build yet, by the repository's tool/test_build.sh, which
# builds the agents' CLI for ruddr_client's tests too (S486). Every test
# that starts the server as a process runs this one executable, reused
# until lib/, bin/, the target, the dependencies (the lib/ of those taken
# from a path among them) or the Dart that compiles change, however many
# test files run at once, and each test still gives its server its own
# port, folder and database.
#
#   tool/test_server.sh [target]
#
# target is the entry point, relative to this package: bin/main.dart unless
# given. DART_BIN names the dart to build with; the default is the one on
# PATH. The builds live in .dart_tool/test_server/.
set -eu

package=$(cd "$(dirname "$0")/.." && pwd)
exec sh "$package/../tool/test_build.sh" "$package" "$@"
