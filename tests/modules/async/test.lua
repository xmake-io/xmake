import("async.runjobs")
import("core.base.scheduler")
import("lib.detect.find_programver")

function test_aborted_probe(t)
    local program = os.programfile()
    local key = "runjobs_abort"
    t:will_raise(function ()
        runjobs("abort_probe", function (index)
            if index == 1 then
                find_programver(program, {cachekey = key, force = true, command = {"lua", "-c", "os.sleep(5000)"}})
            else
                -- Wait until both workers have joined the group.
                scheduler.co_yield()
                raise("abort probe")
            end
        end, {total = 2, comax = 2})
    end, "abort probe")
    local version = find_programver(program, {cachekey = key, command = function () return "1.2.3" end})
    t:are_equal(version, "1.2.3")
end
