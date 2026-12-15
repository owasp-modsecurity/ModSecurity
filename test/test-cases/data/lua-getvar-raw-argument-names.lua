function main()
    local expected = {
        {"ARGS_NAMES_RAW.query%6b", "query%6B"},
        {"ARGS_GET_NAMES_RAW.query%6b", "query%6B"},
        {"ARGS_POST_NAMES_RAW.form%6b", "form%6B"},
    }

    for _, lookup in ipairs(expected) do
        if m.getvar(lookup[1]) ~= lookup[2] then
            return nil
        end
    end

    local missing = {
        "ARGS_NAMES_RAW.missing",
        "ARGS_GET_NAMES_RAW.form%6b",
        "ARGS_POST_NAMES_RAW.query%6b",
    }

    for _, name in ipairs(missing) do
        if m.getvar(name) ~= nil then
            return nil
        end
    end

    return "RAW argument names resolved by key"
end
