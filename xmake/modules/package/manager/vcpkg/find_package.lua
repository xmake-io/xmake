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
-- @file        find_package.lua
--

-- imports
import("lib.detect.find_file")
import("lib.detect.find_tool")
import("core.base.option")
import("core.project.config")
import("core.project.target")
import("detect.sdks.find_vcpkgdir")
import("package.manager.vcpkg.configurations")
import("package.manager.vcpkg.utils", {alias = "vcpkg_utils"})
import("package.manager.pkgconfig.find_package", {alias = "find_package_from_pkgconfig"})
import("rules.c++.modules.support", {rootdir = os.programdir(), alias = "module_support"})

-- extract required features from both package name and configs.features.
function _required_features(name, configs)
    local features = {}
    local features_str = name:match("%[(.-)%]")
    if features_str then
        for _, feature in ipairs(features_str:split(",", {plain = true})) do
            local feature = feature:trim()
            if #feature > 0 then
                table.insert(features, feature)
            end
        end
    end
    for _, feature in ipairs(table.wrap(configs and configs.features)) do
        local feature = tostring(feature):trim()
        if #feature > 0 then
            table.insert(features, feature)
        end
    end
    features = table.unique(features)
    if #features > 0 then
        return features
    end
end

-- we iterate over each pkgconfig file to extract the required data
function _find_package_from_pkgconfig(pkgconfig_files, opt)
    opt = opt or {}
    local foundpc = false
    local result = {includedirs = {}, linkdirs = {}, links = {}}
    for _, pkgconfig_file in ipairs(pkgconfig_files) do
        local pkgconfig_dir = path.join(opt.installdir, path.directory(pkgconfig_file))
        local pkgconfig_name = path.basename(pkgconfig_file)
        local pcresult = find_package_from_pkgconfig(pkgconfig_name, {configdirs = pkgconfig_dir, linkdirs = opt.linkdirs})

        -- the pkgconfig file has been parse successfully
        if pcresult then
            for _, includedir in ipairs(pcresult.includedirs) do
                table.insert(result.includedirs, includedir)
            end
            for _, linkdir in ipairs(pcresult.linkdirs) do
                table.insert(result.linkdirs, linkdir)
            end
            for _, link in ipairs(pcresult.links) do
                table.insert(result.links, link)
            end
            -- version should be the same if a pacman package contains multiples .pc
            result.version = pcresult.version
            foundpc = true
        end
    end

    if foundpc == true then
        result.includedirs = table.unique(result.includedirs)
        result.linkdirs = table.unique(result.linkdirs)
        result.links = table.reverse_unique(result.links)
        return result
    end
end

function _get_package_info(name, triplet, infodirs, arch, plat, mode)
    -- find the package info file, e.g. zlib_1.2.11-3_x86-windows[-static].list
    local infofile = find_file(format("%s_*_%s.list", name, triplet), infodirs)
    if not infofile then
        return
    end
    local installdir = path.directory(path.directory(path.directory(infofile)))

    -- save includedirs, linkdirs, links and module interfaces
    local result = nil
    local pkgconfig_files = {}
    local modulefiles = {}
    local includeprefix = triplet .. "/include/"
    local moduleprefix = triplet .. "/modules/"
    local info = io.readfile(infofile)
    if info then
        for _, line in ipairs(info:split('\n')) do
            local line = line:trim()
            -- Ports share a prefix. Use the owning port's file list and preserve path case.
            -- @see https://github.com/xmake-io/xmake/issues/7944
            if (line:startswith(includeprefix) or line:startswith(moduleprefix)) and module_support.has_module_extension(line) then
                table.insert(modulefiles, path.join(installdir, line))
            end
            if plat == "windows" then
                line = line:lower()
            end

            -- get pkgconfig files
            if line:find(triplet .. (mode == "debug" and "/debug" or "") .. "/lib/pkgconfig/", 1, true) and line:endswith(".pc") then
                table.insert(pkgconfig_files, line)
            end

            -- get includedirs
            if line:endswith("/include/") then
                result = result or {}
                result.includedirs = result.includedirs or {}
                table.insert(result.includedirs, path.join(installdir, line))
            end

            -- get linkdirs and links
            if (plat == "windows" and line:endswith(".lib")) or line:endswith(".a") or line:endswith(".so") then
                if line:find(triplet .. (mode == "debug" and "/debug" or "") .. "/lib/", 1, true) then
                    result = result or {}
                    result.links = result.links or {}
                    result.linkdirs = result.linkdirs or {}
                    result.libfiles = result.libfiles or {}
                    table.insert(result.linkdirs, path.join(installdir, path.directory(line)))
                    table.insert(result.links, target.linkname(path.filename(line), {plat = plat}))
                    table.insert(result.libfiles, path.join(installdir, path.directory(line), path.filename(line)))
                end
            end

            -- add shared library directory (/bin/) to linkdirs for running with PATH on windows
            if plat == "windows" and line:endswith(".dll") then
                if line:find(plat .. (mode == "debug" and "/debug" or "") .. "/bin/", 1, true) then
                    result = result or {}
                    result.linkdirs = result.linkdirs or {}
                    result.libfiles = result.libfiles or {}
                    table.insert(result.linkdirs, path.join(installdir, path.directory(line)))
                    table.insert(result.libfiles, path.join(installdir, path.directory(line), path.filename(line)))
                end
            end
        end
    end

    -- find result from pkgconfig first
    if #pkgconfig_files > 0 then
        local pkgconfig_result = _find_package_from_pkgconfig(pkgconfig_files, {installdir = installdir, linkdirs = result and result.linkdirs})
        if pkgconfig_result then
            result = pkgconfig_result
        end
    end

    if #modulefiles > 0 then
        result = result or {}
        result.__cxx_module_files = modulefiles
    end
    return result
end

function _find_package(vcpkg, vcpkgdir, name, opt)

    -- get configs
    local configs = opt.configs or {}

    -- is need manifest mode?
    local manifest_mode = vcpkg_utils.need_manifest(opt)

    -- manifest mode requires installdir to run vcpkg commands in the context of the manifest
    if manifest_mode and not opt.installdir then
        raise("installdir is required for manifest mode!")
    end

    -- extract required features from both package name and configs.features.
    local required_features = _required_features(name, configs)

    -- fix name, e.g. ffmpeg[x264] as ffmpeg
    -- @see https://github.com/xmake-io/xmake/issues/925
    name = name:gsub("%[.-%]", "")

    -- init triplet
    local arch = opt.arch
    local plat = opt.plat
    local mode = opt.mode
    plat = configurations.plat(plat)
    arch = configurations.arch(arch)
    local triplet = configurations.triplet(configs, plat, arch)

    -- get the vcpkg info directories
    local infodirs = {}
	if manifest_mode then
        table.join2(infodirs, path.join(opt.installdir, "vcpkg_installed", "vcpkg", "info"))
    else
        table.join2(infodirs, path.join(vcpkgdir, "installed", "vcpkg", "info"))
	end

    -- find the package info file, e.g. zlib_1.2.11-3_x86-windows[-static].list
    local infofile = find_file(format("%s_*_%s.list", name, triplet), infodirs)
    if not infofile then
        return
    end

    -- check that required features are installed
    -- @see https://github.com/xmake-io/xmake/issues/7388
    if required_features and not vcpkg_utils.has_installed_features(vcpkg, name, triplet, required_features, opt) then
        return
    end

    -- find dependency package
    -- pass features to depend-info to get the complete dependency tree
    -- e.g. curl[mbedtls] needs mbedtls libraries
    -- @see https://github.com/xmake-io/xmake/issues/7388
    local depend_name = name
    if required_features then
        depend_name = name .. "[" .. table.concat(required_features, ",") .. "]"
    end
    local argv = {"depend-info", depend_name, "--sort=reverse", "--triplet=" .. triplet}

    -- pass feature flags to depend-info when in manifest mode, otherwise depend-info will not show the complete dependency tree with features
    if manifest_mode then
        table.insert(argv, 1, "--feature-flags=versions")
    end

    local _, dependinfo = try { function () return os.iorunv(vcpkg, argv, {curdir = manifest_mode and opt.installdir or vcpkg_utils.classic_curdir()}) end }
    if manifest_mode and not dependinfo then
        -- fallback: in manifest mode vcpkg rejects the package name as a positional argument, so
        -- drop it and query the manifest's dependency tree instead.
        -- see https://github.com/microsoft/vcpkg-tool/pull/1909
        table.remove(argv, 3)
        _, dependinfo = try { function () return os.iorunv(vcpkg, argv, {curdir = opt.installdir}) end }
    end

    -- collect the packages to read info from: always the main package (its .list file was found
    -- above, so it is known-installed), plus any transitive dependencies reported by depend-info.
    -- this keeps resolution working even when depend-info fails, e.g. a project-owned vcpkg.json
    -- puts vcpkg in manifest mode and it rejects arguments; only transitive deps are then missing.
    -- @see https://github.com/xmake-io/xmake/issues/7660
    local packagenames = {name}
    if dependinfo then
        for _, line in ipairs(dependinfo:split("\n", {plain = true})) do
            if not line:startswith("vcpkg-") then
                local packagename = line:match("^([^%[:]+)[^:]*:")
                if packagename then
                    table.insert(packagenames, packagename)
                end
            end
        end
    end

    local result = nil
    for _, packagename in ipairs(table.unique(packagenames)) do
        local dependencyresult = _get_package_info(packagename, triplet, infodirs, arch, plat, mode)
        if dependencyresult then
            result = result or {}
            for key, dependencylist in pairs(dependencyresult) do
                result[key] = result[key] or {}
                table.join2(result[key], dependencylist)
            end
        end
    end

    -- save version
    if result then
        local infoname = path.basename(infofile)
        local prefix = name
        -- name maybe contains lua pattern characters, we need escape it. e.g. `-`
        prefix = prefix:gsub("([%+%.%-%^%$%(%)%%])", "%%%1")
        result.version = infoname:match(prefix .. "_(%d+%.?%d*%.?%d*.-)_" .. arch)
        if not result.version then
            result.version = infoname:match(prefix .. "_(%d+%.?%d*%.-)_" .. arch)
        end
    end

    -- remove repeat
    if result then
        for k, v in pairs(result) do
            if k == "links" or k == "syslinks" or k == "frameworks" then
                result[k] = table.unwrap(table.reverse_unique(v))
            else
                result[k] = table.unwrap(table.unique(v))
            end
        end
    end
    return result
end

-- find package from the vcpkg package manager
--
-- @param name  the package name, e.g. zlib, pcre
-- @param opt   the options, e.g. {verbose = true)
--
function main(name, opt)
    opt = opt or {}
    local vcpkgdir = find_vcpkgdir()
    if not vcpkgdir then

        -- we need show warning if we do not try finding package and vcpkg root directory not found.
        if not opt.try then
            wprint("vcpkg root directory not found, maybe you need set $VCPKG_ROOT!")
        end
        return
    end

    -- attempt to find vcpkg
    local vcpkg = find_tool("vcpkg")
    if not vcpkg then
        raise("vcpkg not found!")
    end

    -- do find package
    return _find_package(vcpkg.program, vcpkgdir, name, opt)
end
