import("core.tools.gcc.parse_deps")

function test_dollar_in_path(t)
    local header = path.join(os.projectdir(), "a$b", "header.h")
    local escaped = path.unix(header):replace("$", "$$", {plain = true})
    local results = parse_deps("main.o: main.c " .. escaped .. "\n")
    t:require(table.contains(results, path.join("a$b", "header.h")))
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
