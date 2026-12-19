#!/usr/bin/env bash
# Builds RandomX and the custom miner on Debian/Ubuntu x86_64.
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

g++ -O3 -march=native -std=c++17 miner.cpp -o miner \
    -I RandomX/src RandomX/build/librandomx.a -lpthread

echo "Built ./miner"
echo "Run: ./miner <pool_host> <pool_port> <wallet_address> [threads] [password]"
