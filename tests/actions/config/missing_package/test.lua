-- https://github.com/xmake-io/xmake/issues/7970
function test_missing_package(t)
    local output = os.tmpfile()
    local globaldir = os.tmpfile()
    local status = os.execv(os.programfile(), {"f", "-c"}, {
        try = true, stdout = output, envs = {XMAKE_GLOBALDIR = globaldir, XMAKE_COLORTERM = "nocolor"}})
    local log = io.readfile(output)
    os.tryrm(output)
    os.tryrm(globaldir)
    t:require(status ~= 0)
    t:require(log:find("-> april-asr", 1, true))
end
