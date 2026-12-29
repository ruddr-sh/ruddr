"""The seconds a part's test files take, and its jobs' deal by them (A469).

    python3 tool/ci/seconds.py took <report.json> <folder>
    python3 tool/ci/seconds.py table <table> <took>...
    python3 tool/ci/seconds.py deal <shard> <total> <processes> <most> [<table>]
    python3 tool/ci/seconds.py share <shard> <total> [<table>]
    python3 tool/ci/seconds.py spent <report.json> <at once>
    python3 tool/ci/seconds.py ended <exit> <report.json> <folder> <file>...
    python3 tool/ci/seconds.py tested <report.json>...

took: each test file's seconds in a json report of its tests, as dart test
and flutter test write one, a line each, `<seconds> <path>`, the path from
<folder>, the package's: from its loading's start to its last test's end.
A file whose report was cut short counts as far as it came. A batch of the
server's (ruddr_server/tool/test_batches.dart) counts as the files in it, each
by its tests, whose names start with it, from the first's start to the last's
end.

table: of the took lines in the files given, each file's median, the
longest first, in the same lines: the table a deal reads. The runs that
wrote them are a check's recent jobs (tool/ci/seconds.sh), so the table
keeps itself.

deal: of the test files on stdin, a path a line from the package's folder,
those of job <shard> of <total>, each after its batch's number, `<batch>
<path>`: <processes> batches a round, as many rounds as hold <most> files a
batch, the costliest batch first, as its processes take them in turn. Each
file costs its seconds in the table; one the table hasn't, its folder's
median, else the nearest folder above's, else the table's; with no table,
or none it can read, each costs the same. The files, the costliest first,
then by path, go each to the job that costs least so far, of those holding
fewer than their share (the files over the jobs, rounded up), then
likewise to the job's batches: the same deal in every job, each file in
one. Files that cost the same go by path in turn, as with no table, the
deal by path the jobs had before it.

share: of the paths on stdin, a line each, the files it holds after it, a
space before each (ruddr_server/tool/test_batches.dart --held), those job
<shard> of <total> runs, a line each (S796). Each costs what its files do, as
a deal's: the costliest first, each goes to the job that costs least so far,
and a job's come in that order, as its slots take them in turn.

spent: how a json report's run spent its slots, <at once> of them, in words, a
line: how long it ran, and of its slots' seconds, how many its tests took, how
many its files' loading, and how many had nothing to run (S796).

ended: how each <file>, a path from <folder>, the package's, went in a dart
test of them one after another, whose json report and exit are given (S796), a
line each, `<exit> <whole seconds> <path>`, the exit one dart test of that
file alone would have had: 0 for one that passed, 79 for one that ran none of
its tests, 1 for one that failed; and a dash for one it never came to, which
has no end yet. A kill's exit, past 128, is always one file's, whatever failed
before it: the one under way, else the first it never came to, else the last. So
is any other that no file's failure tells. One that passed and told of none
fails its first.

tested: the seconds the tests of dart tests took, all together, whole, from
their json reports; one that can't be read counts as none (S796).
"""
import json
import math
import re
import statistics
import sys
from collections import defaultdict
from pathlib import PurePosixPath


# A batch of the server's, and the file a test in one is of, its first word.
BATCH = re.compile(r'(^|/)\.dart_tool/test_batches/batch_\d+_test\.dart$')
HELD = re.compile(r'(\S+_test\.dart)(?= |$)')


def events(report):
    """Each event of the json report at [report], but a line cut short."""
    with open(report, encoding='utf-8') as lines:
        for line in lines:
            try:
                yield json.loads(line)
            except ValueError:
                continue


def took(report, folder):
    """Each test file's path in [report] and its seconds."""
    folder = folder.rstrip('/') + '/'
    paths, of, started, ended = {}, {}, {}, {}
    for event in events(report):
        kind, time = event.get('type'), event.get('time', 0)
        if kind == 'suite':
            suite = event['suite']
            path = suite.get('path') or ''
            paths[suite['id']] = path[len(folder):] if path.startswith(folder) else path
        elif kind == 'testStart':
            test = event['test']
            file = paths.get(test['suiteID'], '')
            if BATCH.search(file):
                held = HELD.match(test.get('name') or '')
                # Its own loading is no file's.
                if not held:
                    continue
                file = held[1]
            of[test['id']] = file
            started[file] = min(started.get(file, time), time)
        elif kind == 'testDone' and event.get('testID') in of:
            file = of[event['testID']]
            ended[file] = max(ended.get(file, time), time)
    for file, start in started.items():
        yield file, (ended.get(file, start) - start) / 1000


def spent(report, slots):
    """How the run [report] tells of spent its [slots], in words."""
    suites, of, loads = {}, {}, {}
    last = loading = 0
    for event in events(report):
        kind, time = event.get('type'), event.get('time', 0)
        last = max(last, time)
        if kind == 'testStart':
            test = event['test']
            if (test.get('name') or '').startswith('loading '):
                loads[test['id']] = time
            else:
                of[test['id']] = test['suiteID']
                suites.setdefault(test['suiteID'], [time, time])
        elif kind == 'testDone':
            if event.get('testID') in loads:
                loading += time - loads.pop(event['testID'])
            elif event.get('testID') in of:
                suites[of[event['testID']]][1] = time
    whole = slots * last / 1000
    tests = sum(end - start for start, end in suites.values()) / 1000
    loading /= 1000
    nothing = max(0, whole - tests - loading)
    part = round(100 * nothing / whole) if whole else 0
    return (
        f'{last / 1000:.0f} s, {slots} at once: {tests:.0f} s of tests, '
        f'{loading:.0f} s loading, {nothing:.0f} s with nothing to run ({part}%)'
    )


def runs_in(report, folder):
    """Each file [report] tells of, by its path from [folder], the package's:
    how many tests it has and has ended, whether one ran, and one failed, and
    when its tests started and ended, in milliseconds."""
    folder = folder.rstrip('/') + '/'
    paths, of = {}, {}
    files = {}
    for event in events(report):
        kind, time = event.get('type'), event.get('time', 0)
        if kind == 'suite':
            path = event['suite'].get('path') or ''
            path = path[len(folder):] if path.startswith(folder) else path
            paths[event['suite']['id']] = path
            files.setdefault(path, {
                'count': None, 'ended': 0, 'ran': False, 'failed': False,
                'from': None, 'to': None,
            })
        elif kind == 'group' and event['group'].get('parentID') is None:
            file = files[paths[event['group']['suiteID']]]
            file['count'] = event['group'].get('testCount')
        elif kind == 'testStart':
            test = event['test']
            loads = (test.get('name') or '').startswith('loading ')
            of[test['id']] = (paths[test['suiteID']], loads)
            file = files[paths[test['suiteID']]]
            if not loads and file['from'] is None:
                file['from'] = file['to'] = time
        elif kind == 'testDone' and event.get('testID') in of:
            path, loads = of[event['testID']]
            file = files[path]
            if event.get('result') != 'success':
                file['failed'] = True
            if loads:
                continue
            file['to'] = time
            if not event.get('hidden'):
                file['ended'] += 1
                file['ran'] = file['ran'] or not event.get('skipped')
    return files


def ended(exit, report, folder, files):
    """Each of [files]' exit, seconds and path, as the module's doc says."""
    try:
        told = runs_in(report, folder)
    except OSError:
        told = {}
    went, under_way = {}, None
    for path in files:
        file = told.get(path)
        if not file or not (file['from'] is not None or file['failed'] or file['count'] == 0):
            went[path] = None
            continue
        if file['count'] is None or file['ended'] < file['count']:
            under_way = path
        went[path] = 1 if file['failed'] else 0 if file['ran'] else 79
    # A kill is one whatever failed before it; any other exit is a file's own
    # only where no failure tells it.
    killed = exit > 128
    if killed or exit not in (0, 79) and 1 not in went.values():
        never = [path for path in files if went[path] is None]
        went[under_way or (never or files)[0 if never else -1]] = exit
    elif under_way or not any(end is not None for end in went.values()):
        # Unfinished, or none told of, whatever its exit says.
        went[under_way or files[0]] = 1
    for path in files:
        file = told.get(path) or {}
        took = ((file.get('to') or 0) - (file.get('from') or 0)) / 1000
        yield ('-' if went[path] is None else went[path]), round(took), path


def tested(reports):
    """The seconds [reports]' tests took, all together."""
    whole = 0
    for report in reports:
        try:
            told = runs_in(report, '')
        except (OSError, KeyError):
            continue
        whole += sum((file['to'] or 0) - (file['from'] or 0) for file in told.values())
    return round(whole / 1000)


def read_table(path):
    """The table at [path]: each file's seconds; none when it can't be read."""
    table = {}
    try:
        with open(path, encoding='utf-8') as lines:
            for line in lines:
                seconds, _, file = line.strip().partition(' ')
                if file:
                    table[file] = float(seconds)
    except (OSError, ValueError):
        return {}
    return table


def costs(files, table):
    """Each of [files]' cost by [table], as the module's doc says."""
    if not table:
        return {file: 1.0 for file in files}
    folders = defaultdict(list)
    for file, seconds in table.items():
        for folder in PurePosixPath(file).parents:
            folders[str(folder)].append(seconds)
    medians = {folder: statistics.median(each) for folder, each in folders.items()}
    whole = statistics.median(table.values())
    cost = {}
    for file in files:
        if file in table:
            cost[file] = table[file]
            continue
        cost[file] = next(
            (medians[str(folder)] for folder in PurePosixPath(file).parents
             if str(folder) in medians),
            whole,
        )
    return cost


def deal(files, count, cost, most):
    """[files] dealt to [count] bins of at most [most] each, each to the bin
    that costs least so far, the costliest first: the bins, in order."""
    bins = [[0.0, i, []] for i in range(count)]
    for file in sorted(files, key=lambda file: (-cost[file], file)):
        free = [each for each in bins if len(each[2]) < most]
        least = min(free, key=lambda each: (each[0], each[1]))
        least[0] += cost[file]
        least[2].append(file)
    return bins


def main(args):
    command = args[0] if args else ''
    if command == 'took' and len(args) == 3:
        for path, seconds in took(args[1], args[2]):
            print(f'{seconds:.3f} {path}')
    elif command == 'table' and len(args) >= 2:
        each = defaultdict(list)
        for name in args[2:]:
            try:
                with open(name, encoding='utf-8') as lines:
                    for line in lines:
                        seconds, _, file = line.strip().partition(' ')
                        if file:
                            each[file].append(float(seconds))
            except (OSError, ValueError):
                continue
        rows = sorted(
            ((statistics.median(times), file) for file, times in each.items()),
            key=lambda row: (-row[0], row[1]),
        )
        with open(args[1], 'w', encoding='utf-8') as out:
            out.writelines(f'{seconds:.3f} {file}\n' for seconds, file in rows)
    elif command == 'deal' and len(args) in (5, 6):
        shard, total, processes, most = (int(arg) for arg in args[1:5])
        files = sorted({line.strip() for line in sys.stdin if line.strip()})
        cost = costs(files, read_table(args[5]) if len(args) == 6 else {})
        share = math.ceil(len(files) / total)
        job = deal(files, total, cost, share)[shard - 1][2]
        if not job:
            return
        rounds = math.ceil(len(job) / (processes * most))
        batches = deal(job, min(processes * rounds, len(job)), cost, most)
        batches.sort(key=lambda each: (-each[0], each[1]))
        for number, (_, _, part) in enumerate(batches):
            for file in part:
                print(f'{number} {file}')
    elif command == 'share' and len(args) in (3, 4):
        shard, total = int(args[1]), int(args[2])
        held = {
            words[0]: words[1:] or words
            for words in (line.split() for line in sys.stdin)
            if words
        }
        files = [file for each in held.values() for file in each]
        cost = costs(files, read_table(args[3]) if len(args) == 4 else {})
        whole = {path: sum(cost[file] for file in each) for path, each in held.items()}
        for path in deal(held, total, whole, len(held))[shard - 1][2]:
            print(path)
    elif command == 'ended' and len(args) > 4:
        for exit, seconds, path in ended(int(args[1]), args[2], args[3], args[4:]):
            print(f'{exit} {seconds} {path}')
    elif command == 'tested':
        print(tested(args[1:]))
    elif command == 'spent' and len(args) == 3:
        print(spent(args[1], int(args[2])))
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
