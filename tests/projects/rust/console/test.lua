import("lib.detect.find_tool")

function test_build(t)
    if is_host("macosx") and os.arch() ~= "arm64" then
        t:build()
    else
        return t:skip("wrong host platform")
    end
end

function test_incremental(t)
    local rustc = find_tool("rustc")
    if not rustc then
        return t:skip("rustc not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    os.mkdir(path.join(workdir, "src"))
    io.writefile(path.join(workdir, "xmake.lua"), [[
target("test")
    set_kind("binary")
    set_toolchains("rust")
    set_targetdir("out")
    add_files("src/main.rs")
]])
    local function write(name, contents)
        io.writefile(path.join(workdir, "src", name), contents)
    end
    write("main.rs", 'mod message; fn main() { println!("{} {}", message::VALUE, include_str!("label text.txt")); }')
    write("message.rs", 'pub const VALUE: &str = "one";')
    write("label text.txt", "alpha")

    local opt = {curdir = workdir}
    local configs = {"f", "-y", "--toolchain=rust"}
    if is_host("windows") and os.iorunv(rustc.program, {"-vV"}):match("host: %S+%-windows%-gnu%s") then
        table.join2(configs, {"-p", "mingw"})
    end
    os.execv(os.programfile(), configs, opt)
    local targetfile = path.join(workdir, "out", is_host("windows") and "test.exe" or "test")
    local function check_output(expected)
        os.execv(os.programfile(), {}, opt)
        t:are_equal(os.iorunv(targetfile, {}):trim(), expected)
    end
    check_output("one alpha")
    os.sleep(1100)
    write("message.rs", 'pub const VALUE: &str = "two";')
    check_output("two alpha")
    os.sleep(1100)
    write("label text.txt", "beta")
    check_output("two beta")

    local mtime = os.mtime(targetfile)
    os.sleep(1100)
    os.execv(os.programfile(), {}, opt)
    t:are_equal(os.mtime(targetfile), mtime)
    write("unused.rs", "// not a dependency")
    check_output("two beta")
    t:are_equal(os.mtime(targetfile), mtime)
    os.tryrm(workdir)
end
