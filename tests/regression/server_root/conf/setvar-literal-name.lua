-- m.setvar() names are not setvar syntax: no "!" unset, no NUL cut
function main()
    m.setvar("!tx.flag", "x")
    m.setvar("tx.nul\0name", "x")
    return nil
end
