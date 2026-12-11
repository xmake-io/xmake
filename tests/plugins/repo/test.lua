import("lib.detect.find_tool")
import("devel.git")

function _make_upstream(gittool, upstream)
    os.mkdir(upstream)
    os.vrunv(gittool.program, {"-C", upstream, "init", "-q"})
    os.vrunv(gittool.program, {"-C", upstream, "symbolic-ref", "HEAD", "refs/heads/master"})
    os.vrunv(gittool.program, {"-C", upstream, "config", "user.name", "Xmake Test"})
    os.vrunv(gittool.program, {"-C", upstream, "config", "user.email", "test@example.invalid"})
    io.writefile(path.join(upstream, "mirror.txt"), "v1\n")
    os.vrunv(gittool.program, {"-C", upstream, "add", "mirror.txt"})
    os.vrunv(gittool.program, {"-C", upstream, "-c", "commit.gpgsign=false", "commit", "-q", "-m", "initial"})
end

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

function test_update_with_mirror(t)
    local gittool = find_tool("git")
    if not gittool then
        return t:skip("git not found")
    end

    local tempdir = os.tmpfile()
    local upstream = path.join(tempdir, "upstream")
    local projectdir = path.join(tempdir, "project")
    local globaldir = path.join(tempdir, "global")
    local emptyrepo = path.join(tempdir, "empty-repository")
    local fakepath = path.join(tempdir, "missing-upstream.git")
    local pacfile = path.join(tempdir, "pac.lua")
    local repodir = path.join(globaldir, ".xmake", "repositories", "mirror-repo")
    os.mkdir(projectdir)
    os.mkdir(globaldir)
    os.mkdir(emptyrepo)
    _make_upstream(gittool, upstream)
    io.writefile(path.join(projectdir, "xmake.lua"), "")
    io.writefile(pacfile, string.format([[
function mirror(url)
    if url:find("missing-upstream.git", 1, true) then
        return %q
    end
end
]], upstream))
    local opt = {curdir = projectdir, envs = {
        XMAKE_GLOBALDIR = globaldir,
        XMAKE_MAIN_REPO = emptyrepo,
        XMAKE_BINARY_REPO = emptyrepo
    }}
    local update_mirror_repo = function ()
        os.runv(os.programfile(), {"repo", "--update", "mirror-repo"}, opt)
    end
    try
    {
        function ()
            os.runv(os.programfile(), {"g", "--proxy_pac=" .. pacfile}, opt)

            -- clone via the mirror, then update through the mirrored origin
            os.runv(os.programfile(), {"repo", "--add", "--global", "mirror-repo", fakepath, "master"}, opt)
            t:are_equal(path.basename(git.remote.get_url({repodir = repodir})), "upstream")
            t:are_equal(io.readfile(path.join(repodir, "mirror.txt")):trim(), "v1")

            io.writefile(path.join(upstream, "mirror.txt"), "v2\n")
            os.vrunv(gittool.program, {"-C", upstream, "add", "mirror.txt"})
            os.vrunv(gittool.program, {"-C", upstream, "-c", "commit.gpgsign=false", "commit", "-q", "-m", "second"})
            update_mirror_repo()
            t:are_equal(io.readfile(path.join(repodir, "mirror.txt")):trim(), "v2")
            t:are_equal(path.basename(git.remote.get_url({repodir = repodir})), "upstream")

            -- repair an origin left pointing at the original URL by a previous update
            git.remote.set_url(fakepath, {repodir = repodir})
            io.writefile(path.join(upstream, "mirror.txt"), "v3\n")
            os.vrunv(gittool.program, {"-C", upstream, "add", "mirror.txt"})
            os.vrunv(gittool.program, {"-C", upstream, "-c", "commit.gpgsign=false", "commit", "-q", "-m", "third"})
            update_mirror_repo()
            t:are_equal(io.readfile(path.join(repodir, "mirror.txt")):trim(), "v3")
            t:are_equal(path.basename(git.remote.get_url({repodir = repodir})), "upstream")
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
