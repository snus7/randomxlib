#!/usr/bin/env bash
# Builds a fully static RandomX miner binary on Debian/Ubuntu x86_64.
set -euo pipefail

sudo apt-get update
sudo apt-get install -y git build-essential cmake nlohmann-json3-dev libssl-dev

if [ ! -d RandomX ]; then
    git clone --depth 1 https://github.com/tevador/RandomX.git
fi

cd RandomX
mkdir -p build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make -j"$(nproc)"
cd ../..

set +e
g++ -O3 -march=x86-64-v2 -std=c++17 -static miner.cpp -o miner-static \
    -I RandomX/src RandomX/build/librandomx.a -lssl -lcrypto -lpthread -ldl \
    2> /tmp/rx-link.log
LINK_OK=$?
set -e

if [ $LINK_OK -ne 0 ]; then
    echo "Plain static link failed, checking for known missing OpenSSL static deps..."
    cat /tmp/rx-link.log

    EXTRA_LIBS=""
    APT_PKGS=""
    JENT_LIBDIR=""
    NEED_JENT=0

    # zlib and zstd have normal -dev packages with static libs
    if grep -qE "inflate|deflate|zError|uncompress|compress" /tmp/rx-link.log; then
        EXTRA_LIBS="$EXTRA_LIBS -lz"
        APT_PKGS="$APT_PKGS zlib1g-dev"
    fi
    if grep -q "ZSTD_" /tmp/rx-link.log; then
        EXTRA_LIBS="$EXTRA_LIBS -lzstd"
        APT_PKGS="$APT_PKGS libzstd-dev"
    fi
    # jitterentropy has no static -dev package on Debian/Ubuntu: build from source
    if grep -q "jent_" /tmp/rx-link.log; then
        EXTRA_LIBS="$EXTRA_LIBS -ljitterentropy"
        NEED_JENT=1
    fi

    if [ -z "$EXTRA_LIBS" ]; then
        echo "Link failed for an unrecognized reason - see /tmp/rx-link.log and paste it back for help."
        exit 1
    fi

    if [ -n "$APT_PKGS" ]; then
        echo "Installing: $APT_PKGS"
        sudo apt-get install -y $APT_PKGS
    fi

    if [ "$NEED_JENT" -eq 1 ]; then
        if [ ! -d jitterentropy-library ]; then
            git clone --depth 1 https://github.com/smuellerDD/jitterentropy-library.git
        fi
        make -C jitterentropy-library -j"$(nproc)"
        # Some versions only produce the shared lib; make the static one if missing
        if [ ! -f jitterentropy-library/libjitterentropy.a ]; then
            echo "libjitterentropy.a not produced by make, archiving objects manually..."
            ( cd jitterentropy-library && ar rcs libjitterentropy.a src/*.o )
        fi
        ls -l jitterentropy-library/libjitterentropy.a
        JENT_LIBDIR="-L$PWD/jitterentropy-library"
    fi

    echo "Retrying link with: $EXTRA_LIBS"
    # Order matters for static linking: -lssl -lcrypto must precede their deps
    g++ -O3 -march=x86-64-v2 -std=c++17 -static miner.cpp -o miner-static \
        -I RandomX/src RandomX/build/librandomx.a $JENT_LIBDIR \
        -lssl -lcrypto $EXTRA_LIBS -lpthread -ldl -lm
fi

echo "Built ./miner-static"
file ./miner-static
ldd ./miner-static || true   # should print "not a dynamic executable"
