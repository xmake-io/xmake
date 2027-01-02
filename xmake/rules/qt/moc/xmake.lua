--!A cross-platform build utility based on Lua
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--     http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.
--
-- Copyright (C) 2015-present, Xmake Open Source Community.
--
-- @author      ruki
-- @file        xmake.lua
--

rule("qt.moc")
    add_deps("qt.env")
    add_orders("qt.ui", "qt.moc")
    set_extensions(".h", ".hpp")

    on_config(function (target)
        import("lib.detect.find_file")
        import("utils")

        -- get qt
        local qt = assert(target:data("qt"), "Qt not found!")

        -- get moc
        local search_dirs = {}
        if qt.bindir_host then table.insert(search_dirs, qt.bindir_host) end
        if qt.bindir then table.insert(search_dirs, qt.bindir) end
        if qt.libexecdir_host then table.insert(search_dirs, qt.libexecdir_host) end
        if qt.libexecdir then table.insert(search_dirs, qt.libexecdir) end
        local moc = find_file(is_host("windows") and "moc.exe" or "moc", search_dirs)
        assert(moc and os.isexec(moc), "moc not found!")

        -- save moc
        target:data_set("qt.moc", moc)

        -- automatically detect header files with Qt meta-object macros
        if target:policy("build.qt.automoc") then
            local moc_headers = utils.detect_moc_headers(target)
            if #moc_headers > 0 then
                target:add("files", moc_headers)
            end
        end
    end)

    before_buildcmd_file(function (target, batchcmds, sourcefile, opt)
        import("core.tool.compiler")
        import("utils")

        local moc = target:data("qt.moc")

        -- if sourcefile has no Qt meta-object macros, skip it!
        -- this avoids generating empty moc files and compiling empty object files
        if not utils.need_moc(target, sourcefile) then
            return
        end

        -- get c++ source file for moc
        --
        -- add_files("mainwindow.h") -> moc_MainWindow.cpp
        -- add_files("mainwindow.cpp", {rules = "qt.moc"}) -> mainwindow.moc, @see https://github.com/xmake-io/xmake/issues/750
        --
        local basename = path.basename(sourcefile)
        local filename_moc = "moc_" .. basename .. ".cpp"
        if sourcefile:endswith(".cpp") then
            filename_moc = basename .. ".moc"
        end
        -- we need to retain the file directory structure, @see https://github.com/xmake-io/xmake/issues/2343
        local sourcefile_moc = target:autogenfile(path.join(path.directory(sourcefile), filename_moc))

        -- add objectfile
        local objectfile = target:objectfile(sourcefile_moc)
        table.insert(target:objectfiles(), objectfile)

        -- moc output includes the original header, which may import modules.
        -- Reuse that header's paired C++ source module mappings for its compile.
        local function _module_cxxflags(sourcefile_)
            local fileconfig = target:fileconfig(sourcefile_)
            local forced_cxxflags = fileconfig and fileconfig.force and fileconfig.force.cxxflags
            local module_cxxflags = {}
            for _, flag in ipairs(forced_cxxflags or {}) do
                local flag_text = type(flag) == "table" and flag[1] or flag
                if type(flag_text) == "string" and
                   (flag_text:startswith("-fmodule-file=") or
                    flag_text:startswith("-fmodule-mapper=") or
                    flag_text:startswith("/reference") or
                    flag_text:startswith("/clang:-fmodule-file=") or
                    (flag_text:startswith("@") and flag_text:endswith(".requiresflags.txt"))) then
                    table.insert(module_cxxflags, flag)
                end
            end
            return module_cxxflags
        end

        local paired_sourcefile = path.join(path.directory(sourcefile), path.basename(sourcefile) .. ".cpp")
        local module_cxxflags = _module_cxxflags(paired_sourcefile)
        if #module_cxxflags == 0 then
            -- Headers may be the only place that imports a module. In that case
            -- there is no mapper on the paired source, so reuse one from another
            -- scanned translation unit in this target.
            for _, sourcefile_ in ipairs(target:sourcefiles()) do
                module_cxxflags = _module_cxxflags(sourcefile_)
                if #module_cxxflags > 0 then
                    break
                end
            end
        end
        if #module_cxxflags > 0 then
            target:fileconfig_add(sourcefile_moc, {force = {cxxflags = module_cxxflags}})
        end

        -- add commands
        batchcmds:show_progress(opt.progress, "${color.build.object}compiling.qt.moc %s", sourcefile)

        -- get values from target
        -- @see https://github.com/xmake-io/xmake/issues/3930
        local function _get_values_from_target(target, name)
            local values = {}
            for _, value in ipairs((target:get_from(name, "*"))) do
                table.join2(values, value)
            end
            return table.unique(values)
        end

        -- generate c++ source file for moc
        local flags = {}
        table.join2(flags, compiler.map_flags("cxx", "define", _get_values_from_target(target, "defines")))
        local pathmaps = {
            {"includedirs", "includedir"},
            {"sysincludedirs", "includedir"}, -- for now, moc process doesn't support MSVC external includes flags and will fail
            {"frameworkdirs", "frameworkdir"}
        }
        for _, pathmap in ipairs(pathmaps) do
            for _, item in ipairs(_get_values_from_target(target, pathmap[1])) do
                local item = item
                local pathitem = path(item, function (p)
                    local item = table.unwrap(compiler.map_flags("cxx", pathmap[2], p))
                    if item then
                        -- we always need use '/' to fix it for project generator, because it will use path.translate in cl.lua
                        item = item:gsub("\\", "/")
                    end
                    return item
                end)
                if not pathitem:empty() then
                    table.insert(flags, pathitem)
                end
            end
        end
        local user_flags = target:get("qt.moc.flags") or {}
        batchcmds:mkdir(path.directory(sourcefile_moc))
        -- clangd needs the compiler invocation that consumes the generated file.
        if not os.getenv("XMAKE_IN_COMPILE_COMMANDS_PROJECT_GENERATOR") then
            batchcmds:vrunv(moc, table.join(user_flags, flags, path(sourcefile), "-o", path(sourcefile_moc)))
        end

        -- we need to compile this moc_xxx.cpp file if exists Q_PRIVATE_SLOT, @see https://github.com/xmake-io/xmake/issues/750
        if utils.has_q_private_slot(sourcefile) or sourcefile_moc:endswith(".moc") then
            -- add includedirs of sourcefile_moc
            target:add("includedirs", path.directory(sourcefile_moc))

            -- remove the object file of sourcefile_moc
            local objectfiles = target:objectfiles()
            for idx, objectfile in ipairs(objectfiles) do
                if objectfile == target:objectfile(sourcefile_moc) then
                    table.remove(objectfiles, idx)
                    break
                end
            end
            batchcmds:set_depmtime(os.mtime(sourcefile_moc))
            batchcmds:set_depcache(target:dependfile(sourcefile_moc))
        else
            -- compile c++ source file for moc
            batchcmds:compile(sourcefile_moc, objectfile, {configs = {force = {cxxflags = module_cxxflags}}})
            batchcmds:set_depmtime(os.mtime(objectfile))
            batchcmds:set_depcache(target:dependfile(objectfile))
        end

        -- add deps
        batchcmds:add_depfiles(sourcefile)
    end)
