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
-- @file        find_python3.lua
--

-- imports
import("lib.detect.find_program")
import("lib.detect.find_programver")

-- get python version
function _get_version(program, opt)
    local ver_opt = table.clone(opt)
    ver_opt.command = function ()
        local outs, errs = os.iorunv(program, {"--version"}, {envs = opt.envs})
        return ((outs or "") .. (errs or "")):trim()
    end
    return find_programver(program, ver_opt)
end

-- find python3 from windows registry
function _find_from_registry(opt)
    local paths = {}
    local keys = try {function () return winos.registry_keys("HKEY_CURRENT_USER\\SOFTWARE\\Python\\PythonCore\\3.*\\InstallPath") end}
    for _, key in ipairs(keys) do
        local value = try {function () return winos.registry_query(key .. ";ExecutablePath") end}
        if value and os.isfile(value) then
            table.insert(paths, value)
        end
    end
    if #paths > 0 then
        local reg_opt = table.clone(opt)
        reg_opt.paths = paths
        reg_opt.force = true
        return find_program("python3", reg_opt)
    end
end

-- find python
--
-- @param opt  the arguments, e.g. {version = true}
--
-- @return     program, version
--
-- @code
--
-- local python = find_python3()
-- local python, version = find_python3({version = true})
--
-- @endcode
--
function main(opt)

    -- init options
    opt = opt or {}

    -- find program from user paths and PATH first
    local version = nil
    local program = find_program(opt.program or "python3", opt)
    if not program and not opt.program then
        program = find_program("python", opt)
        if program then
            version = _get_version(program, opt)
            if not (version and version:startswith("3.")) then
                program = nil
                version = nil
            end
        end
    end

    -- fallback to windows registry
    if not program and not opt.program and is_host("windows") and opt.system ~= false then
        program = _find_from_registry(opt)
    end

    -- find program version
    if program and not version and opt.version then
        version = _get_version(program, opt)
    end

    -- check version
    if version and not version:startswith("3.") then
        return
    end
    return program, version
end
