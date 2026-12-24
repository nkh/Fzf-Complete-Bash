# Shared helpers for the classic Go integration tests.
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
FCB=${FCB:-$ROOT/bin/fcb}
export PATH="$HERE:$PATH"
export FCB_BIN="$FCB"
PASS=0
FAIL=0

ok() {
    PASS=$((PASS + 1))
    echo "  PASS  $1"
}

bad() {
    FAIL=$((FAIL + 1))
    echo "  FAIL  $1"
    [[ -n ${2:-} ]] && echo "        $2"
}

assert_eq() {
    local name=$1 expected=$2 actual=$3
    if [[ $expected == "$actual" ]]; then
        ok "$name"
    else
        bad "$name" "expected=[$expected] actual=[$actual]"
    fi
}

assert_contains() {
    local name=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        ok "$name"
    else
        bad "$name" "missing=[$needle] in=[$haystack]"
    fi
}

assert_not_contains() {
    local name=$1 needle=$2 haystack=$3
    if [[ $haystack != *"$needle"* ]]; then
        ok "$name"
    else
        bad "$name" "unexpected=[$needle] in=[$haystack]"
    fi
}

finish() {
    echo "$PASS $FAIL"
    [[ $FAIL -eq 0 ]]
}

cleanup_paths() {
    [[ -n ${HOME:-} && ${HOME} == /tmp/* ]] && rm -rf -- "$HOME" 2>/dev/null || true
    [[ -n ${WORK:-} && ${WORK} == /tmp/* ]] && rm -rf -- "$WORK" 2>/dev/null || true
    [[ -n ${LOG:-} && ${LOG} == /tmp/* ]] && rm -rf -- "$LOG" 2>/dev/null || true
}

# Create a fresh HOME, work directory and fixture files; log args go to $LOG.
setup_base() {
    local v
    while IFS= read -r v; do
        [[ -n $v ]] && unset "$v"
    done < <(compgen -e | grep '^FCB_' | grep -v '^FCB_BIN$' || true)
    export HOME XDG_DATA_HOME XDG_CONFIG_HOME
    HOME=$(mktemp -d)
    XDG_DATA_HOME="$HOME/.local/share"
    XDG_CONFIG_HOME="$HOME/.config"
    WORK=$(mktemp -d)
    LOG=$(mktemp -d)
    export FCB_CONFIG=/dev/null
    export FCB_COLOR=0
    export FAKE_FZF_LOG="$LOG"
    export FAKE_FZF_MODE=first
    export TEST_WORK="$WORK"
    export TEST_FCB="$FCB"
    cd "$WORK" || exit 1

    mkdir -p sub/deep .hidden_dir .git node_modules ignored_dir keep web/node_modules web/dist
    printf 'alpha\n' > a.txt
    printf 'beta\n' > b.txt
    printf 'my content\n' > 'my file'
    printf 'log\n' > b.log
    printf 'secret\n' > secret.log
    printf 'neg\n' > neg.log
    printf 'hidden\n' > .hidden
    printf 'git\n' > .git/config
    printf 'junk\n' > node_modules/x.js
    printf 'c content\n' > sub/c.txt
    printf 'deep content\n' > sub/deep/d.txt
    printf 'ignored\n' > ignored_dir/z
    printf 'keep\n' > keep/k.txt
    printf 'app\n' > web/app.js
    printf 'min\n' > web/a.min.js
    printf 'nm\n' > web/node_modules/y.js
    printf 'dist\n' > web/dist/z.js
    printf 'pyc\n' > x.pyc
    printf '\0\1\2binary\n' > bin.dat
    touch -d '2020-01-01 00:00:00' a.txt
    touch -d '2021-01-01 00:00:00' b.txt
    touch -d '2022-01-01 00:00:00' 'my file'
    touch -d '2019-01-01 00:00:00' bin.dat
    touch -d '2023-01-01 00:00:00' sub
}

# Run a hook session through fake fzf. $1 = script path, remaining args are
# extra env assignments for fcb. Collects PASS/FAIL lines from $LOG/checks.
run_hook_session() {
    local script=$1
    shift
    LOG=$(mktemp -d)
    export FAKE_FZF_LOG="$LOG"
    export FAKE_FZF_MODE=script
    export FAKE_FZF_SCRIPT="$script"
    local rc out
    out=$(env FCB_CONFIG=/dev/null FCB_COLOR=0 "$@" "$FCB" "$WORK" 2>"$LOG/stderr")
    rc=$?
    if [[ $rc -ne 0 ]]; then
        bad "hook session exit" "rc=$rc stderr=$(cat "$LOG/stderr")"
    else
        ok "hook session exit"
    fi
    if [[ -f $LOG/checks ]]; then
        local line
        while IFS= read -r line; do
            case $line in
                "PASS "*) PASS=$((PASS + 1)); echo "  PASS  ${line#PASS }" ;;
                "FAIL "*) FAIL=$((FAIL + 1)); echo "  FAIL  ${line#FAIL }" ;;
            esac
        done < "$LOG/checks"
    fi
}
