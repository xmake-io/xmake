import("core.base.semver")
import("detect.sdks.find_qt")
import("lib.detect.find_tool")

function main(t)
    if not find_qt() then
        return t:skip("Qt SDK not found")
    end

    local clang = find_tool("clang", {version = true})
    local min_version = is_subhost("windows") and "19" or "17"
    if not clang or not clang.version or semver.compare(clang.version, min_version) < 0 then
        return t:skip("Clang with C++20 module support not found")
    end

    os.vrunv("xmake", {"f", "--toolchain=clang", "-c", "--yes"})
    os.vrunv("xmake", {"-r", "-v"})
end
