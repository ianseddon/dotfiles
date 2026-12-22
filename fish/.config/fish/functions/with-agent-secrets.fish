function with-agent-secrets --description 'Run a command with local agent credentials'
    set -l secrets (agent-secrets)
    switch $status
        case 0
            for line in $secrets
                set -l pair (string split -m1 = -- "$line")
                set -fx $pair[1] "$pair[2]"
            end
        case 2
            echo "with-agent-secrets: starting without secrets" >&2
        case '*'
            return 1
    end
    command $argv
end
