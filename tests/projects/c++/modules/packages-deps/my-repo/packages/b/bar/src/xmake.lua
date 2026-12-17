add_rules("mode.release", "mode.debug")
set_languages("c++20")
set_policy("build.c++.modules", true)

add_requires("foo")

target("bar")
    set_kind("static")
    add_files("bar.mpp", {public = true})
    add_files("bar.cpp")
    add_packages("foo")
