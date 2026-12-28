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
    _profile(tmpdir, "perf:tag", path.relative(report, tmpdir))
    t:require(os.isfile(report))
    t:require(io.readfile(report):find(", profile-file-test", 1, true))

    -- A second run should replace the report at the same path.
    local output = _profile(tmpdir, "perf:call", report)
    t:require(output:find("build profile.log", 1, true))
    t:require_not(io.readfile(report):find(", profile-file-test", 1, true))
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

function test_cleaner_preserves_build_profile(t)
    local tmpdir = os.tmpfile()
    os.mkdir(tmpdir)
    local report = path.join(tmpdir, "build.log")
    _profile(tmpdir, "perf:tag", report)
    local before = io.readfile(report)
    t:require(before:find("profile-file-test", 1, true))

    -- Run the detached helper last so the test does not depend on scheduling.
    local cleaner = path.join(os.programdir(), "actions", "build", "cleaner.lua")
    os.iorunv(os.programfile(), {"lua", cleaner}, {curdir = tmpdir, envs = {
        XMAKE_PROFILE = "perf:tag",
        XMAKE_PROFILE_FILE = report,
        XMAKE_TMPDIR = tmpdir,
        XMAKE_CONFIGDIR = path.join(tmpdir, "config"),
        XMAKE_PKG_CACHEDIR = path.join(tmpdir, "packages")
    }})
    t:are_equal(io.readfile(report), before)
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
