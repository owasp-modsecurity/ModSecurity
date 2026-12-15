-- m.getvar() and m.getvars() with t:cmdLine on a value with a NUL byte:
-- the transformation must see the whole value (the NUL is kept).
function main()
    local expected = "localhost\0 cat/etc/passwd";
    local v = m.getvar("ARGS.host", "cmdLine");
    m.log(4, "m.getvar() cmdLine length: " .. tostring(v and #v));
    local vars = m.getvars("ARGS", {"cmdLine"});
    local mv = vars[1] and vars[1].value;
    m.log(4, "m.getvars() cmdLine length: " .. tostring(mv and #mv));
    if v == expected and mv == expected then
        return "Lua getvar cmdLine saw the whole value.";
    end
    return nil;
end
