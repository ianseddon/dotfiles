function agent-secret --description 'Read one local agent credential'
    test (count $argv) -eq 1; and string match -qr '^[A-Za-z_][A-Za-z0-9_]*\z' -- "$argv[1]"; or return 1
    set -l secrets (agent-secrets); or return
    string replace -rf "^$argv[1]=" '' -- $secrets
end
