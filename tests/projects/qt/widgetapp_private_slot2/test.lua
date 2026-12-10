import("detect.sdks.find_qt")

function test_build(t)
    if not find_qt() then
        return t:skip("Qt SDK not found")
    end
    t:build()
end
