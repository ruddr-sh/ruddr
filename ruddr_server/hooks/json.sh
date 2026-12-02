# Sourced by Ruddr's hooks (S268; platform.md, What every machine needs): a
# field of the JSON a hook reads, with what POSIX sh has, as neither jq nor
# GNU's date is on every machine: macOS has neither. A hook reads here only
# what it needs before it hands its input on whole, which the server parses.

# The string field $2 of the JSON $1, as the JSON writes it, its escapes
# kept, so it goes into other JSON as it is: its last one, with room around
# its colon. Fails when $1 holds no such field. A key's dots are its own,
# never any character. A string's own quotes are escaped, so a field named
# inside a string is never found.
field() {
  case $1 in *"\"$2\""*) ;; *) return 1 ;; esac
  _key=$2 _pattern=
  while :; do
    case $_key in
      *.*) _pattern="$_pattern${_key%%.*}\\." _key=${_key#*.} ;;
      *) _pattern=$_pattern$_key; break ;;
    esac
  done
  _value=$(printf '%s\n' "$1" |
    sed -nE "s/.*\"$_pattern\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\".*/=\\1/p" |
    tail -n 1)
  case $_value in =*) printf '%s\n' "${_value#=}" ;; *) return 1 ;; esac
}
