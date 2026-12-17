-- A shared library is a link input of its consumers: when it is rebuilt, the
-- consumers have to be relinked. Otherwise "xmake b" succeeds and the stale
-- consumer only fails at load time ("dyld: Symbol not found" / missing symbol).
-- https://github.com/xmake-io/xmake/issues/7928

function _collect_relinked_targets()
    local output = os.iorunv("xmake", { "b", "-y", "-v" })
    output = output:gsub("\27%[[%d;]*m", "")
    local targets = {}
    for line in output:gmatch("[^\r\n]+") do
        if line:find("linking.", 1, true) then
            local name = line:match("<([%w_%-]+)>")
            if name then
                table.insert(targets, name)
            end
        end
    end
    table.sort(targets)
    return targets
end

function _missing(targets, names)
    local missing = {}
    for _, name in ipairs(names) do
        local found = false
        for _, target in ipairs(targets) do
            if target == name then
                found = true
                break
            end
        end
        if not found then
            table.insert(missing, name)
        end
    end
    return missing
end

function main(t)
    if is_host("windows") then
        -- exporting symbols from a dll needs dllexport/def handling there
        return t:skip("shared library exports are not covered on windows")
    end

    local src = path.join("src", "shared_dep.c")
    local original = io.readfile(src)
    os.rm("build")

    os.vrunv("xmake", { "f", "-y", "-c" })
    os.vrunv("xmake", { "b", "-y" })

    -- a rebuild without any change must not link anything
    t:are_equal(_collect_relinked_targets(), {})

    -- a rebuilt shared dependency must relink its consumers, and those in turn
    -- must relink theirs; put the source back before asserting, so a failed
    -- assertion leaves the checkout untouched
    io.writefile(src, "int shared_dep_value(void) {\n    return 8;\n}\n")
    local relinked = _collect_relinked_targets()
    io.writefile(src, original)
    t:are_equal(_missing(relinked, { "shared_mid", "app" }), {})

    -- the relinked consumers have to work, not just be relinked
    t:require(os.iorunv("xmake", { "run", "app" }):find("value=8", 1, true))

    os.rm("build")
end
