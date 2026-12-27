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
-- @file        has_flags.lua
--

-- is linker?
function _islinker(flags, opt)

    -- the flags is "-Wl,<arg>" or "-Xlinker <arg>"?
    local flags_str = table.concat(flags, " ")
    if flags_str:startswith("-Wl,") or flags_str:startswith("-Xlinker ") then
        return true
    end

    -- the tool kind is ld or sh?
    local toolkind = opt.toolkind or ""
    return toolkind == "ld" or toolkind == "sh" or toolkind:endswith("ld") or toolkind:endswith("sh")
end

-- get extension
function _get_extension(opt)
    if opt.toolkind == "cxx" or opt.flagkind == "cxxflags" then
        return ".cpp"
    end
    return ".c"
end

-- try running
function _try_running(program, argv, opt)
    local errors = nil
    local result = try
    {
        function ()
            os.runv(program, argv, {envs = opt.envs})
            return true
        end,
        catch
        {
            function (errs)
                errors = (errs or ""):trim()
            end
        }
    }
    return result, errors
end

-- has_flags(flags)?
--
-- @param opt   the argument options, e.g. {toolname = "", program = "", programver = "", toolkind = "[cc|cxx|ld|sh]"}
--
-- @return      true or false
--
function main(flags, opt)
    opt = opt or {}
    local islinker = _islinker(flags, opt)

    -- make an stub source file
    local snippet = opt.snippet or "int main(void) { return 0; }\n"
    local extension = _get_extension(opt)
    local sourcefile = os.tmpfile("ftlc_has_flags:" .. (extension == ".cpp" and "cpp" or "c")) .. extension
    if not os.isfile(sourcefile) then
        io.writefile(sourcefile, snippet)
    end

    local tmpfile = os.tmpfile()
    os.tryrm(tmpfile)
    local outputfile = tmpfile .. (islinker and (is_host("windows") and ".exe" or ".out")
                                           or (is_host("windows") and ".obj" or ".o"))

    local argv
    if islinker then
        -- FTLC rejects prebuilt objects, so check linker flags by linking a source file directly.
        argv = table.join(flags, "-o", outputfile, sourcefile)
    else
        -- FTLC does not support -S on all targets (for example Windows),
        -- so probe flags with a single-file -c compilation.
        argv = table.join(flags, "-c", "-o", outputfile, sourcefile)
    end

    local result, errors = _try_running(opt.program, argv, opt)
    os.tryrm(outputfile)
    return result or false, errors
end
