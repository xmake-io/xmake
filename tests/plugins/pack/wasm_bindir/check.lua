import("core.project.project")
import("core.project.rule")
import("plugins.pack.xpack", {rootdir = os.programdir()})
import("plugins.pack.batchcmds", {rootdir = os.programdir(), alias = "packcmds"})

function main()
    -- Exercise the wasm install rule without requiring emcc or building an archive.
    local target = assert(project.target("web"))
    local workdir = os.tmpfile() .. "-wasm"
    os.mkdir(workdir)
    target:set("plat", "wasm")
    target:set("targetdir", workdir)
    rule.rule("platform.wasm.installfiles"):get("load").wasm(target)
    -- An explicit bin destination should not follow the launcher.
    local asset = path.join(workdir, "asset.js")
    target:add("installfiles", asset, {prefixdir = "bin"})
    for _, name in ipairs({"web.html", "web.js", "web.mem", "web.mjs", "web.wasm", "asset.js"}) do
        io.writefile(path.join(workdir, name), name)
    end

    local package = assert(xpack.packages()[1])
    local copied, removed = {}, {}
    for _, cmd in ipairs(packcmds.get_installcmds(package):cmds()) do
        if cmd.kind == "cp" then
            copied[path.filename(cmd.srcpath)] = path.normalize(cmd.dstpath)
        end
    end
    for _, cmd in ipairs(packcmds.get_uninstallcmds(package):cmds()) do
        if cmd.kind == "rm" then
            removed[path.normalize(cmd.filepath)] = true
        end
    end
    os.rm(workdir)
    for _, name in ipairs({"web.html", "web.js", "web.mem", "web.mjs", "web.wasm"}) do
        local expected = package:installdir(name)
        assert(copied[name] == expected, "%s: expected %s, got %s", name, expected, copied[name])
        assert(removed[expected], "missing uninstall for %s", name)
    end
    assert(copied["asset.js"] == package:installdir("bin", "asset.js"))
    assert(removed[copied["asset.js"]])
end
