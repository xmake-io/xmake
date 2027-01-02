function _get_field(pcfile, name)
    for _, line in ipairs(io.readfile(pcfile):split("\n", {plain = true})) do
        if line:startswith(name) then
            return line:sub(#name + 1):trim()
        end
    end
end

function main(t)
    os.tryrm("build/usr")
    t:build()
    os.exec("xmake install -o build/usr")

    t:are_equal(_get_field("build/usr/lib/pkgconfig/foo.pc", "libdir="), "${exec_prefix}/lib")

    local pcfile = "build/usr/share/pkgconfig/bar.pc"
    t:are_equal(_get_field(pcfile, "libdir="), "${exec_prefix}/lib64")
    t:are_equal(_get_field(pcfile, "Libs:"), "-L${exec_prefix}/lib -L${libdir} -lbar")

    os.exec("xmake install -o build/usr --libdir=lib/multiarch foo")
    t:are_equal(_get_field("build/usr/lib/multiarch/pkgconfig/foo.pc", "libdir="), "${exec_prefix}/lib/multiarch")
end
