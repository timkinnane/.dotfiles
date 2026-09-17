# https://icu.unicode.org/home
# Do stuff in C and C++ with Unicode support
# Required for some open source compilers, i.e. Postgres
# - `brew info icu4c`
# - export PATH=/opt/homebrew/opt/icu4c/sbin:$PATH
export LDFLAGS="${LDFLAGS} -L/opt/homebrew/opt/icu4c/lib"
export CPPFLAGS="${CPPFLAGS} -I/opt/homebrew/opt/icu4c/include"
export PKG_CONFIG_PATH="/opt/homebrew/bin/pkg-config:$(brew --prefix icu4c)/lib/pkgconfig:$(brew --prefix curl)/lib/pkgconfig:$(brew --prefix zlib)/lib/pkgconfig"
