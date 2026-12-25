function main(t)
    if not is_host("windows") then
        return t:skip("requires a Windows host")
    end
    os.vrunv(os.programfile(), {"lua", "-P", ".", "check.lua"})
end
