set_languages("c++latest")

add_requires("vcpkg::vulkan")

target("vcpkg_modules")
    set_kind("binary")
    add_files("src/main.cpp")
    add_packages("vcpkg::vulkan")
    set_policy("build.c++.modules", true)
