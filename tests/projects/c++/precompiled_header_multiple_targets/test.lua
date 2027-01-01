function main(t)
    t:build()

    -- the precompiled headers are up to date now, whatever their extensions are
    local outdata = os.iorunv("xmake", {"-D"})
    t:require_not(outdata:find("compiling", 1, true))
end
