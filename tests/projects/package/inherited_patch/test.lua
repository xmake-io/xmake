function main(t)
    -- Resolve the recipe path even if a previous run cached the patch.
    os.vrunv(os.programfile(), {"lua", "-P", ".", "check.lua"}, {
        envs = {XMAKE_TMPDIR = os.tmpfile() .. "-patches"}
    })
end
