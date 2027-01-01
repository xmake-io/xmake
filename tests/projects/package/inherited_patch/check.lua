import("private.action.require.impl.package", {alias = "packages"})
import("private.action.require.impl.actions.patch_sources")

function main()
    local child = packages.load_packages({"patchfixture@childpatch 1.0.0"}, {system = false, nodeps = true})[1]
    assert(child:base() and child:base():name() == "basepatch")
    assert(child:patches() and #child:patches() == 1)
    local workdir = os.tmpfile()
    os.mkdir(workdir)
    local oldir = os.cd(workdir)
    io.writefile("input.txt", "original\n")
    patch_sources(child)
    assert(io.readfile("input.txt"):trim() == "base")
    os.cd(oldir)
    os.rm(workdir)
end
