/// The user's login shell, as every launch goes through it (S267;
/// platform.md, What every machine needs): an agent's, a land's, and each
/// read the server runs the way a launch runs it. bash, zsh and fish each go
/// in their own form, as an interactive login shell, so that what the
/// user's profile puts on PATH is there (D12: hc's PATH lacks
/// `~/.local/bin`); any other shell, or none known, through `/bin/bash`
/// ([bash]), as every launch went before.
final class LoginShell {
  const LoginShell._(this.path, {required this.fish, required this.search});

  /// The form launches take of the login shell at [path], as the machine
  /// found it (ThisMachine.shell): bash's, zsh's and fish's by their names,
  /// [bash] for any other, and for none.
  factory LoginShell.of(String? path) => switch (path?.split('/').last) {
    'fish' => LoginShell._(path!, fish: true, search: 'command -s'),
    'zsh' => LoginShell._(path!, fish: false, search: _zshSearch),
    'bash' => LoginShell._(path!, fish: false, search: 'type -P'),
    _ => bash,
  };

  /// `/bin/bash`, for a shell of no form here, or none known.
  static const bash = LoginShell._('/bin/bash', fish: false, search: 'type -P');

  /// Its full path.
  final String path;

  /// Whether it's fish, whose command line's arguments are `$argv`, where
  /// bash's and zsh's are `$0` and `"$@"`.
  final bool fish;

  /// Its search of PATH alone for a program by its name, which finds no
  /// alias, function or builtin of the profile's: bash's `type -P`, zsh's
  /// `whence -p`, fish's `command -s`. An interactive shell's `command -v`
  /// finds an alias too, which an agent's own programs never see.
  final String search;

  /// What runs a program through it, the program and its arguments after
  /// it: `exec` makes the program the terminal's, in the shell's place, and
  /// `"$0" "$@"`, fish's `$argv`, passes its arguments without quoting them
  /// again.
  List<String> get exec => [path, _flags, _exec];

  /// The shell itself, as a terminal of yours runs it (S378;
  /// ChatTerminals): a login shell, so that what your profile sets is
  /// there, and interactive, as hc gives it a terminal.
  List<String> get interactive => [path, '-l'];

  /// [exec], with [first] run before the program: a line bash, zsh and
  /// fish read alike.
  List<String> after(String first) => [path, _flags, '$first; $_exec'];

  /// [exec], with the folder [variable] names first on PATH once the
  /// profile has run (S580): its programs shadow yours of their names, as a
  /// sign-in's browser does `xdg-open` and `open` (SignIns.signInOwn).
  /// Each variable of [setting] then takes the value of the one it maps
  /// to, over what the profile set, as `BROWSER` the sign-in's where a
  /// profile exports its own; and each program of [reached] is found as
  /// [reaching] finds it.
  List<String> withFirst(
    String variable, {
    Map<String, String> setting = const {},
    Map<String, String> reached = const {},
  }) => [
    path,
    _flags,
    [
      if (fish)
        'set -gx PATH \$$variable \$PATH'
      else
        'PATH="\$$variable:\$PATH"; export PATH',
      for (final MapEntry(key: name, value: from) in setting.entries)
        if (fish) 'set -gx $name \$$from' else '$name="\$$from"; export $name',
      ..._reach(reached),
      _exec,
    ].join('; '),
  ];

  /// [exec], with each program of [reached] found by its name, by the
  /// variable it maps to, which names its full path: after the profile has
  /// run, the program's folder goes at PATH's end when PATH holds no
  /// program of that name ([search]), an alias or a function of the
  /// profile's aside, and never at its front, where it would shadow the
  /// user's own programs. With none, it's [exec].
  List<String> reaching(Map<String, String> reached) => [
    path,
    _flags,
    [..._reach(reached), _exec].join('; '),
  ];

  /// What runs a launch on another subscription through it (S203): its
  /// first argument names the file that holds the token, read into
  /// [variable] and removed, and the rest is the program, with [reached]
  /// as [reaching] has them. A file gone or empty ends it before the
  /// program starts, with 78, so it never runs on the stored login in its
  /// subscription's place. `command` keeps an alias of the profile's, as
  /// an `rm -i`, from running in place of `cat` and `rm`.
  List<String> credential(
    String variable, {
    Map<String, String> reached = const {},
  }) => [
    path,
    _flags,
    [
      if (fish) ...[
        'set -gx $variable (command cat -- \$argv[1])',
        'test -n "\$$variable"; or exit 78',
        'command rm -f -- \$argv[1]',
      ] else ...[
        '$variable=\$(command cat -- "\$0") && [ -n "\$$variable" ] || exit 78',
        'command rm -f -- "\$0"',
        'export $variable',
      ],
      ..._reach(reached),
      if (fish) r'exec $argv[2..-1]' else r'exec "$@"',
    ].join('; '),
  ];

  /// What runs a program on a subscription that is a login of its own
  /// through it (S572; AgentProgram.loginEnvironment): each variable of
  /// [kept], which its environment names, is set again once the profile
  /// has run, from its copy there ([keptEnvironment]), since a profile may
  /// set it itself, as one that exports `CODEX_HOME="$HOME/.codex"` does,
  /// and the program would run on its stored login in that subscription's
  /// place; then the program, with [reached] as [reaching] has them. A
  /// copy gone or empty ends it before the program starts, with 78, as
  /// [credential]'s file does. Each copy is unset once it's taken.
  ///
  /// Throws [ArgumentError] for a name no shell takes as a variable's.
  List<String> keeping(
    Iterable<String> kept, {
    Map<String, String> reached = const {},
  }) => [
    path,
    _flags,
    [
      for (final name in kept) ...[
        if (!_variableName.hasMatch(name))
          throw ArgumentError.value(name, 'kept', 'no variable\'s name'),
        if (fish) ...[
          'test -n "\$$keptPrefix$name"; or exit 78',
          'set -gx $name \$$keptPrefix$name',
          'set -e $keptPrefix$name',
        ] else ...[
          '[ -n "\$$keptPrefix$name" ] || exit 78',
          'export $name="\$$keptPrefix$name"',
          'unset $keptPrefix$name',
        ],
      ],
      ..._reach(reached),
      _exec,
    ].join('; '),
  ];

  /// What a run through [keeping] is given in its environment for
  /// [variables]: each by its own name, and its copy, by its name after
  /// [keptPrefix], which [keeping] sets it again from.
  static Map<String, String> keptEnvironment(Map<String, String> variables) => {
    ...variables,
    for (final MapEntry(:key, :value) in variables.entries)
      '$keptPrefix$key': value,
  };

  /// What a kept variable's copy is named by, before its own name.
  static const keptPrefix = 'RUDDR_KEEP_';

  /// A variable's name, as every shell here takes one.
  static final _variableName = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  /// The files and folders its profile is read from as an interactive login
  /// shell, and those the system adds its PATH's folders in (S864), whether
  /// they're there or not: zsh's in `ZDOTDIR`, and fish's in its
  /// configuration's folder, its own variables' file, which
  /// `fish_add_path` writes, among them. [environment] is the server's; the
  /// home is [home], and the system's own folders are under [root].
  List<String> profileIn(
    Map<String, String> environment, {
    required String? home,
    String root = '',
  }) {
    final config =
        environment['XDG_CONFIG_HOME'] ??
        (home == null ? null : '$home/.config');
    final zsh = environment['ZDOTDIR'] ?? home;
    return [
      if (fish) ...[
        if (config != null)
          for (final name in const [
            'config.fish',
            'conf.d',
            'fish_variables',
          ])
            '$config/fish/$name',
        for (final name in const ['config.fish', 'conf.d'])
          '$root/etc/fish/$name',
      ] else if (search == _zshSearch) ...[
        if (zsh != null)
          for (final name in const [
            '.zshenv',
            '.zprofile',
            '.zshrc',
            '.zlogin',
          ])
            '$zsh/$name',
        for (final folder in const ['etc', 'etc/zsh'])
          for (final name in const ['zshenv', 'zprofile', 'zshrc'])
            '$root/$folder/$name',
      ] else ...[
        if (home != null)
          for (final name in const [
            '.bash_profile',
            '.bash_login',
            '.profile',
            '.bashrc',
          ])
            '$home/$name',
        '$root/etc/bash.bashrc',
      ],
      for (final name in const ['profile', 'profile.d', 'paths', 'paths.d'])
        '$root/etc/$name',
    ];
  }

  static const _zshSearch = 'whence -p';

  /// Interactive and login.
  static const _flags = '-lic';

  String get _exec => fish ? r'exec $argv' : r'exec "$0" "$@"';

  /// The lines that put each program of [reached] on PATH where it isn't,
  /// as [reaching] says.
  List<String> _reach(Map<String, String> reached) => [
    for (final MapEntry(key: program, value: variable) in reached.entries)
      if (fish)
        '$search $program >/dev/null 2>&1; or set -gx PATH \$PATH '
            "(string replace -r '/[^/]*\$' '' -- \$$variable)"
      else
        '$search $program >/dev/null 2>&1 || PATH=\$PATH:\${$variable%/*}',
    if (reached.isNotEmpty && !fish) 'export PATH',
  ];
}
