CXX ?= c++
CXXFLAGS ?= -std=c++17 -O3 -ffp-contract=off -Wall -Wextra -pthread
WORKERS ?= 4
LIMIT ?= 48
H ?= 74

.PHONY: all test bound verify fit export interval verify-interval diagram
all: build/train build/solve build/distill build/independent build/interval

build:
	mkdir -p build

build/%: src/%.cpp src/model.hpp src/dense.hpp src/canonical.hpp | build
	$(CXX) $(CXXFLAGS) $< -o $@

build/independent: tests/independent.cpp | build
	$(CXX) $(CXXFLAGS) $< -o $@

bound: build/solve
	./build/solve $(LIMIT) $(WORKERS)

verify: build/solve build/independent
	./build/solve $(LIMIT) $(WORKERS) > build/bound.log
	./build/independent $(LIMIT) $(WORKERS) > build/independent.log
	tail -2 build/bound.log > build/bound.txt
	tail -2 build/independent.log > build/independent.txt
	diff -u build/bound.txt build/independent.txt
	cat build/bound.txt

fit: build/train build/solve build/distill
	./build/train 4000000 build/td.bin
	./build/solve 48 $(WORKERS) build/td.bin build/dense.bin
	./build/distill 48 build/dense.bin 1.25e-8 build/policy.bin

export:
	python3 build.py
	cp build/player.wasm models/player.wasm

test: build/solve build/independent build/interval
	python3 tests/interval.py test 8 $(WORKERS)
	node tests/test.cjs
	$(MAKE) verify LIMIT=24
	grep -q '62464161288 / 1572864000' build/bound.txt

build/paired: tests/paired.cpp src/player.cpp src/dense.hpp src/model.hpp src/canonical.hpp models/policy.bin | build
	$(CXX) $(CXXFLAGS) -DPOLICY_SIZE=$$(( $$(wc -c < models/policy.bin) / 8 )) $< -o $@

interval: build/interval
	python3 tests/interval.py compute $(H) $(WORKERS)

verify-interval: build/interval build/independent
	python3 tests/interval.py verify $(H) $(WORKERS)

diagram:
	python3 docs/draw.py

.PHONY: formal formal-data
formal:
	python3 formal/check.py

# Expensive reproducibility test, separate from checking the Lean proof.
formal-data: build/interval
	./build/interval 74 $(WORKERS) lower --opening > build/export-lower.log
	./build/interval 74 $(WORKERS) upper --opening > build/export-upper.log
	python3 formal/export.py build/export-lower.log build/export-upper.log build/Prices.lean
	diff -u formal/Prices.lean build/Prices.lean
