import("lib.detect.find_tool")

function test_update(t)
    if not find_tool("git") then
        return t:skip("git not found")
    end

    local tempdir = os.tmpfile()
    local repodir = path.join(tempdir, "repository")
    os.mkdir(repodir)
    io.writefile(path.join(tempdir, "xmake.lua"), 'add_repositories("test-repo repository", {rootdir = os.scriptdir()})\n')
    local opt = {curdir = tempdir, envs = {
        XMAKE_GLOBALDIR = path.join(tempdir, "global"),
        XMAKE_MAIN_REPO = repodir,
        XMAKE_BINARY_REPO = repodir
    }}
    try
    {
        function ()
            -- Local paths keep both the success cases and the regression offline.
            os.runv(os.programfile(), {"repo", "--update", "test-repo"}, opt)
            os.runv(os.programfile(), {"repo", "--update"}, opt)
            for _, command in ipairs({{"repo", "--update"}, {"lua", "private.xrepo", "update-repo"}}) do
                for _, verbose in ipairs({false, true}) do
                    local argv = table.clone(command)
                    if verbose then
                        table.insert(argv, "-v")
                    end
                    table.insert(argv, "missing-test-repo")
                    local failure
                    try
                    {
                        function ()
                            os.iorunv(os.programfile(), argv, opt)
                        end,
                        catch
                        {
                            function (errors)
                                failure = tostring(errors)
                            end
                        }
                    }
                    t:require(failure and failure:find("repository(missing-test-repo) not found!", 1, true))
                end
            end
        end,
        finally
        {
            function (ok, errors)
                os.tryrm(tempdir)
                if not ok then
                    raise(errors)
                end
            end
        }
    }
end
