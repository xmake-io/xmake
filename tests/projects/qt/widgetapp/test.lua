import("core.base.json")
import("detect.sdks.find_qt")

function main(t)
    if not find_qt() then
        return t:skip("Qt SDK not found")
    end

    -- Build first so that the generated moc source exists when exporting the commands.
    os.vrunv("xmake", {"-y"})
    os.vrunv("xmake", {"project", "-k", "compile_commands"})

    local compilers = {}
    for _, entry in ipairs(json.loadfile("compile_commands.json")) do
        local program = entry.arguments[1]
        t:are_not_equal(path.basename(program):lower(), "moc")
        compilers[path.filename(entry.file)] = program
    end
    t:require(compilers["mainwindow.cpp"])
    t:are_equal(compilers["moc_mainwindow.cpp"], compilers["mainwindow.cpp"])
end
