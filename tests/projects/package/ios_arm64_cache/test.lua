function _has_sdk(sdk)
    return os.execv("xcrun", {"--sdk", sdk, "--show-sdk-path"}, {
        try = true, stdout = os.nuldev(), stderr = os.nuldev()
    }) == 0
end

function _build(opt, appledev)
    local argv = {"f", "-c", "-y", "-p", "iphoneos", "-a", "arm64"}
    if appledev then
        table.insert(argv, "--appledev=" .. appledev)
    end
    os.vrunv(os.programfile(), argv, opt)
    os.vrunv(os.programfile(), {"-r"}, opt)
end

function main(t)
    if not is_host("macosx") then
        return t:skip("requires macOS")
    end
    if not _has_sdk("iphonesimulator") or not _has_sdk("iphoneos") then
        return t:skip("requires the iOS simulator and device SDKs")
    end

    local workdir = os.tmpfile() .. ".dir"
    local installdir = path.join(workdir, "packages")
    try
    {
        function ()
            os.mkdir(workdir)
            for _, name in ipairs({"xmake.lua", "main.c", "library"}) do
                os.cp(path.join(os.scriptdir(), name), path.join(workdir, name))
            end
            local opt = {
                curdir = workdir,
                envs = {
                    XMAKE_PROGRAM_DIR = os.programdir(),
                    XMAKE_PROGRAM_FILE = os.programfile(),
                    XMAKE_GLOBALDIR = path.join(workdir, "global"),
                    XMAKE_CONFIGDIR = workdir,
                    XMAKE_PKG_INSTALLDIR = installdir,
                    XMAKE_PKG_CACHEDIR = path.join(workdir, "cache")
                }
            }
            _build(opt, "simulator")
            _build(opt)
            local installs = io.readfile(path.join(workdir, "installs.txt"))
            assert(installs == "installed\ninstalled\n", "expected two package installations")
            _build(opt, "iphone")
            assert(io.readfile(path.join(workdir, "installs.txt")) == installs, "expected device package cache reuse")
            _build(opt, "simulator")
            assert(io.readfile(path.join(workdir, "installs.txt")) == installs, "expected simulator package cache reuse")
            local archives = os.files(path.join(installdir, "**", "libsdkprobe.a"))
            assert(#archives == 2, "expected separate simulator and device package archives")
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
