add_rules("mode.release", "mode.debug")
set_languages("c++20")
set_policy("build.c++.modules", true)
set_policy("package.install_locally", true)

add_repositories("my-repo my-repo")
add_requires("bar")

target("packages-deps")
    set_kind("binary")
    add_files("src/*.cpp")
    add_packages("bar")
