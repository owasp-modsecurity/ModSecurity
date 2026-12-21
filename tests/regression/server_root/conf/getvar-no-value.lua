-- m.getvar() returns exactly one result, nil, for a variable with no value
function main()
    m.log(4, "m.getvar() of an absent header: "
        .. select("#", m.getvar("REQUEST_HEADERS.X-Api-Version")) .. " result(s).");
    m.log(4, "m.getvar() of an unknown variable: "
        .. select("#", m.getvar("NO_SUCH_VARIABLE")) .. " result(s).");

    local version = tonumber(m.getvar("REQUEST_HEADERS.X-Api-Version")) or 0;
    if version < 2 then
        return "API version too old.";
    end
    return nil;
end
