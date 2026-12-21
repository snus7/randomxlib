#!/usr/bin/env bash
set -euo pipefail

sudo apt-get update
sudo apt-get install -y git build-essential cmake nlohmann-json3-dev

if [ ! -d RandomX ]; then
    git clone --depth 1 https://github.com/tevador/RandomX.git
fi

cd RandomX
mkdir -p build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make -j"$(nproc)"
cd ../..
g++ -O3 -march=x86-64-v2 -std=c++17 -static miner.cpp -o miner \
    -I RandomX/src RandomX/build/librandomx.a -lpthread -ldl

chmod +x miner

echo "Built ./miner"
file ./miner
ldd ./miner || true 
