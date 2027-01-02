import("lib.detect.find_tool")
import("package.manager.cmake.find_package")

function test_exclude_dependency_file(t)
    if not is_host("linux") then
        return t:skip("only tested on linux")
    end
    if not find_tool("cmake") or not find_tool("make") then
        return t:skip("cmake or make not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            os.mkdir(workdir)
            -- the dependency file flag is listed here so that it is covered on every cmake version
            io.writefile(path.join(workdir, "FindFoo.cmake"), [[
set(Foo_LIBRARIES -lm -Wl,--export-dynamic -Wl,--dependency-file=CMakeFiles/test_Foo.dir/link.d)
]])
            -- link flags are only read from the makefiles generator
            local result = find_package("Foo", {configs = {moduledirs = workdir, envs = {CMAKE_GENERATOR = "Unix Makefiles"}}})
            t:require(result)
            t:require(table.contains(result.ldflags, "-Wl,--export-dynamic"))
            t:require_not(table.contains(result.ldflags, "-Wl,--dependency-file=CMakeFiles/test_Foo.dir/link.d"))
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
