function agent-secrets --description 'Read local agent credentials as KEY=VALUE lines'
    set -l dir ~/.config/agent-secrets
    if not test -e $dir/agents.enc.json; and not test -e $dir/key.txt
        echo 'agent-secrets: no local credentials configured' >&2
        return 2
    end
    set -l lines (SOPS_AGE_KEY_FILE=$dir/key.txt sops decrypt $dir/agents.enc.json | jq -er '
        if type == "object" and length > 0 and
            all(to_entries[]; (.key | (contains("\n") | not) and test("^[A-Za-z_][A-Za-z0-9_]*$")) and
                (.value | type == "string" and length > 0 and (test("[\\r\\n\\u0000]") | not)))
        then to_entries[] | "\(.key)=\(.value)"
        else error("invalid agent credentials") end')
    or return 1
    printf '%s\n' $lines
end
