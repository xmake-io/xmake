import("core.project.config")
import("private.action.require.impl.package", {alias = "packages"})

function main()
    config.set("plat", "android", {force = true})
    config.set("arch", "arm64-v8a", {force = true})

    local pkg = packages.load_packages({"hostlibrary"}, {
        requires_extra = {hostlibrary = {host = true, system = false}}
    })[1]
    assert(pkg:is_host() and pkg:is_plat(os.subhost()))
    local expected = os.is_subhost("windows") and "MD" or nil
    assert(pkg:data("loaded_runtime") == expected, "unexpected host runtime: " .. tostring(pkg:data("loaded_runtime")))
end
