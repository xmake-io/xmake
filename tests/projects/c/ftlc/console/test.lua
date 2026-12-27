import("lib.detect.find_tool")

function _copy_project(workdir)
    for _, relpath in ipairs({"xmake.lua", "src/main.c", "src/util.c", "src/greeter.cpp",
                              "inc/config.h", "inc/util.h", "inc/greeter.hpp",
                              "sysinc/sysconfig.h"}) do
        local dstfile = path.join(workdir, relpath)
        os.mkdir(path.directory(dstfile))
        os.cp(path.join(os.scriptdir(), relpath), dstfile)
    end
end

function _run_xmake(workdir, argv, opt)
    opt = opt or {}
    opt.curdir = workdir
    opt.envs = table.join(opt.envs or {}, {
        XMAKE_PROGRAM_DIR = os.programdir(),
        XMAKE_PROGRAM_FILE = os.programfile(),
        XMAKE_STATS = "false"
    })
    return os.execv(os.programfile(), argv, opt)
end

function _binary_path(workdir, mode)
    local name = is_host("windows") and "demo.exe" or "demo"
    return path.join(workdir, "build", os.host(), os.arch(), mode or "release", name)
end

function test_build(t)
    local ftlc = find_tool("ftlc")
    if not ftlc then
        return t:skip("ftlc not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            _copy_project(workdir)
            _run_xmake(workdir, {"f", "-y", "-m", "release"})
            _run_xmake(workdir, {"-y"})
            local output = os.iorunv(_binary_path(workdir, "release"), {}):trim()
            t:are_equal(output, "42 hello-from-header:sys-from-header greeter:hello-from-header hello-from-header")
        end,
        finally
        {
            function (ok, errors)
                os.tryrm(workdir)
                if not ok then
                    raise(errors)
                end
            end
        }
    }
end

function test_debug_build(t)
    local ftlc = find_tool("ftlc")
    if not ftlc then
        return t:skip("ftlc not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            _copy_project(workdir)
            _run_xmake(workdir, {"f", "-y", "-m", "debug"})
            _run_xmake(workdir, {"-y"})
            local output = os.iorunv(_binary_path(workdir, "debug"), {}):trim()
            t:are_equal(output, "42 hello-from-header:sys-from-header greeter:hello-from-header hello-from-header")
        end,
        finally
        {
            function (ok, errors)
                os.tryrm(workdir)
                if not ok then
                    raise(errors)
                end
            end
        }
    }
end

function test_incremental_header_change(t)
    local ftlc = find_tool("ftlc")
    if not ftlc then
        return t:skip("ftlc not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            _copy_project(workdir)
            _run_xmake(workdir, {"f", "-y", "-m", "release"})
            _run_xmake(workdir, {"-y"})
            local output = os.iorunv(_binary_path(workdir, "release"), {}):trim()
            t:are_equal(output, "42 hello-from-header:sys-from-header greeter:hello-from-header hello-from-header")

            -- xmake must rebuild objects that include headers from -isystem via the -MD depfile,
            -- otherwise FTLC rejects the stale objects when linking.
            os.sleep(1100)
            io.writefile(path.join(workdir, "sysinc", "sysconfig.h"),
                "#pragma once\n#define FTLC_SYS_TAG \"sys-changed\"\n")
            _run_xmake(workdir, {"-y"})
            output = os.iorunv(_binary_path(workdir, "release"), {}):trim()
            t:are_equal(output, "42 hello-from-header:sys-changed greeter:hello-from-header hello-from-header")
        end,
        finally
        {
            function (ok, errors)
                os.tryrm(workdir)
                if not ok then
                    raise(errors)
                end
            end
        }
    }
end

function test_shared_rejected(t)
    local ftlc = find_tool("ftlc")
    if not ftlc then
        return t:skip("ftlc not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            os.mkdir(path.join(workdir, "src"))
            io.writefile(path.join(workdir, "xmake.lua"), [[
set_toolchains("ftlc")
target("sharedlib")
    set_kind("shared")
    add_files("src/lib.c")
]])
            io.writefile(path.join(workdir, "src", "lib.c"), "int answer(void) { return 42; }\n")
            _run_xmake(workdir, {"f", "-y", "-m", "release"})
            local stdout = path.join(workdir, "stdout.log")
            local stderr = path.join(workdir, "stderr.log")
            local status, errors = _run_xmake(workdir, {"-y"}, {
                try = true,
                timeout = 60000,
                stdout = stdout,
                stderr = stderr
            })
            local output = (io.readfile(stdout) or "") .. (io.readfile(stderr) or "")
            assert(status ~= nil and errors ~= "wait process timeout", tostring(errors) .. "\n" .. output)
            assert(status ~= 0, output)
            assert(output:find("does not support shared libraries", 1, true), output)
        end,
        finally
        {
            function (ok, errors)
                os.tryrm(workdir)
                if not ok then
                    raise(errors)
                end
            end
        }
    }
end
