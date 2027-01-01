import("lib.detect.find_tool")
import("core.tool.toolchain")

-- the nasm toolchain has no cross sdk, but it should be available for cross-compilation platforms
-- @see https://github.com/xmake-io/xmake/issues/7729
function test_asflags(t)
    if not find_tool("nasm") then
        return t:skip("nasm not found")
    end
    local function check(plat, arch, asflags)
        local nasm = toolchain.load("nasm", {plat = plat, arch = arch})
        t:require(nasm:check())
        nasm:load()
        t:are_equal(nasm:get("nasm.asflags"), asflags)
    end
    check("linux", "x86_64", "-f elf64")
    check("linux", "i386", "-f elf32")
    check("windows", "x64", "-f win64")
    check("windows", "x86", "-f win32")
    check("mingw", "x86_64", "-f win64")
    check("macosx", "x86_64", "-f macho64")
    check("iphoneos", "x86_64", "-f macho64")
    check("android", "x86_64", "-f elf64")
    check("android", "x86", "-f elf32")
    check("cross", "x86_64", "-f elf64")
    check("bare", "x86_64", "-f elf64")
    check("bare", "i386", "-f elf32")
end

function test_build(t)
    if not is_host("linux") or os.arch() ~= "x86_64" or not find_tool("nasm") or not find_tool("gcc") then
        return t:skip("nasm and gcc on linux/x86_64 required")
    end
    os.exec("xmake f -c --yes")
    os.exec("xmake -r")
end
