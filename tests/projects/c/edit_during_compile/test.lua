import("lib.detect.find_tool")

-- the compiler is wrapped in a script, it runs the commands of the hook file once after src/main.c has been read,
-- so we can modify the inputs or fail while xmake is still waiting for the compiler.
function _create_project(cc)
    local workdir = os.tmpfile() .. ".dir"
    os.mkdir(path.join(workdir, "src"))
    io.writefile(path.join(workdir, "xmake.lua"), [[
set_policy("build.ccache", false)
target("test")
    set_kind("binary")
    set_targetdir("out")
    add_files("src/main.c")
    before_build(function (target)
        -- generate a header file right before the compilation
        if not os.isfile("src/generated.h") then
            io.writefile("src/generated.h", "#define GENERATED 5\n")
        end
    end)
]])
    io.writefile(path.join(workdir, "src", "main.c"), [[
#include "generated.h"
#include "value.h"
int main(int argc, char** argv) { return VALUE + GENERATED; }
]])
    io.writefile(path.join(workdir, "src", "value.h"), "#define VALUE 1\n")

    local wrapper = path.join(workdir, "cc.sh")
    io.writefile(wrapper, format([[
#!/bin/sh
"%s" "$@" || exit $?
case "$*" in
    *main.c*)
        if [ -f hook.sh ]; then
            mv hook.sh hook.done
            . ./hook.done
        fi
        ;;
esac
]], cc.program))
    os.runv("chmod", {"+x", wrapper})
    os.execv(os.programfile(), {"f", "-c", "-y", "--cc=" .. cc.name .. "@" .. wrapper}, {curdir = workdir})
    return workdir
end

function _run_test(t, callback)
    if is_host("windows") then
        return t:skip("wrong host platform")
    end
    local cc = find_tool("gcc") or find_tool("clang")
    if not cc then
        return t:skip("gcc and clang not found")
    end
    local workdir = _create_project(cc)
    local project = {}
    function project.write(name, contents)
        io.writefile(path.join(workdir, name), contents)
    end
    function project.build()
        os.execv(os.programfile(), {}, {curdir = workdir})
    end
    function project.hook_is_done()
        return os.isfile(path.join(workdir, "hook.done"))
    end
    function project.exitcode()
        return (os.execv(path.join(workdir, "out", "test"), {}, {try = true}))
    end
    function project.objectmtime()
        return os.mtime(assert(os.files(path.join(workdir, "build", ".objs", "**", "main.c.o"))[1]))
    end
    callback(project)
    os.tryrm(workdir)
end

function test_header_modified(t)
    return _run_test(t, function (project)
        project.write("hook.sh", "echo '#define VALUE 2' > src/value.h\n")
        project.build()
        t:require(project.hook_is_done())
        t:are_equal(project.exitcode(), 6)

        project.build()
        t:are_equal(project.exitcode(), 7)

        -- it is up to date now
        local objectmtime = project.objectmtime()
        project.build()
        t:are_equal(project.objectmtime(), objectmtime)
    end)
end

function test_source_modified(t)
    return _run_test(t, function (project)
        project.write("hook.sh", "echo 'int main(int argc, char** argv) { return 9; }' > src/main.c\n")
        project.build()
        t:require(project.hook_is_done())
        t:are_equal(project.exitcode(), 6)

        project.build()
        t:are_equal(project.exitcode(), 9)
    end)
end

function test_nothing_modified(t)
    return _run_test(t, function (project)
        project.build()
        t:are_equal(project.exitcode(), 6)

        -- src/generated.h was written right before the compilation, but it is not modified
        local objectmtime = project.objectmtime()
        project.build()
        t:are_equal(project.objectmtime(), objectmtime)
    end)
end

function test_compiler_failed(t)
    return _run_test(t, function (project)
        project.build()
        t:are_equal(project.exitcode(), 6)

        -- the compiler is interrupted after it has read the new header file
        project.write("src/value.h", "#define VALUE 3\n")
        project.write("hook.sh", "exit 1\n")
        local ok = try { function () project.build(); return true end }
        t:require_not(ok)
        t:require(project.hook_is_done())

        project.build()
        t:are_equal(project.exitcode(), 8)
    end)
end
