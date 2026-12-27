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
-- @file        find_ftlc.lua
--

import("core.project.config")
import("core.platform.platform")
import("lib.detect.find_program")
import("lib.detect.find_programver")

-- FTLC ships one binary per target, e.g. ftlc-x64-linux or ftlc-x64-windows.exe.
-- Prefer the binary matching the requested target and fall back to the generic name.
function _candidate_names(opt)
    local names = {}
    local toolchain = opt.toolchain
    local arch = opt.arch or (toolchain and toolchain:arch()) or config.get("arch") or os.arch()
    local plat = opt.plat or (toolchain and toolchain:plat()) or config.get("plat") or os.host()
    plat = platform.os(plat, arch) or plat
    local ftlc_arch
    if arch == "x86_64" or arch == "x64" or arch == "amd64" then
        ftlc_arch = "x64"
    elseif arch == "arm64" or arch == "aarch64" then
        ftlc_arch = "a64"
    end
    local ftlc_plat
    if plat == "windows" or plat == "mingw" or plat == "msys" or plat == "cygwin" then
        ftlc_plat = "windows"
    elseif plat == "linux" then
        ftlc_plat = "linux"
    elseif plat == "macosx" or plat == "macos" then
        ftlc_plat = "macos"
    end
    if ftlc_arch and ftlc_plat then
        table.insert(names, "ftlc-" .. ftlc_arch .. "-" .. ftlc_plat)
    end
    table.insert(names, "ftlc")
    return names
end

-- is the generic tool name used by toolchain toolset?
function _is_generic_toolname(program)
    if not program or program:find("[/\\]") then
        return false
    end
    return path.filename(program):lower():gsub("%.exe$", "") == "ftlc"
end

-- find ftlc
--
-- @param opt   the argument options, e.g. {version = true}
--
-- @return      program, version
--
function main(opt)
    opt         = opt or {}
    opt.check   = opt.check or "--version"
    opt.command = opt.command or "--version"
    opt.parse   = opt.parse or function (output)
        if output then
            return output:match("ftlc%s+([%w%.%-]+)")
        end
    end

    local program
    if opt.program and not _is_generic_toolname(opt.program) then
        program = find_program(opt.program, opt)
    else
        for _, name in ipairs(_candidate_names(opt)) do
            program = find_program(name, opt)
            if program then
                break
            end
        end
    end

    local version = nil
    if program and opt.version then
        version = find_programver(program, opt)
    end
    return program, version
end
