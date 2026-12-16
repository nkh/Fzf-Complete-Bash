#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p subdir
echo x > file.txt

abs_file=$WORKDIR/file.txt
abs_dir=$WORKDIR/subdir

echo "== format_insert file / dir =="
cd "$WORKDIR"
out=$(_fzf_complete_format_insert "$abs_file")
assert_eq "file relative" "file.txt" "$out"
out=$(_fzf_complete_format_insert "$abs_dir")
assert_eq "dir relative with slash" "subdir/" "$out"

echo "== format_insert outside cwd stays absolute =="
out=$(_fzf_complete_format_insert /etc/passwd)
assert_eq "outside cwd" "/etc/passwd" "$out"

echo "== INSERT_FULL_PATH =="
FZF_COMPLETE_INSERT_FULL_PATH=1
out=$(_fzf_complete_format_insert "$abs_dir")
assert_eq "full path dir keeps slash" "${abs_dir}/" "$out"
unset FZF_COMPLETE_INSERT_FULL_PATH

echo "== multi-select spacing =="
# Simulate the widget join rules
replacement=""
first=1
while IFS= read -r path || [[ -n $path ]]; do
    [[ -n $path ]] || continue
    fmt=$(_fzf_complete_format_insert "$path")
    quoted=$(printf '%q' "$fmt")
    if (( first )); then replacement=$quoted; first=0; else replacement+=" $quoted"; fi
    if [[ ! -d ${path%/} ]]; then replacement+=" "; fi
done <<< "$(printf '%s\n' "$abs_dir" "$abs_file")"
assert_eq "dir then file spacing" "subdir/ file.txt " "$replacement"

replacement=""
first=1
while IFS= read -r path || [[ -n $path ]]; do
    [[ -n $path ]] || continue
    fmt=$(_fzf_complete_format_insert "$path")
    quoted=$(printf '%q' "$fmt")
    if (( first )); then replacement=$quoted; first=0; else replacement+=" $quoted"; fi
    if [[ ! -d ${path%/} ]]; then replacement+=" "; fi
done <<< "$(printf '%s\n' "$abs_dir")"
assert_eq "dir alone no trailing space" "subdir/" "$replacement"

echo "$PASS $FAIL"
