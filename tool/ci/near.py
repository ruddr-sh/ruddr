"""The test files near a change, for each part that runs tests (S890): what to
run before handing it in. A land runs every test the change could reach.

    python3 tool/ci/near.py <from> [<to>]

The change is what git says differs from <from> to <to>, two commits or
trees, or from <from> to what's checked out, new files told to git
(git add -N). The files are read as they're checked out.

It prints a line for each file: the part, the test file from the repository's
root and why, a tab between them; or the part, `whole` and why, where no name
leads to its tests, which the land's check runs. A part the change doesn't
touch, by its paths in tool/ci/parts.txt, has no line.

A test file is near:

- when the change holds it;
- when its own name holds a changed file's;
- when it holds the name of a class or a member the change declares, or of
  the class, or the function outside one, that it changes, which at most RARE
  of the part's test files do;
- when it holds words that the change takes out of the code, which at most
  MANY of the part's test files do;
- when it opens a changed file by its path, or lists a folder that holds
  one: itself, or by the support files it imports; for C and C++, and a
  script of the app's platforms', by a file that includes it or a script that
  names it too, as those tests that build some of the Windows runner do;
- when it imports a changed file, or a support file that does, which at
  most MANY of the part's test files do;
- when its folder is the changed code's, as test/chats is lib/src/chats's:
  every folder but WIDE's;
- when ALWAYS names it.

A part is whole where a name can't lead: a package's pubspec, generated
code, a migration, native code but the app's, a font or a picture, tool/ci's
own; and where no test is near a changed file of the part's, unless what
changed is words, a comment, a person's own tool, a test that the part's runs
skip, or the app's native code: no test of the app's runs that but one that
names it, and its builds are its check. Nor is one whole for a file that no
test of its own is near where another part's is: ruddr_client's code has the
client's tests, and the server's part then runs what else is near alone.
So are QUICK's, whose tests take a few minutes in all.

What it misses: of the 64 changes that a land's red test told on from 23
November to 25 December 2026, 59 had one of these near, or a part that ran
whole; each of the other five was a piece of the app seen inside the whole
shell (S886), which its land's check finds.
"""
import collections
import os
import posixpath
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# How many of a part's test files may hold a name before it tells nothing,
# and how many may import a file.
RARE = 30
MANY = 100

# The folders whose tests are too many to be near by their folder alone: the
# app's whole shell, 45% of all the suites' time.
WIDE = {'ruddr_flutter/test/shell/'}

# The parts whose tests are run whole, with how long they take in all.
QUICK = {'client': 'its tests take 4 minutes in all',
         'tool': 'its tests take 4 minutes in all'}

# The parts that choose among their package's other tests too, those no land
# runs, but the folders named, which are another part's.
OTHERS = {'server': ['test/units/']}

# The tests that hold a list a change adds to without a name of theirs: an
# agent's row, a skill's text, and the parts' own.
ALWAYS = {
    'server': {
        'test/agents/agent_descriptors_test.dart': 'the list of the agents',
        'test/agents/agent_versions_test.dart': 'the list of the agents',
        'test/machine/machine_check_test.dart': 'the list of the agents',
        'test/agents/launch_recipe_test.dart': "the skills' text",
        'test/chats/wake_skill_relaunch_test.dart': "the skills' text",
    },
    'app': {'test/app_test.dart': "the app's start"},
    'units': {
        'test/units/ci_part_reads_test.dart': 'what each part reads',
        'test/units/ci_parts_test.dart': "the parts' list",
    },
}

# The files whose names lead to none of their tests, and what they are.
NAMELESS = [(re.compile(path), what) for path, what in (
    (r'(^|/)(pubspec\.(yaml|lock)|dart_test\.yaml)$|^ruddr_\w+/hook/',
     "a package's own settings"),
    (r'/lib/src/generated/|^ruddr_client/lib/src/protocol/|/test_tools/',
     'generated code'),
    (r'^ruddr_server/migrations/', 'a migration'),
    (r'\.(c|cc|cpp|gradle|h|java|kt|m|mm|rs|swift)$', 'native code'),
    (r'^(?!.*/test/).*\.(gif|ico|jpe?g|otf|png|svg|ttf|webp)$',
     'a font or a picture'),
    (r'^(tool/ci|\.github)/', "the check's own"),
)]

# The app's native code: all of its platforms' folders, with what builds and
# packs them, and its C, C++, Java, Kotlin, Swift and the like anywhere.
NATIVE = re.compile(
    r'^ruddr_flutter/(?:(?:android|ios|linux|macos|web|windows)/(?!.*\.dart$)'
    r'|.*\.(?:c|cc|cpp|gradle|h|java|kt|m|mm|rs|swift)$)')
# A script, and a file of C or C++, and what the second includes.
SCRIPT = re.compile(r'\.(?:ps1|py|sh)$')
IN_C = re.compile(r'\.(?:c|cc|cpp|h|mm|m)$')
INCLUDE = re.compile(r'^\s*#\s*(?:include|import)\s+"([^"]+)"', re.M)

IMPORT = re.compile(r"^\s*(?:import|export|part)\s+'([^']+)'", re.M)
WORD = re.compile(r'[A-Za-z_]\w{3,}')
LISTS = re.compile(r"Directory\(\s*'(?:\$\{Directory\.current\.path\}/"
                   r"|(\$\{Directory\.current\.parent\.path\}/|\.\./))?([\w./-]*)'")
CLASS = re.compile(r'\b(?:class|mixin|enum|typedef|extension type|extension)\s+(\w+)')
# A function, a getter or a field, at the top level or in a class, by its
# indent, as dart format writes it: what stands deeper is a function's own.
MEMBER = re.compile(
    r'^(?:  )?(?! )(?!(?:assert|await|export|import|library|part|return|throw|yield)\b)'
    r'(?:(?:static|final|const|late|abstract|external|covariant|var) )*'
    r'(?:(?:\([^()]*\)\??|[\w<>?,. ]+?) )?(?:get |set )?(?!(?:get|set|operator) )(\w+)'
    r'(?:<[^(]*>)?(?:\(| =|;| \{)')
RECORD = re.compile(r'\([^()]*\)(?=\??[>,)])')
# What Dart and Flutter name in every class, which tells no test from another.
INHERITED = {'build', 'createRenderObject', 'createState', 'dispose', 'hashCode',
             'initState', 'main', 'noSuchMethod', 'toJson', 'toString',
             'updateRenderObject'}
SAID = re.compile(r"'((?:[^'\\$]|\\.){4,})'|\"((?:[^\"\\$]|\\.){4,})\"")
HUNK = re.compile(r'^@@ -\d+(?:,(\d+))? \+\d+(?:,(\d+))? @@(.*)$')


def git(*words):
    """What git prints for [words] in the repository."""
    return subprocess.run(
        ['git', '-C', ROOT, '-c', 'core.quotePath=false', *words],
        check=True, capture_output=True).stdout.decode('utf-8', 'replace')


class Changed:
    """What a change does to one file: its lines gone and new, and the names
    its hunks are headed by."""

    def __init__(self):
        self.gone, self.new, self.heads = [], [], []


def change(since, to=None):
    """Each file that differs from [since] to [to], what's checked out
    unless given, with its [Changed]."""
    files = {}
    file = None
    gone = new = 0
    for line in git('diff', '--no-ext-diff', '--no-renames', '--no-color', '-U0',
                    since, *([to] if to else []), '--').split('\n'):
        if gone or new:
            if line.startswith('-'):
                file.gone.append(line[1:])
                gone -= 1
            elif line.startswith('+'):
                file.new.append(line[1:])
                new -= 1
        elif line.startswith('diff --git '):
            paths = line[len('diff --git a/'):]
            file = files[paths[:(len(paths) - 3) // 2]] = Changed()
        elif hunk := HUNK.match(line):
            gone, new = int(hunk[1] or 1), int(hunk[2] or 1)
            file.heads.append(hunk[3])
    return files


def names(file):
    """The classes and members that [file]'s changed lines declare, and the
    class, or the function outside one, that they stand in, as a test would
    name them."""
    found = {declared(head.strip()) for head in file.heads} - {None}
    for line in file.gone + file.new:
        if not line.lstrip().startswith('//'):
            found.update(filter(None, [declared(line)]))
    plain = set()
    for name in found - INHERITED:
        name = name.lstrip('_')
        if name.endswith('State') and len(name) > 9:
            name = name[:-5]
        if len(name) > 3:
            plain.add(name)
    return plain


def declared(line):
    """The class or member that [line] declares; none for none."""
    if not line.startswith('   ') and (found := CLASS.search(line)):
        return found[1]
    # A record in a type, one in another too, is a word of it.
    for _ in range(2):
        line = RECORD.sub('Record', line)
    found = MEMBER.match(line)
    return found[1] if found else None


def said(lines):
    """The strings [lines] hold, but a comment's."""
    return {one or other
            for line in lines if not line.lstrip().startswith('//')
            for one, other in SAID.findall(line)}


class Repository:
    """The files git knows of that are checked out, their text, and what the
    Dart files take of each other."""

    def __init__(self):
        self.files = [file for file in git('ls-files', '-z').split('\0')
                      if file and os.path.isfile(os.path.join(ROOT, file))]
        self.held = set(self.files)
        self.texts = {}
        self.words = {}
        self.includers = collections.defaultdict(set)
        # Each part's paths (S227), as tool/ci/parts.txt has them.
        self.parts = {
            line.split()[0]: line.split()[1:]
            for line in self.text('tool/ci/parts.txt').split('\n')
            if line.strip() and not line.startswith('#')}

    def text(self, file):
        """[file]'s text; none for one that isn't there or holds none."""
        if file not in self.texts:
            try:
                with open(os.path.join(ROOT, file), encoding='utf-8',
                          errors='replace') as opened:
                    self.texts[file] = opened.read()
            except OSError:
                self.texts[file] = ''
        return self.texts[file]

    def words_of(self, file):
        """The words of [file]'s text that may be a name."""
        if file not in self.words:
            self.words[file] = frozenset(WORD.findall(self.text(file)))
        return self.words[file]

    def imports(self, file):
        """The repository's files that [file] imports, exports or parts."""
        folder = posixpath.dirname(file)
        for uri in IMPORT.findall(self.text(file)):
            scheme, _, rest = uri.partition(':')
            if not rest:
                yield posixpath.normpath(posixpath.join(folder, uri))
            elif scheme == 'package':
                package, _, path = rest.partition('/')
                yield f'{package}/lib/{path}'

    def including(self, file):
        """[file], and for native code in C or C++, those that include it,
        and for a script of native code, the others of it that name it but in
        a comment, by its name, themselves or by another."""
        if not NATIVE.search(file):
            return [file]
        if IN_C.search(file):
            if not self.includers:
                for each in filter(IN_C.search, self.files):
                    for taken in INCLUDE.findall(self.text(each)):
                        self.includers[posixpath.basename(taken)].add(each)
            takers = self.includers.__getitem__
        elif SCRIPT.search(file):
            scripts = [each for each in self.files
                       if NATIVE.search(each) and SCRIPT.search(each)]
            takers = lambda name: {
                each for each in scripts
                if re.search(rf'^(?!\s*#).*(?<![\w.-]){re.escape(name)}\b',
                             self.text(each), re.M)}
        else:
            return [file]
        found = [file]
        for each in found:
            found.extend(sorted(takers(posixpath.basename(each)) - set(found)))
        return found


def held_by(paths, file):
    """Whether [file] is one of [paths]', a part's, as part_paths.dart's
    partHas has it."""
    for path in paths:
        folder, any_depth, ending = path.partition('**/*')
        if any_depth:
            if file.startswith(folder) and file.endswith(ending):
                return True
        elif file == path or file.startswith(path.rstrip('/') + '/'):
            return True
    return False


class Part:
    """A part that runs tests, as its script lists them, and which of them
    the [files] of a change lead to."""

    def __init__(self, name, repository, files):
        self.name = name
        self.repository = repository
        self.files = files
        script = repository.text(f'tool/ci/{name}.sh')
        self.package = re.search(r'^package=(\S+)$', script, re.M)[1]
        self.paths = repository.parts.get(name, [])
        listed = re.search(r'^tests="([^"]*)"$', script, re.M)[1].split()
        here = [file for file in repository.files
                if file.startswith(f'{self.package}/test/') and file.endswith('.dart')]
        its = [file for file in here
               if file.endswith('_test.dart') and
               held_by([f'{self.package}/{each}' for each in listed], file)]
        # Those it may choose: what it runs, and what of its package the lands
        # leave to the night, but no file whose own tag its runs skip.
        away = OTHERS.get(name)
        others = [f'{self.package}/{each}' for each in away or ()]
        self.skipped = self.skips()
        self.tests = {file for file in (its if away is None else here)
                      if file.endswith('_test.dart') and
                      not held_by(others, file) and
                      not self.skipped & self.tags(file)}
        self.support = [file for file in here if not file.endswith('_test.dart')]
        # Who takes each file, of the part's tests and their support files.
        self.takers = collections.defaultdict(set)
        for file in [*self.tests, *self.support]:
            for taken in repository.imports(file):
                self.takers[taken].add(file)
        self.readers = self.reading()

    def skips(self):
        """The tags that the package's dart_test.yaml skips."""
        settings = self.repository.text(f'{self.package}/dart_test.yaml')
        settings = re.sub(r'^\s*#.*\n', '', settings, flags=re.M)
        return set(re.findall(r'^  (\w+):\n    skip:', settings, re.M))

    def tags(self, file):
        """The tags of [file]'s own annotation, which comes before its code."""
        text = re.split(r'^(?:import|export|void main)\b', self.repository.text(file),
                        maxsplit=1, flags=re.M)[0]
        found = re.search(r'^@Tags\(\[(.*?)\]\)', text, re.M | re.S)
        return set(re.findall(r"'(\w+)'", found[1])) if found else set()

    def idle(self, file):
        """Whether what the change does to [file] reaches none of the part's
        tests but those that name it: words, comments, what a person starts,
        the app's native code, a file of test/ that's gone, or one whose own
        tag the part's runs skip."""
        if file.endswith('.md') and not file.endswith('SKILL.md'):
            return True
        if '/integration_test/' in file or '/tool/probes/' in file:
            return True
        if NATIVE.search(file):
            return True
        if '/test/' in file and file not in self.repository.held:
            return True
        if file.endswith('_test.dart') and self.tags(file) & self.skipped:
            return True
        changed = self.files[file]
        return file.endswith('.dart') and all(
            not line.strip() or line.lstrip().startswith('//')
            for line in changed.gone + changed.new)

    def reaching(self, file):
        """The tests that import [file], or a support file that does."""
        seen, queue = set(), [file]
        while queue:
            for each in self.takers.get(queue.pop(), ()):
                if each not in seen:
                    seen.add(each)
                    if each not in self.tests:
                        queue.append(each)
        return seen & self.tests

    def reading(self):
        """The tests that open each of the change's files by its path, or list
        a folder that holds it, themselves or by a support file."""
        found = collections.defaultdict(set)
        opened = {file: [path for each in self.repository.including(file)
                         for path in paths_of(each)]
                  for file in self.files}
        for reader in [*self.tests, *self.support]:
            text = self.repository.text(reader)
            folders = {posixpath.normpath(
                posixpath.join('' if above else self.package, path))
                for above, path in LISTS.findall(text)}
            its = {reader} if reader in self.tests else None
            for file in self.files:
                if any(file.startswith(folder + '/') for folder in folders) or any(
                        path in text for path in opened[file]):
                    its = its or self.reaching(reader)
                    found[file] |= its
        return found

    def naming(self, name):
        """The tests that hold [name], when they're RARE at most."""
        found = {test for test in self.tests if name in self.repository.words_of(test)}
        return found if len(found) <= RARE else set()

    def holding(self, words):
        """The tests that hold [words], when they're MANY at most."""
        found = {test for test in self.tests if words in self.repository.text(test)}
        return found if len(found) <= MANY else set()

    def near(self, file):
        """The tests that [file] leads to: each way to some, as why, and
        which."""
        changed = self.files[file]
        ways = [('changed', {file} & self.tests)]
        code = '/lib/' in file and file.endswith(('.dart', '.spy.yaml'))
        stem = posixpath.basename(file).split('.')[0]
        if code and len(stem) > 3:
            ways.append((f'named for {file}', {
                test for test in self.tests
                if f'_{stem}_' in f'_{posixpath.basename(test)}'}))
        if file.endswith('.dart') and file not in self.tests:
            for name in sorted(names(changed)):
                ways.append((f'names {name}, of {file}', self.naming(name)))
        if code and file.endswith('.dart'):
            for words in sorted(said(changed.gone) - said(changed.new)):
                if re.search('[A-Za-z]{3}', words) and not words.endswith('.dart'):
                    ways.append((f'holds "{words}", taken out of {file}',
                                 self.holding(words)))
        ways.append((f'opens {file}', self.readers.get(file, set())))
        for found in (self.takers.get(file, set()) & self.tests, self.reaching(file)):
            if len(found) <= MANY:
                ways.append((f'imports {file}', found))
        folder = re.match(r'(ruddr_\w+)/lib/src/([^/]+)/', file)
        if folder and f'{folder[1]}/test/{folder[2]}/' not in WIDE:
            its = f'{folder[1]}/test/{folder[2]}/'
            ways.append((f"in {file}'s folder", {
                test for test in self.tests if test.startswith(its)}))
        return [(why, found) for why, found in ways if found]


def paths_of(file):
    """What a test that opens [file] holds of its path: all of it from the
    repository's root; for Dart's, which tests import, and name in words, a
    File of it from its package's; for any other, its name alone."""
    if file.endswith('.dart'):
        inside = file.partition('/')[2]
        return [file, f"File('{inside}'", f'.path}}/{inside}']
    return [posixpath.basename(file)]


def nameless(file):
    """Why no name leads from [file] to its tests; none where one may."""
    if NATIVE.search(file):
        return None
    for of, what in NAMELESS:
        if of.search(file):
            return f'{file} is {what}'
    return None


def choice(parts, name):
    """What the change has near it of part [name]'s, of [parts]: (None, each
    test, with why), or (why it's whole, none); (None, none) for a change that
    touches none of the part's paths."""
    part = parts[name]
    mine = [file for file in part.files if held_by(part.paths, file)]
    if not mine:
        return None, {}
    if name in QUICK:
        return QUICK[name], {}
    for file in mine:
        if why := nameless(file):
            return why, {}
    found = {}
    for file in part.files:
        ways = part.near(file)
        for why, tests in ways:
            for test in tests:
                found.setdefault(test, why)
        if ways or file not in mine or part.idle(file):
            continue
        if not any(held_by(parts[other].paths, file) and parts[other].near(file)
                   for other in parts if other != name):
            return f'no test is near {file}', {}
    always = {f'{part.package}/{test}': f'always, for {why}'
              for test, why in ALWAYS.get(name, {}).items()}
    for test, why in always.items():
        if test in part.tests:
            found.setdefault(test, why)
    return None, found


class Parts(dict):
    """The parts that run tests, by their names, each read once it's asked
    for."""

    def __init__(self, repository, files):
        self.repository = repository
        self.files = files
        super().__init__({
            name: None for name in repository.parts
            if re.search('^tests="', repository.text(f'tool/ci/{name}.sh'), re.M)})

    def __getitem__(self, name):
        if self.get(name) is None:
            self[name] = Part(name, self.repository, self.files)
        return self.get(name)


def main(arguments):
    if len(arguments) not in (1, 2):
        sys.exit(__doc__.split('\n\n')[1])
    parts = Parts(Repository(), change(*arguments))
    for name in parts:
        whole, near = choice(parts, name)
        for row in [('whole', whole)] if whole else sorted(near.items()):
            print(name, *row, sep='\t')


if __name__ == '__main__':
    main(sys.argv[1:])
