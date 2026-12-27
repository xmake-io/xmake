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
-- @file        xmake.lua
--

toolchain("ftlc")
    set_kind("standalone")
    set_homepage("https://github.com/rysana-os/ftlc")
    set_description("FTLC C23/C++23 compiler")

    -- FTLC only links archives named lib<name>.a, even on Windows.
    set_formats("static", "lib$(name).a")

    set_toolset("cc",  "ftlc")
    set_toolset("cxx", "ftlc")
    set_toolset("ld",  "ftlc")
    set_toolset("sh",  "ftlc")
    set_toolset("ar",  "ar")

    on_check("check")

    on_load(function (toolchain)
        -- FTLC only links ftlc objects, so archives must be created by a GNU-compatible ar.
        if toolchain:is_plat("windows", "macosx") then
            toolchain:set("toolset", "ar", "llvm-ar", "ar")
        else
            toolchain:set("toolset", "ar", "ar", "llvm-ar")
        end
    end)
