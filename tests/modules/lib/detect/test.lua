import("lib.detect.find_toolname")
import("lib.detect.find_tool")
import("lib.detect.pkgconfig")

function test_find_toolname(t)
    t:are_equal(find_toolname("xcrun -sdk macosx clang"), "clang")
    t:are_equal(find_toolname("xcrun -sdk macosx clang++"), "clangxx")
    t:are_equal(find_toolname("/usr/bin/arm-linux-gcc"), "gcc")
    t:are_equal(find_toolname("/usr/bin/arm-linux-g++"), "gxx")
    t:are_equal(find_toolname("/usr/bin/arm-linux-ar"), "ar")
    t:are_equal(find_toolname("link.exe -lib"), "link")
    t:are_equal(find_toolname("arm-android-clang++"), "clangxx")
    t:are_equal(find_toolname("pkg-config"), "pkg_config")
    t:are_equal(find_toolname("gcc-5"), "gcc")
end

function test_pkgconfig_frameworks(t)
    if not is_host("linux", "macosx") then
        return t:skip("only tested on linux and macosx")
    end
    if not (find_tool("pkg-config") or find_tool("pkgconf")) then
        return t:skip("pkg-config not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            os.mkdir(workdir)
            io.writefile(path.join(workdir, "xmake-test-frameworks.pc"), [[
Name: xmake-test-frameworks
Description: test
Version: 1.0
Libs: -lfoo -framework CoreFoundation -framework ApplicationServices
]])
            local libinfo = pkgconfig.libinfo("xmake-test-frameworks", {configdirs = workdir})
            t:require(libinfo)
            for _, flags in ipairs({libinfo.ldflags or {}, libinfo.shflags or {}}) do
                t:require(table.contains(flags, "-framework CoreFoundation"))
                t:require(table.contains(flags, "-framework ApplicationServices"))
                t:require_not(table.contains(flags, "-framework"))
            end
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
