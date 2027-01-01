add_rules("mode.release", "mode.debug")
set_languages("c++20")
set_policy("build.c++.modules", true)

target("foo")
    set_kind("static")
    add_files("foo.mpp", {public = true})
    add_files("foo.cpp")
