module bar;

import foo;

namespace bar {
int value() { return foo::value() + 1; }
}
