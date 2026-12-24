# fcb-rg-completion.bash — Bash completion for the fcb-rg CLI.
_fcb_rg_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]}
    COMPREPLY=()
    if [[ $cur == -* ]]; then
        COMPREPLY=($(compgen -W '-p --pattern --path --glob --type --fixed --word --case --hidden --no-ignore --follow --multiline --format --one-per-file --all-matches --no-color --no-preview --help' -- "$cur"))
    fi
}
complete -F _fcb_rg_complete fcb-rg
