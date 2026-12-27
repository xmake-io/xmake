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
-- @file        check.lua
--

import("lib.detect.find_tool")
import("core.platform.platform")

local _archs = {
    x86_64  = "x86_64",
    x64     = "x86_64",
    amd64   = "x86_64",
    arm64   = "arm64",
    aarch64 = "arm64",
    x86     = "x86",
    i386    = "x86",
    i686    = "x86"
}

local _triple_plats = {
    {plat = "linux", patterns = {"linux"}},
    {plat = "windows", patterns = {"mingw", "windows", "w64", "msvc"}},
    {plat = "macosx", patterns = {"apple", "darwin", "macos"}}
}

local _plats = {
    linux   = "linux",
    windows = "windows",
    mingw   = "windows",
    msys    = "windows",
    cygwin  = "windows",
    macosx  = "macosx",
    macos   = "macosx",
    darwin  = "macosx"
}

local _supported = {
    linux   = {x86_64 = true, arm64 = true},
    windows = {x86_64 = true},
    macosx  = {arm64 = true}
}

-- normalize the architecture name
function _normalize_arch(arch)
    return arch and _archs[arch:lower()]
end

-- normalize the platform name
function _normalize_plat(plat)
    return plat and _plats[plat:lower()]
end

-- match the target platform from the triple
function _match_triple_plat(triple)
    for _, item in ipairs(_triple_plats) do
        for _, pattern in ipairs(item.patterns) do
            if triple:find(pattern, 1, true) then
                return item.plat
            end
        end
    end
end

-- check whether the FTLC target triple matches the xmake target
function _check_triple(toolchain, triple)
    triple = triple:lower()
    local arch = _normalize_arch(triple:split("%-")[1])
    local plat = _match_triple_plat(triple)
    if not plat or not arch or not _supported[plat] or not _supported[plat][arch] then
        raise("ftlc toolchain: %s reports unsupported target '%s'", toolchain:bindir() or "ftlc", triple)
    end

    local target_arch = toolchain:arch()
    local normalized_arch = _normalize_arch(target_arch)
    if target_arch and not normalized_arch then
        raise("ftlc toolchain does not support arch '%s'", target_arch)
    end
    local target_plat = platform.os(toolchain:plat(), target_arch)
    target_plat = _normalize_plat(target_plat) or target_plat
    if (normalized_arch and normalized_arch ~= arch) or (target_plat and target_plat ~= plat) then
        raise("ftlc toolchain mismatch: target binary reports '%s', but xmake is targeting %s/%s; use an ftlc binary built for this target",
            triple, toolchain:plat(), target_arch)
    end
end

-- check the ftlc toolchain
function main(toolchain)
    local paths = {}
    for _, package in ipairs(toolchain:packages()) do
        local installdir = package:installdir()
        if installdir then
            table.insert(paths, path.join(installdir, "bin"))
            table.insert(paths, path.join(installdir, "build", "bin"))
        end
    end
    local bindir = toolchain:bindir()
    if bindir then
        table.insert(paths, bindir)
    end
    local sdkdir = toolchain:sdkdir()
    if sdkdir then
        table.insert(paths, path.join(sdkdir, "bin"))
        table.insert(paths, sdkdir)
    end

    local ftlc = find_tool("ftlc", {
        paths = paths,
        force = true,
        version = true,
        arch = toolchain:arch(),
        plat = toolchain:plat()
    })
    if not ftlc then
        return
    end

    local triple
    try
    {
        function ()
            triple = os.iorunv(ftlc.program, {"-dumpmachine"}):trim()
        end,
        catch
        {
            function (errors)
                raise("ftlc toolchain: failed to query target from %s: %s", ftlc.program, tostring(errors))
            end
        }
    }
    if os.isfile(ftlc.program) then
        toolchain:config_set("bindir", path.directory(ftlc.program))
    end
    _check_triple(toolchain, triple)
    return true
end
