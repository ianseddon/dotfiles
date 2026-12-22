function pi --wraps pi --description 'pi with local agent credentials'
    with-agent-secrets pi $argv
end
