import("lib.detect.find_tool")

function _dryrun(targetname)
    return os.iorunv(os.programfile(), {"build", "-rv", "--dry-run", targetname})
end

function main(t)
    if not find_tool("emcc") then
        return t:skip("emcc not found")
    end
    os.execv(os.programfile(), {"f", "-p", "wasm", "--toolchain=emcc", "-c", "-y"})

    local output = _dryrun("flags")
    assert(output:find("-Weverything", 1, true), output)
    assert(output:find("-ffp-model=fast", 1, true), output)

    assert(not output:find("-stdlib=", 1, true), output)

    local outdata, errdata = os.iorunv(os.programfile(), {"build", "-rv", "--files=src/main.cpp", "flags"})
    output = outdata .. errdata
    assert(not output:find("[-Wgnu-line-marker]", 1, true), output)
end
