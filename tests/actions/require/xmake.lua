set_policy("network.mode", "private")

package("foo")
    on_fetch(function (package)
        return {ldflags = {"-Wl,--export-dynamic", "-pthread"}}
    end)
package_end()

package("bar")
    on_fetch(function (package)
        return {ldflags = " -Wl,--start-group -lz -Wl,--end-group"}
    end)
package_end()

package("baz")
    on_fetch(function (package)
        return {ldflags = {"-pthread", "", {"-Xlinker", "--export-dynamic"}}}
    end)
package_end()

add_requires("foo", "bar", "baz")
