# The server the looks' packages carry, built in the runner's own WSL, which
# package_look.sh and first_look.sh read into their own: only Linux builds
# it. $windows is this folder.
export WSL_UTF8=1
distro=Ubuntu-24.04

# A command in the runner's WSL, as $1, from this folder.
in_wsl() {
  local user=$1
  shift
  MSYS_NO_PATHCONV=1 wsl.exe -d "$distro" -u "$user" \
    --cd "$(cygpath -w "$windows")" --exec "$@"
}

# Gives the runner's WSL an Ubuntu with systemd, and builds the server's
# bundle there into the folder $1.
build_server() {
  # WSL opens a window of its own, its welcome, over the app's as its first
  # distribution goes in, unless this mark of its says you've seen it.
  MSYS_NO_PATHCONV=1 reg.exe add \
    'HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss' \
    /v OOBEComplete /t REG_DWORD /d 1 /f
  MSYS_NO_PATHCONV=1 wsl.exe --install "$distro" --no-launch --web-download
  in_wsl root bash package/look_wsl.sh prepare
  # The next start has its systemd.
  wsl.exe --terminate "$distro"
  in_wsl you bash package/look_wsl.sh stage "$(cygpath -m "$1")"
}

# Builds it into the folder $1 of the commit checked out since.
build_server_again() {
  in_wsl you bash package/look_wsl.sh stage "$(cygpath -m "$1")"
}

# Has the app carry the server built in the folder $1.
carry_server() {
  local app
  app=$(dirname "$windows")
  rm -rf "$app/server"
  cp -R "$1" "$app/server"
}
