set_policy("build.warning", true)
set_policy("build.ccache", true)

target("flags")
    set_kind("binary")
    add_files("src/main.cpp")
    set_warnings("everything")
    set_fpmodels("fast")
    set_runtimes("stdc++_static")
