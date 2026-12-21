.PHONY: all lean certificates replay paper
all: lean certificates

CXXFLAGS := -std=c++17 -O3 -fsanitize=undefined -fno-sanitize-recover=all
PYTHON ?= python3

lean:
	lake build
	lake env lean Audit.lean

.build:
	mkdir -p .build

certificates: | .build
	$(PYTHON) check/verify.py > .build/verify.txt
	diff -u check/expected-verify.txt .build/verify.txt
	$(PYTHON) check/fluid.py
	$(PYTHON) check/basin.py
	$(CXX) $(CXXFLAGS) check/families.cpp -o .build/families
	.build/families > .build/families.txt
	diff -u check/expected-families.txt .build/families.txt

replay: | .build
	@test -n "$(IPV4)" || { echo "Specify IPV4=/path/to/linux/net/ipv4"; exit 1; }
	cd check && $(PYTHON) extract.py "$(abspath $(IPV4))"
	$(CXX) $(CXXFLAGS) check/replay.cpp -o .build/replay
	.build/replay > .build/replay.txt
	diff -u check/expected-replay.txt .build/replay.txt
	cat .build/replay.txt

paper:
	cd paper && pdflatex -interaction=nonstopmode -halt-on-error cubic_ams.tex
	cd paper && pdflatex -interaction=nonstopmode -halt-on-error cubic_ams.tex
