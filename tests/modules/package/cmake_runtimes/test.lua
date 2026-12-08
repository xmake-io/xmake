import("lib.detect.find_tool")

function _probe_clang_libcpp(clangxx, extra_flags)
    local workdir = os.tmpfile() .. ".dir"
    local ok = false
    try
    {
        function ()
            os.mkdir(workdir)
            local srcfile = path.join(workdir, "probe.cpp")
            local binfile = path.join(workdir, "probe")
            io.writefile(srcfile, [[
#include <iostream>
#ifndef _LIBCPP_VERSION
#error "not libc++"
#endif
int main() {
    std::cout << _LIBCPP_VERSION << std::endl;
    return 0;
}
]])
            local argv = table.join({"-stdlib=libc++", srcfile, "-o", binfile}, extra_flags)
            local status = os.execv(clangxx, argv, {try = true, stdout = os.nuldev(), stderr = os.nuldev()})
            if status == 0 then
                local run_status = os.execv(binfile, {}, {try = true, stdout = os.nuldev(), stderr = os.nuldev()})
                ok = (run_status == 0)
            end
        end,
        finally
        {
            function ()
                os.tryrm(workdir)
            end
        }
    }
    return ok
end

function _check_env(t)
    local env = _g.env
    if env ~= nil then
        if not env then
            return nil, t:skip(_g.skip_reason)
        end
        return env
    end
    if not is_host("linux") then
        _g.env, _g.skip_reason = false, "only tested on linux"
        return nil, t:skip(_g.skip_reason)
    end
    if not find_tool("cmake") then
        _g.env, _g.skip_reason = false, "cmake not found"
        return nil, t:skip(_g.skip_reason)
    end
    local generator
    if find_tool("ninja") then
        generator = "Ninja"
    elseif find_tool("make") then
        generator = "Unix Makefiles"
    else
        _g.env, _g.skip_reason = false, "ninja or make not found"
        return nil, t:skip(_g.skip_reason)
    end
    local clang = find_tool("clang")
    local clangxx = find_tool("clang++")
    if not clang or not clangxx then
        _g.env, _g.skip_reason = false, "clang not found"
        return nil, t:skip(_g.skip_reason)
    end
    if not _probe_clang_libcpp(clangxx.program) then
        _g.env, _g.skip_reason = false, "clang libc++ not available"
        return nil, t:skip(_g.skip_reason)
    end
    env = {clangxx = clangxx, generator = generator}
    _g.env = env
    return env
end

function _run_cmake_runtime_case(t, tools, opt)
    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            local projectdir = path.join(workdir, "project")
            local foodir = path.join(projectdir, "foo")
            local srcdir = path.join(projectdir, "src")
            os.mkdir(foodir)
            os.mkdir(srcdir)

            local generator = tools.generator
            local install_opt = format(", {cmake_generator = \"%s\"}", generator)
            local extra_include = ""
            local extra_check = "42"
            if opt.with_spaced_include then
                local incdir = path.join(workdir, "inc dir")
                os.mkdir(incdir)
                io.writefile(path.join(incdir, "extra_inc.h"), "#define FOO_EXTRA_VAL 42\n")
                install_opt = format(", {cmake_generator = \"%s\", cxxflags = {\"-I%s\", \"-DFOO_TAG=\\\"ok\\\"\"}}", generator, incdir)
                extra_include = "#include <cstring>\n#include \"extra_inc.h\"\n"
                extra_check = "(std::strcmp(FOO_TAG, \"ok\") == 0 ? FOO_EXTRA_VAL : 0)"
            end

            local cmake_exe = ""
            if opt.with_cmake_exe then
                io.writefile(path.join(foodir, "tool.cpp"), [[
#include <iostream>
#include "foo.h"
int main() {
    std::cout << foo_value() << std::endl;
    return 0;
}
]])
                cmake_exe = [[
add_executable(foo_tool tool.cpp)
target_link_libraries(foo_tool PRIVATE foo)
]]
            end

            io.writefile(path.join(foodir, "CMakeLists.txt"), [[
cmake_minimum_required(VERSION 3.10)
if(POLICY CMP0066)
    # Keep CMP0066 OLD so try_compile() ignores per-config CMAKE_CXX_FLAGS_<CONFIG>
    # even if CMAKE_TRY_COMPILE_CONFIGURATION is set.
    cmake_policy(SET CMP0066 OLD)
endif()
project(foo LANGUAGES C CXX)
include(CheckCXXSourceCompiles)
check_cxx_source_compiles("
#include <iostream>
#ifndef _LIBCPP_VERSION
#error \"not libc++\"
#endif
int main() {
    std::cout << _LIBCPP_VERSION << std::endl;
    return 0;
}
" HAVE_LIBCPP)
if(NOT HAVE_LIBCPP)
    message(FATAL_ERROR "check_cxx_source_compiles did not use libc++")
endif()
add_library(foo STATIC foo.cpp)
set_target_properties(foo PROPERTIES PUBLIC_HEADER foo.h)
]] .. cmake_exe .. [[
include(GNUInstallDirs)
install(TARGETS foo
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
    PUBLIC_HEADER DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}
)
]])

            io.writefile(path.join(foodir, "foo.h"), [[
#pragma once
int foo_value();
]])

            io.writefile(path.join(foodir, "foo.cpp"), extra_include .. format([[
#include <iostream>
#ifndef _LIBCPP_VERSION
#error "foo.cpp was not compiled with libc++"
#endif
#include "foo.h"
int foo_value() {
    return %s;
}
]], extra_check))

            io.writefile(path.join(srcdir, "main.cpp"), [[
#include <iostream>
#ifndef _LIBCPP_VERSION
#error "main.cpp was not compiled with libc++"
#endif
#include "foo.h"
int main() {
    return foo_value() == 42 ? 0 : 1;
}
]])

            io.writefile(path.join(projectdir, "xmake.lua"), format([[
set_policy("network.mode", "private")
add_rules("mode.debug", "mode.release")

package("foo")
    set_sourcedir(path.join(os.scriptdir(), "foo"))
    on_install(function (package)
        import("package.tools.cmake").install(package, {}%s)
    end)
package_end()

add_requires("foo")

target("demo")
    set_kind("binary")
    add_files("src/main.cpp")
    add_packages("foo")
]], install_opt))

            local runopts = {
                curdir = projectdir,
                envs = {
                    XMAKE_PROGRAM_DIR = os.programdir(),
                    XMAKE_PROGRAM_FILE = os.programfile(),
                    XMAKE_GLOBALDIR = path.join(workdir, "global"),
                    XMAKE_CONFIGDIR = projectdir,
                    XMAKE_STATS = "false"
                }
            }
            local xmake = os.programfile()
            os.vrunv(xmake, {"f", "-c", "-y", "--toolchain=clang", "--runtimes=" .. opt.runtime}, runopts)
            os.vrunv(xmake, {"build"}, runopts)
            os.vrunv(xmake, {"run"}, runopts)

            if opt.expect_shrink then
                local cmakelists = io.readfile(path.join(foodir, "CMakeLists.txt"))
                t:require(cmakelists ~= nil and cmakelists:find("set(CMAKE_CXX_FLAGS ", 1, true) ~= nil)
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

function test_cmake_try_compile_libcpp_shared(t)
    local tools, skipped = _check_env(t)
    if not tools then
        return skipped
    end
    _run_cmake_runtime_case(t, tools, {runtime = "c++_shared", with_cmake_exe = true})
end

function test_cmake_try_compile_libcpp_static(t)
    local tools, skipped = _check_env(t)
    if not tools then
        return skipped
    end
    if not _probe_clang_libcpp(tools.clangxx.program, {"-nostdlib++", "-Wl,--start-group", "-l:libc++.a", "-l:libc++abi.a", "-Wl,--end-group"}) then
        return t:skip("static libc++ archives not available")
    end
    _run_cmake_runtime_case(t, tools, {runtime = "c++_static"})
end

function test_cmake_shrink_flags_with_equals(t)
    local tools, skipped = _check_env(t)
    if not tools then
        return skipped
    end
    _run_cmake_runtime_case(t, tools, {
        runtime = "c++_shared",
        with_spaced_include = true,
        expect_shrink = true
    })
end
