_default:
    @{{ quote(just_executable()) }} --list --justfile {{ quote(justfile()) }}

# Link this checkout into ~/.emacs.d; on any conflict, report and change nothing
setup:
    #!/bin/sh
    set -eu
    repo={{ quote(justfile_directory()) }}
    home={{ quote(home_directory()) }}
    dir=$home/.emacs.d
    conflicts=0

    # The link layout: call $1 with each NAME under $dir and its TARGET.
    links() {
      "$1" early-init.el init/src/early-init.el
      "$1" init.el init/src/init.el
      "$1" user-lisp init/src/user-lisp
    }

    absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }

    links_to() { [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; }

    conflict() {
      printf 'conflict: %s: %s\n' "$1" "$2" >&2
      conflicts=1
    }

    check() {
      if ! absent "$dir/$1" && ! links_to "$dir/$1" "$2"; then
        conflict "$dir/$1" "must be absent or a symlink to $2"
      fi
    }

    apply() {
      if absent "$dir/$1"; then
        ln -s "$2" "$dir/$1"
        printf '%s -> %s\n' "$dir/$1" "$2"
      fi
    }

    # Emacs loads ~/.emacs, with any load suffix, in preference to
    # ~/.emacs.d/init.el.
    for suffix in '' .gz .so .elc .elc.gz .el .el.gz; do
      if ! absent "$home/.emacs$suffix"; then
        conflict "$home/.emacs$suffix" "must not exist, as Emacs would load it instead of $dir/init.el"
      fi
    done

    if ! absent "$dir" && [ ! -d "$dir" ]; then
      conflict "$dir" "must be a directory"
    fi

    if ! absent "$dir/init" && ! [ "$dir/init" -ef "$repo" ]; then
      conflict "$dir/init" "must be absent, $repo or a symlink to it"
    fi

    links check
    if [ "$conflicts" -ne 0 ]; then
      exit 1
    fi

    mkdir -p "$dir"
    apply init "$repo"
    links apply
