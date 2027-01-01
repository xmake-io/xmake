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
-- @file        main.lua
--

-- imports
import("core.base.option")
import("core.base.semver")
import("lib.detect.find_tool")
import("private.action.require.impl.packagenv")
import("private.action.require.impl.install_packages")
import(".batchcmds")

-- get the makeself
function _get_makeself()

    -- enter the environments of makeself
    local oldenvs = packagenv.enter("makeself")

    -- find makeself
    local packages = {}
    local makeself = find_tool("makeself.sh")
    if not makeself then
        table.join2(packages, install_packages("makeself"))
    end

    -- enter the environments of installed packages
    for _, instance in ipairs(packages) do
        instance:envs_enter()
    end

    -- we need to force detect and flush detect cache after loading all environments
    if not makeself then
        makeself = find_tool("makeself.sh", {force = true})
    end
    assert(makeself, "makeself not found!")
    return makeself, oldenvs
end

-- get specvars
function _get_specvars(package)
    local specvars = table.clone(package:specvars())
    return specvars
end

-- match directory prefix at a path segment boundary and return the suffix
function _strip_prefix(filepath, prefix)
    local abs_filepath = path.normalize(path.absolute(filepath))
    local abs_prefix = path.normalize(path.absolute(prefix))
    if abs_filepath == abs_prefix then
        return ""
    end
    local sep = abs_prefix:sub(-1) == "/" and "" or "/"
    if abs_filepath:startswith(abs_prefix .. sep) then
        return "/" .. abs_filepath:sub(#abs_prefix + #sep + 1)
    end
end

-- translate build-machine paths into runtime base + literal suffix
function _translate_filepath(package, filepath)
    if filepath == "$PREFIX" then
        return "$PREFIX", ""
    elseif filepath:startswith("$PREFIX/") then
        return "$PREFIX", filepath:sub(#"$PREFIX" + 1)
    elseif filepath:startswith("$") then
        return "", filepath
    end
    local suffix = _strip_prefix(filepath, package:install_rootdir())
    if suffix then
        return "$PREFIX", suffix
    end
    suffix = _strip_prefix(filepath, package:sourcedir())
    if suffix then
        return "", "." .. suffix
    end
    suffix = _strip_prefix(filepath, os.projectdir())
    if suffix then
        return "", "." .. suffix
    end
    return "", filepath
end

-- quote a literal shell fragment without allowing any expansion
function _quote_shell_literal(text)
    if #text == 0 then
        return ""
    end
    if text:match("^[%w%._%-%/=:]+$") then
        return text
    end
    return "'" .. text:gsub("'", "'\\''") .. "'"
end

-- quote a (base, literal_suffix) pair for POSIX sh, expanding only trusted $PREFIX base
function _quote_path_parts(base, suffix)
    if base == "$PREFIX" then
        if #suffix == 0 then
            return "\"$PREFIX\""
        end
        return "\"$PREFIX\"" .. _quote_shell_literal(suffix)
    end
    if #suffix == 0 then
        return "''"
    end
    return _quote_shell_literal(suffix)
end

-- translate and shell-quote a path for filesystem commands in __setup__.sh
function _quote_filepath(package, filepath, extra_suffix)
    local base, suffix = _translate_filepath(package, filepath)
    if extra_suffix then
        if #suffix == 0 then
            suffix = "/" .. extra_suffix
        else
            suffix = path.join(suffix, extra_suffix)
        end
    end
    return _quote_path_parts(base, suffix)
end

-- quote a command argument for POSIX sh, expanding only standalone $PREFIX
function _quote_shell_arg(arg)
    local s = tostring(arg)
    if #s == 0 then
        return "''"
    end
    local parts = {}
    local lit = ""
    local pos = 1
    while pos <= #s do
        local startpos, endpos = s:find("$PREFIX", pos, true)
        if not startpos then
            lit = lit .. s:sub(pos)
            break
        end
        local nextchar = s:sub(endpos + 1, endpos + 1)
        if nextchar ~= "" and nextchar:match("^[%w_]$") then
            -- not a standalone $PREFIX token (e.g. $PREFIX_FOO), keep literal
            lit = lit .. s:sub(pos, endpos)
        else
            if startpos > pos then
                lit = lit .. s:sub(pos, startpos - 1)
            end
            if #lit > 0 then
                table.insert(parts, _quote_shell_literal(lit))
                lit = ""
            end
            table.insert(parts, "\"$PREFIX\"")
        end
        pos = endpos + 1
    end
    if #lit > 0 then
        table.insert(parts, _quote_shell_literal(lit))
    end
    return table.concat(parts)
end

-- write install command
function _write_installcmd(package, scriptfile, cmd)
    local opt = cmd.opt or {}
    local kind = cmd.kind
    if kind == "cp" then
        local srcfiles = os.files(cmd.srcpath)
        for _, srcfile in ipairs(srcfiles) do
            -- the destination is directory? append the filename
            local extra_suffix
            if #srcfiles > 1 or path.islastsep(cmd.dstpath) then
                if opt.rootdir then
                    extra_suffix = path.relative(srcfile, opt.rootdir)
                else
                    extra_suffix = path.filename(srcfile)
                end
            end
            scriptfile:print("cp -p %s %s", _quote_filepath(package, srcfile), _quote_filepath(package, cmd.dstpath, extra_suffix))
        end
    elseif kind == "rm" then
        scriptfile:print("rm -f %s", _quote_filepath(package, cmd.filepath))
    elseif kind == "rmdir" then
        scriptfile:print("rm -rf %s", _quote_filepath(package, cmd.dir))
    elseif kind == "mv" then
        scriptfile:print("mv %s %s", _quote_filepath(package, cmd.srcpath), _quote_filepath(package, cmd.dstpath))
    elseif kind == "cd" then
        scriptfile:print("cd %s", _quote_filepath(package, cmd.dir))
    elseif kind == "mkdir" then
        scriptfile:print("mkdir -p %s", _quote_filepath(package, cmd.dir))
    elseif cmd.program then
        local parts = {_quote_shell_arg(cmd.program)}
        for _, arg in ipairs(cmd.argv) do
            local quoted
            if path.instance_of(arg) then
                local base, suffix = _translate_filepath(package, arg:rawstr())
                quoted = _quote_path_parts(base, suffix)
            elseif type(arg) == "string" and not arg:startswith("$") then
                if path.is_absolute(arg) then
                    local base, suffix = _translate_filepath(package, arg)
                    quoted = _quote_path_parts(base, suffix)
                else
                    local suffix = _strip_prefix(arg, package:install_rootdir())
                    if suffix then
                        quoted = _quote_path_parts("$PREFIX", suffix)
                    else
                        quoted = _quote_shell_arg(arg)
                    end
                end
            else
                quoted = _quote_shell_arg(arg)
            end
            table.insert(parts, quoted)
        end
        scriptfile:print("%s", table.concat(parts, " "))
    end
end

-- write install commands
function _write_installcmds(package, scriptfile, cmds)
    for _, cmd in ipairs(cmds) do
        _write_installcmd(package, scriptfile, cmd)
    end
end

-- pack runself package
function _pack_runself(makeself, package)

    -- install the initial specfile
    local specfile = path.join(package:builddir(), package:basename() .. ".lsm")
    if not os.isfile(specfile) then
        local specfile_template = package:get("specfile") or path.join(os.programdir(), "scripts", "xpack", "runself", "makeself.lsm")
        os.cp(specfile_template, specfile, {writeable = true})
    end

    -- replace variables in specfile
    local specvars = _get_specvars(package)
    local pattern = package:extraconf("specfile", "pattern") or "%${([^\n]-)}"
    local specvars_names = {}
    local specvars_values = {}
    io.gsub(specfile, "(" .. pattern .. ")", function(_, name)
        table.insert(specvars_names, name)
    end)
    for _, name in ipairs(specvars_names) do
        local name = name:trim()
        if specvars_values[name] == nil then
            local value = specvars[name]
            if type(value) == "function" then
                value = value()
            end
            if value ~= nil then
                dprint("  > replace %s -> %s", name, value)
            end
            if type(value) == "table" then
                dprint("invalid variable value", value)
            end
            specvars_values[name] = value
        end
    end
    io.gsub(specfile, "(" .. pattern .. ")", function(_, name)
        name = name:trim()
        return specvars_values[name]
    end)

    -- archive source files
    local srcfiles, dstfiles = package:sourcefiles()
    for idx, srcfile in ipairs(srcfiles) do
        os.vcp(srcfile, dstfiles[idx])
    end
    for _, component in table.orderpairs(package:components()) do
        if component:get("default") ~= false then
            local srcfiles, dstfiles = component:sourcefiles()
            for idx, srcfile in ipairs(srcfiles) do
                os.vcp(srcfile, dstfiles[idx])
            end
        end
    end

    -- generate the setup.sh script
    local sourcedir = package:sourcedir()
    local setupfile = path.join(sourcedir, "__setup__.sh")
    os.cp(path.join(os.programdir(), "scripts", "xpack", "runself", "setup.sh"), setupfile)
    local scriptfile = io.open(setupfile, "a+")
    if scriptfile then
        _write_installcmds(package, scriptfile, batchcmds.get_installcmds(package):cmds())
        for _, component in table.orderpairs(package:components()) do
            if component:get("default") ~= false then
                _write_installcmds(package, scriptfile, batchcmds.get_installcmds(component):cmds())
            end
        end
        scriptfile:close()
    end

    -- make package
    os.vrunv(makeself, {"--gzip", "--sha256", "--lsm", specfile,
        sourcedir, package:outputfile(), package:basename(), "./__setup__.sh"})
end

function main(package)

    if is_subhost("windows") then
        return
    end

    cprint("packing %s", package:outputfile())

    -- get makeself
    local makeself, oldenvs = _get_makeself()

    -- pack runself package
    _pack_runself(makeself.program, package)

    -- done
    os.setenvs(oldenvs)
end
