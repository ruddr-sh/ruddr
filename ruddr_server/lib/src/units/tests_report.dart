/// What reads dart test's and flutter test's json reports
/// (`--file-reporter json:<path>`), as shell functions, for bash 3.2 and
/// later (S487): a land's check reads its tests' reports with them, and
/// so can any script that runs tests and reads what passed. Each takes the
/// folder the tests ran from, whose paths a report gives relative or
/// absolute, and reads and prints them as from that folder, as a list of
/// files gives them:
///
/// - `_reportPassedWhole <folder> <report>...` prints each file the
///   reports show passing whole, a line each.
/// - `_reportListWhole <folder> <list> <report>...` prints why the files
///   the file `<list>` lists, a path a line, aren't all those the runs the
///   reports are of run, as each report names and counts them
///   (`allSuites`), a batched run's by its plan's batch files; nothing
///   when they are.
/// - `_reportPlatformed <folder> <file>...` succeeds when each file names
///   the platforms it runs on, as a run elsewhere leaves it out.
/// - `_reportNamed <folder> <report>` reads failing tests on its input, a
///   line each, their file, a tab and their name, `?` for a file not
///   known, and prints them, each `?` the report tells given.
/// - `_reportUnstarted <folder> <report>` prints each file a report's line
///   of our own, never dart test's, says couldn't start, a tab and why
///   (S807): `{"type":"unstarted","path":"<file>","why":"<one sentence>"}`,
///   as a run that GitHub's machines were to do and didn't.
/// - `_reportChanged <folder> <report>` prints what each such line of ours
///   says changed and fails nothing, its file, a tab and what (S917):
///   `{"type":"changed","path":"<file>","what":"<one sentence>"}`, as an
///   agent's new version that a live run met.
///
/// None of them knows what runs them: they read the files they're given
/// and print.
library;

/// The functions' text, to put in a script before what calls them.
const testsReportShell = r'''
# What the awk programs below share: a path as from the folder its tests
# ran in, folder (rel), that folder's own prefix and ./ left out; whether
# a path is a batch's (tool/test_batches.dart); and the number or the
# words at a key of the line.
_reportAwk='
  function rel(path) {
    if (folder != "" && index(path, folder "/") == 1) {
      path = substr(path, length(folder) + 2)
    }
    while (substr(path, 1, 2) == "./") path = substr(path, 3)
    return path
  }
  function batch(path) {
    return path ~ /(^|\/)\.dart_tool\/test_batches\/[^\/]*$/
  }
  # Whether the test file at path names the platforms it runs on, by its
  # library annotation @TestOn, before its directives: a run on another
  # platform leaves it out, adds no suite for it and counts none (L439).
  function platformed(path,    at, line, found) {
    at = folder == "" ? path : folder "/" path
    found = 0
    while ((getline line < at) > 0) {
      if (line ~ /^@TestOn\(/) { found = 1; break }
      if (line ~ /^(library|import|export|part|void|Future)[ ;(<]/) break
    }
    close(at)
    return found
  }
  function number(key) {
    if (match($0, "\"" key "\":(-?[0-9]+|null)")) {
      return substr($0, RSTART + length(key) + 3, RLENGTH - length(key) - 3)
    }
    return ""
  }
  function word(key,    at, i, c, out) {
    at = index($0, "\"" key "\":\"")
    if (at == 0) return ""
    out = ""
    for (i = at + length(key) + 4; i <= length($0); i++) {
      c = substr($0, i, 1)
      if (c == "\"") break
      if (c == "\\") {
        i++
        c = substr($0, i, 1)
        if (c == "n") c = "\n"
        else if (c == "t") c = "\t"
      }
      out = out c
    }
    return out
  }
'
# The failing tests on its input, a line each, their file, a tab, their
# name, ? for a file not known, with each ? that the json report $2 tells
# given, its tests run from folder $1: the file of the test of that name
# that failed there, else the one file it names, none for a batch's.
_reportNamed() {
  awk -v folder="$1" "$_reportAwk"'
    function failed(test,    name) {
      if (!(test in named) || batch(suite[test])) return
      name = named[test]
      if ((name in file) && file[name] != suite[test]) file[name] = "?"
      else file[name] = suite[test]
    }
    FILENAME == ARGV[1] {
      if (/"type":"start"/) run++
      if (/"type":"suite"/) {
        path = rel(word("path"))
        at[run SUBSEP number("id")] = path
        if (!(path in suites)) { suites[path] = 1; count++; only = path }
      }
      if (/"type":"testStart"/) {
        test = run SUBSEP number("id")
        named[test] = word("name")
        suite[test] = at[run SUBSEP number("suiteID")]
      }
      if (/"type":"testDone"/ && !/"result":"success"/) {
        failed(run SUBSEP number("testID"))
      }
      if (/"type":"error"/) failed(run SUBSEP number("testID"))
      next
    }
    {
      split($0, line, "\t")
      name = substr($0, length(line[1]) + 2)
      if (line[1] == "?" && (name in file) && file[name] != "?") {
        line[1] = file[name]
      } else if (line[1] == "?" && count == 1 && !batch(only)) {
        line[1] = only
      }
      print line[1] "\t" name
    }
  ' "$2" -
}
# Each file that report $2 says couldn't start, its path as from folder
# $1, a tab and why, on one line each (S807).
_reportUnstarted() {
  [ -s "$2" ] || return 0
  awk -v folder="$1" "$_reportAwk"'
    /"type":"unstarted"/ {
      why = word("why")
      gsub(/[ \t\n]+/, " ", why)
      print rel(word("path")) "\t" why
    }
  ' "$2"
}
# What each line of ours in report $2 says changed, its file's path as from
# folder $1, a tab and what, on one line each (S917).
_reportChanged() {
  [ -s "$2" ] || return 0
  awk -v folder="$1" "$_reportAwk"'
    /"type":"changed"/ {
      what = word("what")
      gsub(/[ \t\n]+/, " ", what)
      print rel(word("path")) "\t" what
    }
  ' "$2"
}
# Each file that the json reports $2 and after, dart test's, show passing
# whole, their tests run from folder $1, a line each, as from that folder:
# a suite's, its path, or in a batch, each of its files' groups, by the
# file's path (tool/test_batches.dart), each of whose tests ended, passing
# or skipped, its setUpAll, its tearDownAll and its loading among them, as
# many as it counts, as did its suite's own. A test started that didn't
# end, as a run ended in a tearDownAll leaves it, keeps its file out. A
# report of several runs, each from its start, reads as each. With
# _reportCounts, each file the reports name joins the file that names, a line
# each: 1 for one shown whole, else 0, then how many of its tests were green,
# red and skipped, then its path, a tab between them (S885).
_reportPassedWhole() {
  _reportFolder=$1
  shift
  _reportFiles=()
  for _report in "$@"; do
    [ -s "$_report" ] && _reportFiles[${#_reportFiles[@]}]=$_report
  done
  [ "${#_reportFiles[@]}" = 0 ] && return 0
  awk -v folder="$_reportFolder" -v counted="${_reportCounts:-}" "$_reportAwk"'
    /"type":"start"/ { run++ }
    /"type":"suite"/ { path[run SUBSEP number("id")] = rel(word("path")) }
    /"type":"group"/ {
      id = run SUBSEP number("id")
      suite = run SUBSEP number("suiteID")
      p = path[suite]
      if (number("parentID") == "null") {
        root[id] = 1
        if (!batch(p)) {
          file[id] = p; want[id] = number("testCount") + 0; suiteOf[id] = suite
        }
      } else if (batch(p) && ((run SUBSEP number("parentID")) in root)) {
        name = word("name")
        if (name ~ /^[^ ]*_test\.dart$/) {
          file[id] = rel(name); want[id] = number("testCount") + 0
          suiteOf[id] = suite
        }
      }
    }
    /"type":"testStart"/ {
      test = run SUBSEP number("id")
      owner = "suite" SUBSEP run SUBSEP number("suiteID")
      if (match($0, /"groupIDs":\[[0-9,]*\]/)) {
        n = split(substr($0, RSTART + 12, RLENGTH - 13), ids, ",")
        for (k = 1; k <= n; k++) {
          if ((run SUBSEP ids[k]) in file) owner = run SUBSEP ids[k]
        }
      }
      of[test] = owner
      open[owner]++
    }
    /"type":"testDone"/ {
      test = run SUBSEP number("testID")
      if (test in of) {
        open[of[test]]--
        if (word("result") != "success") {
          bad[of[test]] = 1
          red[of[test]]++
        } else if ($0 !~ /"hidden":true/) {
          got[of[test]]++
          if ($0 ~ /"skipped":true/) skipped[of[test]]++
          else green[of[test]]++
        }
      }
    }
    /"type":"error"/ {
      test = run SUBSEP number("testID")
      if (test in of) bad[of[test]] = 1
    }
    END {
      for (id in file) {
        own = "suite" SUBSEP suiteOf[id]
        whole = 0
        if (!(id in bad) && open[id] + 0 == 0 && got[id] + 0 == want[id] &&
            !(own in bad) && open[own] + 0 == 0) {
          print file[id]
          whole = 1
        }
        if (counted != "") {
          print whole "\t" green[id] + 0 "\t" red[id] + 0 "\t" \
            skipped[id] + 0 "\t" file[id] >> counted
        }
      }
    }
  ' "${_reportFiles[@]}"
}
# Why the files that file $2 lists, a path a line from folder $1, aren't
# all those the runs whose json reports are $3 and after run, their tests
# run from that folder, or nothing when they are: each file a run names
# must be listed, and a run that names fewer files than its allSuites
# counts, as one ended before it loaded them all, must count as many as
# are listed, or as few as those less the listed files that name the
# platforms they run on (@TestOn), which a run on another leaves out
# uncounted (L439). A batched run (tool/test_batches.dart), one that
# names a batch, is counted by its source files: each its plan's batches
# hold, by their groups, in every batch file of the folder that batch is
# in, must be listed, and the files it counts beside its batches with
# them must be as many as are listed, or as few, as a run's.
_reportListWhole() {
  _reportFolder=$1
  shift
  awk -v folder="$_reportFolder" "$_reportAwk"'
    function quoted(text) {
      gsub(quote, quote "\\" quote quote, text)
      return quote text quote
    }
    # Reads the batch files of folder dir of the plan, once: each file
    # their groups hold, which must be listed.
    function plan(dir,    at, ls, name, source, line, f, held) {
      if (dir in planned) return
      planned[dir] = 1
      at = folder == "" ? dir : dir == "" ? folder : folder "/" dir
      ls = "ls -1 -- " quoted(at == "" ? "." : at) " 2>/dev/null"
      while ((ls | getline name) > 0) {
        if (name !~ /_test\.dart$/) continue
        batches++
        source = (at == "" ? "" : at "/") name
        held = 0
        while ((getline line < source) > 0) {
          if (match(line, "^  group\\(" quote "[^" quote "]*" quote)) {
            held++
            f = rel(substr(line, RSTART + 9, RLENGTH - 10))
            if (!(f in sources)) { sources[f] = 1; planFiles++ }
            if (!(f in listed) && !why) why = "the list misses " f
          }
        }
        close(source)
        if (!held && !why) {
          why = "batch " (dir == "" ? "" : dir "/") name " holds no file"
        }
      }
      close(ls)
    }
    # Says why a run that counts n files runs other files than the list,
    # unless n is between the list less its files that name their
    # platforms and the list; prints nothing and is false when it is.
    function short(n, what,    f) {
      if (n == lists) return 0
      if (elsewhere == "") {
        elsewhere = 0
        for (f in listed) if (platformed(f)) elsewhere++
      }
      if (lists - elsewhere <= n && n <= lists) return 0
      if (elsewhere == 0) {
        print "a run " what " " n " files, the list holds " lists
      } else {
        print "a run " what " " n " files, the list holds " lists ", " \
          elsewhere " of them naming their platforms, so " \
          (lists - elsewhere) " to " lists
      }
      return 1
    }
    BEGIN { quote = sprintf("%c", 39); elsewhere = "" }
    FILENAME == ARGV[1] {
      if ($0 != "") { listed[rel($0)] = 1; lists++ }
      next
    }
    /"type":"start"/ { run++; count[run] = -1; named[run] = 0 }
    /"type":"allSuites"/ { count[run] = number("count") + 0 }
    /"type":"suite"/ && !why {
      named[run]++
      p = rel(word("path"))
      if (!batch(p)) {
        if (!(p in listed)) why = "the list misses " p
        next
      }
      batched[run] = 1
      dir = p
      sub(/\/?[^\/]*$/, "", dir)
      plan(dir)
    }
    END {
      if (why) { print why; exit }
      if (!run) { print "the reports name no file"; exit }
      for (r = 1; r <= run; r++) {
        if (count[r] < 0) {
          print "a report doesn\047t count its files"
          exit
        }
        if (named[r] >= count[r]) continue
        if (r in batched) {
          if (short(planFiles + count[r] - batches, "plans")) exit
        } else if (short(count[r], "counts")) {
          exit
        }
      }
    }
  ' "$@"
}
# Whether each test file $2 and after, a path from folder $1, names the
# platforms it runs on (@TestOn), as a run on another leaves it out, its
# tests none; false for no file (L439).
_reportPlatformed() {
  _reportFolder=$1
  shift
  awk -v folder="$_reportFolder" "$_reportAwk"'
    BEGIN {
      for (i = 1; i < ARGC; i++) if (!platformed(rel(ARGV[i]))) exit 1
      exit ARGC > 1 ? 0 : 1
    }
  ' "$@"
}
''';
