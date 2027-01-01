function _profile(curdir, mode, outfile)
    local script = [[
        import("core.base.profiler")
        profiler.enter("profile-file-test")
        profiler.leave("profile-file-test")
        os.cd(os.tmpdir())
    ]]
    return os.iorunv(os.programfile(), {"lua", "-c", script}, {curdir = curdir, envs = {
        XMAKE_PROFILE = mode,
        XMAKE_PROFILE_FILE = outfile,
        XMAKE_TMPDIR = curdir
    }})
end

function test_profile_file(t)
    local tmpdir = os.tmpfile()
    os.mkdir(tmpdir)
    local report = path.join(tmpdir, "reports", "build profile.log")
    _profile(tmpdir, "perf:tag", report)
    t:require(os.isfile(report))
    t:require(io.readfile(report):find(", profile-file-test", 1, true))

    -- A second run should replace the report at the same path.
    local output = _profile(tmpdir, "perf:call", report)
    t:require(output:find(report, 1, true))
    t:require_not(io.readfile(report):find(", profile-file-test", 1, true))
    os.tryrm(tmpdir)
end

function test_relative_profile_file(t)
    local tmpdir = os.tmpfile()
    os.mkdir(tmpdir)
    for _, mode in ipairs({"perf:tag", "perf:call"}) do
        local output = _profile(tmpdir, mode, "relative.log")
        t:require(output:find("XMAKE_PROFILE_FILE must be an absolute path", 1, true))
        t:require_not(output:find("full log written", 1, true))
        t:are_equal(#os.files(path.join(tmpdir, "**", "*.log")), 0)
    end
    os.tryrm(tmpdir)
end

function test_profile_file_error(t)
    local tmpdir = os.tmpfile()
    os.mkdir(tmpdir)
    -- A directory is not a valid report file. Profiling must not fail the command.
    local output = _profile(tmpdir, "perf:tag", tmpdir)
    t:require(output:find("cannot open file", 1, true))
    t:require_not(output:find("full log written", 1, true))
    os.tryrm(tmpdir)
end

function test_cleaner_disables_profiling(t)
    local tmpdir = os.tmpfile()
    os.mkdir(tmpdir)
    local report = path.join(tmpdir, "build.log")
    local script = [[
        import("actions.build.cleaner", {rootdir = os.programdir()})
        local execv = os.execv
        local ran = false
        -- Wait for the cleaner so we can check its output before the parent exits.
        os.execv = function (program, argv, opt)
            opt.detach = false
            execv(program, argv, opt)
            ran = true
        end
        cleaner.cleanup()
        assert(ran)
        assert(not os.isfile(os.getenv("XMAKE_PROFILE_FILE")))
    ]]
    os.iorunv(os.programfile(), {"lua", "-c", script}, {curdir = tmpdir, envs = {
        XMAKE_PROFILE = "perf:tag",
        XMAKE_PROFILE_FILE = report,
        XMAKE_TMPDIR = tmpdir,
        XMAKE_CONFIGDIR = path.join(tmpdir, "config"),
        XMAKE_PKG_CACHEDIR = path.join(tmpdir, "packages")
    }})
    t:require(os.isfile(report))
    t:are_equal(#os.files(path.join(tmpdir, "**", "perf-*.log")), 0)
    os.tryrm(tmpdir)
end

function test_default_profile_file(t)
    local tmpdir = os.tmpfile()
    os.mkdir(tmpdir)
    _profile(tmpdir, "perf:tag", "")
    local reports = os.files(path.join(tmpdir, "**", "perf-tag-*.log"))
    t:are_equal(#reports, 1)
    t:require(io.readfile(reports[1]):find("profile-file-test", 1, true))
    os.tryrm(tmpdir)
end
