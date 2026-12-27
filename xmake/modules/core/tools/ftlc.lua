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
-- @file        ftlc.lua
--

-- imports
import("core.base.option")
import("core.project.policy")
import("core.language.language")
import("utils.progress")

-- init it
function init(self)
    self:set("mapflags", {
        -- warnings
        ["-W1"] = "-Wall"
    ,   ["-W2"] = "-Wall"
    ,   ["-W3"] = "-Wall"
    ,   ["-W4"] = "-Wall -Wextra"
    ,   ["-Weverything"] = "-Wall -Wextra -Weffc++"
    })
end

-- make the strip flag
function nf_strip(self, level)
    -- FTLC accepts -s but does not strip output, so do not map strip levels.
end

-- make the symbol flag
function nf_symbol(self, level)
    local kind = self:kind()
    if language.sourcekinds()[kind] then
        local maps = {
            debug      = "-g"
        ,   hidden     = "-fvisibility=hidden"
        ,   hidden_cxx = {"-fvisibility=hidden", "-fvisibility-inlines-hidden"}
        }
        return maps[level .. "_" .. kind] or maps[level]
    elseif kind == "ld" or kind == "sh" then
        if level == "debug" then
            return "-g"
        end
    end
end

-- make the warning flag
function nf_warning(self, level)
    local maps = {
        none       = "-w"
    ,   less       = "-Wall"
    ,   more       = "-Wall"
    ,   all        = "-Wall"
    ,   allextra   = {"-Wall", "-Wextra"}
    ,   extra      = "-Wextra"
    ,   pedantic   = "-Wpedantic"
    ,   everything = self:kind() == "cxx" and {"-Wall", "-Wextra", "-Weffc++"} or {"-Wall", "-Wextra"}
    ,   error      = "-Werror"
    }
    return maps[level]
end

-- make the fp-model flag
function nf_fpmodel(self, level)
    local maps = {
        precise  = ""
    ,   fast     = "-ffast-math"
    ,   strict   = {"-frounding-math", "-ftrapping-math"}
    ,   except   = "-ftrapping-math"
    ,   noexcept = "-fno-trapping-math"
    }
    return maps[level]
end

-- make the optimize flag
function nf_optimize(self, level)
    if language.sourcekinds()[self:kind()] then
        local maps = {
            none       = "-O0"
        ,   fast       = "-O1"
        ,   faster     = "-O2"
        ,   fastest    = "-O3"
        ,   smallest   = "-Os"
        ,   aggressive = "-Ofast"
        }
        return maps[level]
    end
end

-- make the vector extension flag
function nf_vectorext(self, extension)
    local maps = {
        mmx        = "-mmmx"
    ,   sse        = "-msse"
    ,   sse2       = "-msse2"
    ,   sse3       = "-msse3"
    ,   ssse3      = "-mssse3"
    ,   ["sse4.2"] = "-msse4.2"
    ,   avx        = "-mavx"
    ,   avx2       = "-mavx2"
    ,   avx512     = {"-mavx512f", "-mavx512dq", "-mavx512bw", "-mavx512vl"}
    ,   fma        = "-mfma"
    ,   neon       = "-mfpu=neon"
    ,   all        = "-march=native"
    }
    if extension == "all" and self:is_cross() then
        maps[extension] = nil
    end
    return maps[extension]
end

-- make the runtime flag
function nf_runtime(self, runtime, opt)
    if self:kind() == "ld" or self:kind() == "sh" then
        if runtime:endswith("_static") then
            return "-static-libstdc++"
        end
    end
end

-- make the language flag
function nf_language(self, stdname)
    local cmaps = {
        ansi        = "-ansi"
    ,   c89         = "-std=c89"
    ,   gnu89       = "-std=gnu89"
    ,   c90         = "-std=c90"
    ,   gnu90       = "-std=gnu90"
    ,   c99         = "-std=c99"
    ,   gnu99       = "-std=gnu99"
    ,   c11         = "-std=c11"
    ,   gnu11       = "-std=gnu11"
    ,   c17         = "-std=c17"
    ,   gnu17       = "-std=gnu17"
    ,   c23         = {"-std=c23", "-std=c2x"}
    ,   gnu23       = {"-std=gnu23", "-std=gnu2x"}
    ,   clatest     = {"-std=c23", "-std=c2x", "-std=c17", "-std=c11", "-std=c99", "-std=c89", "-ansi"}
    ,   gnulatest   = {"-std=gnu23", "-std=gnu2x", "-std=gnu17", "-std=gnu11", "-std=gnu99", "-std=gnu89", "-ansi"}
    }
    local cxxmaps = {
        cxx98        = "-std=c++98"
    ,   gnuxx98      = "-std=gnu++98"
    ,   cxx03        = "-std=c++03"
    ,   gnuxx03      = "-std=gnu++03"
    ,   cxx11        = "-std=c++11"
    ,   gnuxx11      = "-std=gnu++11"
    ,   cxx14        = "-std=c++14"
    ,   gnuxx14      = "-std=gnu++14"
    ,   cxx17        = "-std=c++17"
    ,   gnuxx17      = "-std=gnu++17"
    ,   cxx1z        = "-std=c++1z"
    ,   gnuxx1z      = "-std=gnu++1z"
    ,   cxx20        = {"-std=c++20", "-std=c++2a"}
    ,   gnuxx20      = {"-std=gnu++20", "-std=gnu++2a"}
    ,   cxx2a        = "-std=c++2a"
    ,   gnuxx2a      = "-std=gnu++2a"
    ,   cxx23        = {"-std=c++23", "-std=c++2b"}
    ,   gnuxx23      = {"-std=gnu++23", "-std=gnu++2b"}
    ,   cxx2b        = "-std=c++2b"
    ,   gnuxx2b      = "-std=gnu++2b"
    ,   cxx2c        = "-std=c++2c"
    ,   gnuxx2c      = "-std=gnu++2c"
    ,   cxx26        = {"-std=c++26", "-std=c++2c"}
    ,   gnuxx26      = {"-std=gnu++26", "-std=gnu++2c"}
    ,   cxxlatest    = {"-std=c++26", "-std=c++2c", "-std=c++23", "-std=c++2b", "-std=c++20", "-std=c++2a",
                            "-std=c++17", "-std=c++14", "-std=c++11", "-std=c++1z", "-std=c++98"}
    ,   gnuxxlatest  = {"-std=gnu++26", "-std=gnu++2c", "-std=gnu++23", "-std=gnu++2b", "-std=gnu++20", "-std=gnu++2a",
                            "-std=gnu++17", "-std=gnu++14", "-std=gnu++11", "-std=gnu++1z", "-std=gnu++98"}
    }
    local cxxmaps2 = {}
    for k, v in pairs(cxxmaps) do
        cxxmaps2[k:gsub("xx", "++")] = v
    end
    table.join2(cxxmaps, cxxmaps2)

    local maps = cmaps
    if self:kind() == "cxx" then
        maps = cxxmaps
    end
    local result = maps[stdname]
    if type(result) == "table" then
        for _, v in ipairs(result) do
            if self:has_flags(v, "cxflags") then
                return v
            end
        end
    else
        return result
    end
end

-- make the define flag
function nf_define(self, macro)
    return {"-D" .. macro}
end

-- make the undefine flag
function nf_undefine(self, macro)
    return "-U" .. macro
end

-- make the includedir flag
function nf_includedir(self, dir)
    return {"-I" .. path.translate(dir)}
end

-- make the sysincludedir flag
function nf_sysincludedir(self, dir)
    return {"-isystem", path.translate(dir)}
end

-- make the force include flag
function nf_forceinclude(self, headerfile, opt)
    local target = opt.target
    local sourcekinds = target and target:extraconf("forceincludes", headerfile, "sourcekinds")
    if not sourcekinds or table.contains(table.wrap(sourcekinds), self:kind()) then
        return {"-include", headerfile}
    end
end

-- make the link flag
function nf_link(self, lib)
    if lib:endswith(".a") or lib:endswith(".so") or lib:endswith(".dylib") or lib:endswith(".lib") then
        return lib
    else
        return "-l" .. lib
    end
end

-- make the syslink flag
function nf_syslink(self, lib)
    return nf_link(self, lib)
end

-- make the link group flag
function nf_linkgroup(self, linkgroup, opt)
    local linkflags = {}
    for _, lib in ipairs(linkgroup) do
        table.insert(linkflags, nf_link(self, lib))
    end
    return linkflags
end

-- make the linkdir flag
function nf_linkdir(self, dir)
    return {"-L" .. path.translate(dir)}
end

-- make the rpathdir flag
function nf_rpathdir(self, dir, opt)
    -- FTLC only produces static executables.
end

-- make the exception flag
function nf_exception(self, exp)
    if exp == "none" or exp:startswith("no-") then
        return "-fno-exceptions"
    else
        return "-fexceptions"
    end
end

-- make the encoding flag
function nf_encoding(self, encoding)
    local kind
    local charset
    local splitinfo = encoding:split(":")
    if #splitinfo > 1 then
        kind = splitinfo[1]
        charset = splitinfo[2]
    else
        charset = encoding
    end
    local charsets = {
        ["utf-8"] = "UTF-8"
    ,   utf8      = "UTF-8"
    }
    local flags = {}
    charset = charsets[charset:lower()]
    if charset then
        if kind == "source" or not kind then
            table.insert(flags, "-finput-charset=" .. charset)
        end
        if kind == "target" or not kind then
            table.insert(flags, "-fexec-charset=" .. charset)
        end
    end
    if #flags > 0 then
        return flags
    end
end

-- add the special flags for the given source file of target
function add_sourceflags(self, sourcefile, fileconfig, target, targetkind)
    local sourcekind = fileconfig.sourcekind
    if sourcekind then
        local maps = {cc = "-x c", cxx = "-x c++"}
        return maps[sourcekind]
    end
end

-- make the link arguments list
function linkargv(self, objectfiles, targetkind, targetfile, flags, opt)
    if targetkind == "shared" then
        raise("ftlc toolchain does not support shared libraries: %s", targetfile)
    elseif targetkind ~= "binary" then
        raise("ftlc toolchain only supports binary targets, got target kind '%s': %s", targetkind, targetfile)
    end
    local argv = table.join("-o", targetfile, objectfiles, flags)
    return self:program(), argv
end

-- link the target file
function link(self, objectfiles, targetkind, targetfile, flags, opt)
    opt = opt or {}
    os.mkdir(path.directory(targetfile))
    local program, argv = linkargv(self, objectfiles, targetkind, targetfile, flags, opt)
    if option.get("verbose") then
        os.execv(program, argv, {envs = self:runenvs(), shell = opt.shell})
    else
        os.vrunv(program, argv, {envs = self:runenvs(), shell = opt.shell})
    end
end

-- make the compile arguments list
function compargv(self, sourcefile, objectfile, flags)
    return self:program(), table.join("-c", flags, "-o", objectfile, sourcefile)
end

-- compile the source file
function compile(self, sourcefile, objectfile, dependinfo, flags, opt)
    opt = opt or {}
    os.mkdir(path.directory(objectfile))

    local depfile = dependinfo and os.tmpfile() or nil
    try
    {
        function ()

            -- generate includes file
            local compflags = flags
            if depfile then
                -- Use -MD instead of -MMD: FTLC validates all header hashes at link time,
                -- including system headers, so they must be tracked as dependencies.
                compflags = table.join(compflags, "-MD", "-MF", depfile)
            end

            -- do compile
            local program, argv = compargv(self, sourcefile, objectfile, compflags)
            local outdata, errdata = os.iorunv(program, argv, {envs = self:runenvs(), shell = opt.shell})
            return (outdata or "") .. (errdata or "")
        end,
        catch
        {
            function (errors)

                -- try removing the old object file for forcing to rebuild this source file
                os.tryrm(objectfile)

                -- find the start line of error
                local lines = tostring(errors):split("\n")
                local start = 0
                for index, line in ipairs(lines) do
                    if line:find("error:", 1, true) then
                        start = index
                        break
                    end
                end

                -- get 16 lines of errors
                if start > 0 or not option.get("verbose") then
                    if start == 0 then start = 1 end
                    errors = table.concat(table.slice(lines, start, start + ((#lines - start > 16) and 16 or (#lines - start))), "\n")
                end

                -- raise compiling errors
                raise(errors)
            end
        },
        finally
        {
            function (ok, warnings)

                -- print some warnings
                if warnings and #warnings > 0 and policy.build_warnings(opt) then
                    progress.show_output("${color.warning}%s", table.concat(table.slice(warnings:split('\n'), 1, 8), '\n'))
                end

                -- generate the dependent includes
                if depfile and os.isfile(depfile) then
                    if dependinfo then
                        dependinfo.depfiles_format = "gcc"
                        dependinfo.depfiles = io.readfile(depfile, {continuation = "\\"})
                    end

                    -- remove the temporary dependent file
                    os.tryrm(depfile)
                end
            end
        }
    }
end
