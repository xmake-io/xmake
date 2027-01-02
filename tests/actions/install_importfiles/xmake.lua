target("foo")
    set_kind("static")
    add_files("src/foo.c")
    add_rules("utils.install.pkgconfig_importfiles")

target("bar")
    set_kind("static")
    add_files("src/foo.c")
    set_prefixdir("/", {libdir = "lib64"})
    after_install(function (target)
        local installdir = target:installdir()
        import("target.action.install.pkgconfig_importfiles")(target, {libdir = "share",
            linkdirs = {path.join(installdir, "lib64"), path.join(installdir, "lib")}})
    end)
