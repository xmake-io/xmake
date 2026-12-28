import("core.base.text")

function test_table_column_width(t)
    local opt = {plain = true}
    t:are_equal(text.table({{"a", "b"}, width = {4}, sep = "|"}, opt), "a   |b\n")
    t:are_equal(text.table({{"a", "b"}, width = {{4, 8}}, align = {"r"}, sep = "|"}, opt), "   a|b\n")
    t:are_equal(text.table({{"long", "b"}, width = {{2, 8}}, sep = "|"}, opt), "long|b\n")
end
