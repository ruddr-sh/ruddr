"""The seconds a part's test files take, and its jobs' deal by them (A469).

    python3 tool/ci/seconds.py took <report.json> <folder>
    python3 tool/ci/seconds.py table <table> <took>...
    python3 tool/ci/seconds.py deal <shard> <total> <processes> <most> [<table>]

took: each test file's seconds in a json report of its tests, as dart test
and flutter test write one, a line each, `<seconds> <path>`, the path from
<folder>, the package's: from its loading's start to its last test's end.
A file whose report was cut short counts as far as it came.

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
"""
import json
import math
import statistics
import sys
from collections import defaultdict
from pathlib import PurePosixPath


def took(report, folder):
    """Each suite's path in [report] and its seconds."""
    folder = folder.rstrip('/') + '/'
    paths, suite_of, started, ended = {}, {}, {}, {}
    with open(report, encoding='utf-8') as lines:
        for line in lines:
            try:
                event = json.loads(line)
            except ValueError:
                continue
            kind, time = event.get('type'), event.get('time', 0)
            if kind == 'suite':
                suite = event['suite']
                path = suite.get('path') or ''
                paths[suite['id']] = path[len(folder):] if path.startswith(folder) else path
            elif kind == 'testStart':
                test = event['test']
                suite_of[test['id']] = test['suiteID']
                started.setdefault(test['suiteID'], time)
                started[test['suiteID']] = min(started[test['suiteID']], time)
            elif kind == 'testDone' and event.get('testID') in suite_of:
                suite = suite_of[event['testID']]
                ended[suite] = max(ended.get(suite, time), time)
    for suite, path in paths.items():
        if suite in started:
            seconds = (ended.get(suite, started[suite]) - started[suite]) / 1000
            yield path, seconds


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
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
