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

-- define toolchain
toolchain("nasm")

    -- set homepage
    set_homepage("https://www.nasm.us/")
    set_description("NASM Assembler")

    -- set toolset
    set_toolset("as", "nasm")

    -- on check
    on_check(function (toolchain)
        import("lib.detect.find_tool")
        import("core.project.project")

        -- find nasm from the given packages, e.g. set_toolchains("nasm@nasm")
        for _, package in ipairs(toolchain:packages()) do
            local installdir = package:installdir()
            if installdir then
                local bindir = path.join(installdir, "bin")
                local nasm = find_tool("nasm", {program = path.join(bindir, is_host("windows") and "nasm.exe" or "nasm")})
                if nasm then
                    toolchain:config_set("bindir", bindir)
                    return nasm
                end
            end
        end

        -- find nasm from the system
        local nasm = find_tool("nasm", {cachekey = "nasm_toolchain"})
        if nasm then
            return nasm
        end

        -- it may be provided by add_requires("nasm") and add_packages("nasm"),
        -- but the platform toolchains are checked before installing packages.
        for _, require_str in ipairs(project.requires_str()) do
            if require_str:split("%s")[1] == "nasm" then
                return true
            end
        end
    end)

    -- on load
    on_load(function (toolchain)
        local asflags = "" -- maybe 16bits if no flags
        if toolchain:is_plat("macosx", "iphoneos", "watchos", "appletvos", "applexros") then
            if toolchain:is_arch("x86_64") then
                asflags = "-f macho64"
            elseif toolchain:is_arch("i386") then
                asflags = "-f macho32"
            end
        elseif toolchain:is_plat("windows", "mingw", "msys", "cygwin") then
            if toolchain:is_arch("x64", "x86_64") then
                asflags = "-f win64"
            elseif toolchain:is_arch("x86", "i386") then
                asflags = "-f win32"
            end
        else
            -- use elf for the other platforms, e.g. linux, android, cross and the custom bare-metal platforms
            if toolchain:is_arch("x86_64", "x64") then
                asflags = "-f elf64"
            elseif toolchain:is_arch("i386", "x86") then
                asflags = "-f elf32"
            end
        end
        toolchain:add("nasm.asflags", asflags)
    end)
