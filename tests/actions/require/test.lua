function _fetch_ldflags(name, opt)
    local output = os.iorunv(os.programfile(), {"require", "--fetch", "--fetch_modes=ldflags", name}, opt)
    return output:trim()
end

function test_fetch_ldflags(t)
    local workdir = os.tmpfile() .. ".dir"
    try
    {
        function ()
            os.mkdir(workdir)
            os.cp(path.join(os.scriptdir(), "xmake.lua"), path.join(workdir, "xmake.lua"))
            local opt = {
                curdir = workdir,
                envs = {
                    XMAKE_PROGRAM_DIR = os.programdir(),
                    XMAKE_PROGRAM_FILE = os.programfile(),
                    XMAKE_GLOBALDIR = path.join(workdir, "global"),
                    XMAKE_CONFIGDIR = workdir
                }
            }

            -- configure first to keep its output out of the fetched flags
            os.iorunv(os.programfile(), {"f", "-c", "--require=n"}, opt)

            t:are_equal(_fetch_ldflags("foo", opt), "-Wl,--export-dynamic -pthread")
            t:are_equal(_fetch_ldflags("bar", opt), "-Wl,--start-group -lz -Wl,--end-group")
            t:are_equal(_fetch_ldflags("baz", opt), "-pthread -Xlinker --export-dynamic")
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
