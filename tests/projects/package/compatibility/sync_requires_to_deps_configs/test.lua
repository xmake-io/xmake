local function _parse_results(output)
    local result = {installed = {}, deps = {}}
    for line in output:gmatch("[^\r\n]+") do
        local name, version, my_option = line:match(">>>>> SYNC_REQUIRES_INSTALLED (%S+) (%S+) my_option=(%S+) <<<<<")
        if name then
            result.installed[name] = result.installed[name] or {}
            table.insert(result.installed[name], version .. "|" .. my_option)
        else
            name, version = line:match(">>>>> SYNC_REQUIRES_INSTALLED (%S+) (%S+) <<<<<")
            if name then
                result.installed[name] = result.installed[name] or {}
                table.insert(result.installed[name], version)
            else
                local depname, depversion, dep_option = line:match(">>>>> SYNC_REQUIRES_DEP (%S+) (%S+) my_option=(%S+) <<<<<")
                if depname then
                    result.deps[depname] = {version = depversion, my_option = dep_option}
                else
                    depname, depversion = line:match(">>>>> SYNC_REQUIRES_DEP (%S+) (%S+) <<<<<")
                    if depname then
                        result.deps[depname] = {version = depversion}
                    end
                end
            end
        end
    end
    for _, versions in pairs(result.installed) do
        table.sort(versions)
    end
    return result
end

local function _run_case(case)
    local workdir = os.tmpfile() .. ".dir"
    return try
    {
        function ()
            os.mkdir(workdir)
            -- The dummy packages do not need source directories, so only the project file is copied.
            os.cp(path.join(os.scriptdir(), "xmake.lua"), path.join(workdir, "xmake.lua"))
            local stdout = path.join(workdir, "stdout.log")
            local stderr = path.join(workdir, "stderr.log")
            local status, errors = os.execv(os.programfile(), {"f", "-c", "-D", "-y", "--case=" .. case}, {
                try = true,
                timeout = 60000,
                curdir = workdir,
                stdout = stdout,
                stderr = stderr,
                envs = {
                    XMAKE_PROGRAM_DIR = os.programdir(),
                    XMAKE_PROGRAM_FILE = os.programfile(),
                    XMAKE_GLOBALDIR = path.join(workdir, "global"),
                    XMAKE_CONFIGDIR = workdir,
                    XMAKE_STATS = "false"
                }
            })
            local output = (io.readfile(stdout) or "") .. (io.readfile(stderr) or "")
            assert(status ~= nil and errors ~= "wait process timeout",
                   "case " .. case .. ": xmake configure timed out or could not run\n" .. output)
            assert(status == 0, "case " .. case .. ": xmake configure failed (" .. tostring(errors) .. ")\n" .. output)
            return _parse_results(output)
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

local function _check_foo_bar_case(t, case)
    local result = _run_case(case)
    local dep = result.deps["bar.foo"]
    t:require(dep ~= nil)
    t:are_equal(dep.version, "1.0.0")
    t:are_equal(dep.my_option, "true")
    -- Exactly one foo installation, with the synced config; in particular no 1.1.0.
    t:are_equal(result.installed.foo, {"1.0.0|true"})
    t:are_equal(result.installed.bar, {"1.0.0"})
end

function test_inline_config(t)
    _check_foo_bar_case(t, "inline")
end

function test_non_inline_config(t)
    _check_foo_bar_case(t, "non_inline")
end

function test_non_inline_version_config(t)
    -- The version is passed in the extra table instead of the require string.
    _check_foo_bar_case(t, "non_inline_version")
end

function test_versionless_require_respects_dep_range(t)
    local result = _run_case("versionless_require")
    local dep = result.deps["package2.package1"]
    t:require(dep ~= nil)
    -- The versionless top-level `package1` require must not override package2's range.
    t:are_equal(dep.version, "1.1.0")
    t:are_equal(result.installed.package2, {"1.0.0"})
    local has_package1_110 = false
    for _, version in ipairs(result.installed.package1 or {}) do
        if version == "1.1.0" then
            has_package1_110 = true
        end
    end
    t:require(has_package1_110)
end
