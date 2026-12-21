.PHONY: all lean certificates replay paper comparator
all: lean certificates

CXXFLAGS := -std=c++17 -O3 -fsanitize=undefined -fno-sanitize-recover=all
PYTHON ?= python3

lean:
	lake build
	lake env lean scripts/Audit.lean
	$(PYTHON) scripts/check_sync.py

comparator:
	lake env lake comparator --config=Palomar/comparator.json

.build:
	mkdir -p .build

certificates: | .build
	$(PYTHON) scripts/verify.py > .build/verify.txt
	diff -u scripts/expected-verify.txt .build/verify.txt
	$(PYTHON) scripts/fluid.py
	$(PYTHON) scripts/basin.py
	$(CXX) $(CXXFLAGS) scripts/families.cpp -o .build/families
	.build/families > .build/families.txt
	diff -u scripts/expected-families.txt .build/families.txt

replay: | .build
	@test -n "$(IPV4)" || { echo "Specify IPV4=/path/to/linux/net/ipv4"; exit 1; }
	cd scripts && $(PYTHON) extract.py "$(abspath $(IPV4))"
	$(CXX) $(CXXFLAGS) scripts/replay.cpp -o .build/replay
	.build/replay > .build/replay.txt
	diff -u scripts/expected-replay.txt .build/replay.txt
	cat .build/replay.txt

paper:
	cd docs/paper && pdflatex -interaction=nonstopmode -halt-on-error main.tex
	cd docs/paper && pdflatex -interaction=nonstopmode -halt-on-error main.tex
	@if grep -E 'undefined references|undefined citations|Overfull|Label\(s\) may have changed' docs/paper/main.log; then exit 1; fi
