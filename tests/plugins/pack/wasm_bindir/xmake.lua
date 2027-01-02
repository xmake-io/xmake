includes("@builtin/xpack")

target("web")
    set_kind("binary")
    set_filename("web.html")

xpack("website")
    set_formats("zip")
    set_prefixdir("site")
    set_bindir(".")
    add_targets("web")
