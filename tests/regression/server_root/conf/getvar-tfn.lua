-- Test Lua Script matching if transformed variables keep what follows a NUL byte
-- (transformations given both as a string and as a table)
function main()
    if m.getvar("ARGS.x", "lowercase") ~= "first\0second" then
        return nil;
    end

    if m.getvar("ARGS.x", { "lowercase" }) ~= "first\0second" then
        return nil;
    end

    if m.getvars("ARGS", "lowercase")[1].value ~= "first\0second" then
        return nil;
    end

    if m.getvars("ARGS", { "lowercase" })[1].value ~= "first\0second" then
        return nil;
    end

    return "Lua script matched.";
end
