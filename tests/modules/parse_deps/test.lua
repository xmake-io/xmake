import("core.tools.gcc.parse_deps")

function test_dollar_in_path(t)
    local header = path.join(os.projectdir(), "a$b", "header.h")
    local escaped = path.unix(header):replace("$", "$$", {plain = true})
    local results = parse_deps("main.o: main.c " .. escaped .. "\n")
    t:require(table.contains(results, path.join("a$b", "header.h")))
end

function test_outputs_are_ignored(t)
    local function check(depsdata, expected)
        local results = parse_deps(depsdata)
        table.sort(results)
        t:are_equal(results, expected)
    end
    check("main.o: main.c a.h\n", {"a.h", "main.c"})
    check("main.cu.o : main.cu a.h\n", {"a.h", "main.cu"})
    check("foo.o gcm.cache/foo.gcm: foo.cc a.h\n", {"a.h", "foo.cc"})
end

function test_rust_dep_info(t)
    local parse_rust_deps = import("core.tools.rustc.parse_deps", {anonymous = true})
    local files = parse_rust_deps([[output: main.rs cost$$10.txt label\ text.txt

main.rs:
cost$$10.txt:
label\ text.txt:

# env-dep:LABEL=ends:
]])
    t:are_equal(files, {"main.rs", "cost$$10.txt", "label text.txt"})
end
