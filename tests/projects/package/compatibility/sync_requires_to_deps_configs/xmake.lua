set_policy("package.sync_requires_to_deps", true)
set_policy("network.mode", "private")

option("case", {default = "inline"})
local case = get_config("case")

-- Dummy packages for the inline / non-inline config scenarios.
package("foo")
    add_versions("1.0.0", "")
    add_versions("1.1.0", "")
    add_configs("my_option", {description = "dummy boolean config", type = "boolean", default = false})
    on_install(function (package)
        print(">>>>> SYNC_REQUIRES_INSTALLED foo " .. package:version_str()
            .. " my_option=" .. tostring(package:config("my_option")) .. " <<<<<")
    end)
package_end()

package("bar")
    add_versions("1.0.0", "")
    add_deps("foo")
    on_install(function (package)
        local dep = package:dep("foo")
        print(">>>>> SYNC_REQUIRES_INSTALLED bar " .. package:version_str() .. " <<<<<")
        print(">>>>> SYNC_REQUIRES_DEP bar.foo " .. (dep and dep:version_str() or "nil")
            .. " my_option=" .. (dep and tostring(dep:config("my_option")) or "nil") .. " <<<<<")
    end)
package_end()

-- Dummy packages for the versionless require scenario. The versionless top-level
-- `package1` require must not override the version range package2 declares for
-- its `package1` dependency.
package("package1")
    add_versions("1.1.0", "")
    add_versions("1.2.0", "")
    on_install(function (package)
        print(">>>>> SYNC_REQUIRES_INSTALLED package1 " .. package:version_str() .. " <<<<<")
    end)
package_end()

package("package2")
    add_versions("1.0.0", "")
    on_load(function (package)
        package:add("deps", "package1 >=1.0.0 <1.2.0")
    end)
    on_install(function (package)
        local dep = package:dep("package1")
        print(">>>>> SYNC_REQUIRES_INSTALLED package2 " .. package:version_str() .. " <<<<<")
        print(">>>>> SYNC_REQUIRES_DEP package2.package1 " .. (dep and dep:version_str() or "nil") .. " <<<<<")
    end)
package_end()

if case == "inline" then
    add_requires("foo[my_option] 1.0.0", "bar 1.0.0")
elseif case == "non_inline" then
    add_requires("foo 1.0.0", {configs = {my_option = true}})
    add_requires("bar 1.0.0")
elseif case == "non_inline_version" then
    add_requires("foo", {version = "1.0.0", configs = {my_option = true}})
    add_requires("bar 1.0.0")
elseif case == "versionless_require" then
    add_requires("package1")
    add_requires("package2 1.0.0")
else
    -- Root description scope has no assert/raise interface; an unknown package
    -- name makes an invalid --case value fail loudly instead of silently.
    add_requires("invalid_sync_requires_to_deps_case_" .. tostring(case))
end
