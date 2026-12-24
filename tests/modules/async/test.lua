import("async.runjobs")
import("core.base.scheduler")
import("core.tool.toolchain")
import("core.cache.detectcache")
import("core.cache.global_detectcache")
import("lib.detect.find_programver")

function test_aborted_probe(t)
    local program = os.programfile()
    local key = "runjobs_abort"
    local cachekey = "find_programver_" .. key
    local tc = toolchain.load("gcc", {cachekey = key})
    local failure
    local resumed = false
    detectcache:set(cachekey, {other = false})
    global_detectcache:set(key, {valid = true})
    tc:config_set(key, true)
    try
    {
        function ()
            runjobs("abort_probe", function (index)
                if index == 1 then
                    find_programver(program, {cachekey = key, command = {"lua", "-c", "os.sleep(5000); print('1.2.3')"}})
                    global_detectcache:set2(key, "valid", false)
                    tc:config_set(key, false)
                    resumed = true
                else
                    -- Yield until both workers are registered in the group.
                    scheduler.co_yield()
                    raise("abort probe")
                end
            end, {total = 2, comax = 2})
        end,
        catch
        {
            function (errors)
                failure = errors
            end
        }
    }
    t:require(failure and tostring(failure):find("abort probe", 1, true))
    t:require(resumed)
    t:are_equal(detectcache:get2(cachekey, program), nil)
    t:are_equal(detectcache:get2(cachekey, "other"), false)
    t:are_equal(tc:config(key), true)
    t:are_equal(global_detectcache:get2(key, "valid"), true)
    local version = find_programver(program, {cachekey = key, command = function () return "1.2.3" end})
    t:are_equal(version, "1.2.3")
    -- An ordinary unsuccessful probe must still be cached.
    detectcache:set(cachekey, nil)
    find_programver(program, {cachekey = key, command = function () return "" end})
    t:are_equal(detectcache:get2(cachekey, program), false)
    detectcache:set(cachekey, nil)
    global_detectcache:set(key, nil)
    tc:config_set(key, nil)
end
