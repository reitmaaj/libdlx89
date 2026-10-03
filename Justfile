set shell := ["sh", "-eu", "-c"]

CC := env_var_or_default("CC", "cc")
GREEN := env_var_or_default("GREEN", "../green/.agent/tmp/build/green")
E89 := env_var_or_default("E89", "..")

UNICODE89 := E89 + "/libunicode89"
UNICODE89LIB := UNICODE89 + "/build/libunicode89.a"

STRICT := "-std=c89 -pedantic-errors -Wall -Wextra -Werror -Wconversion -Wsign-conversion -Wstrict-prototypes -Wmissing-prototypes -Wold-style-definition -Wundef -Wshadow -Wformat=2 -Wno-long-long"

INC := "-Iinclude -Isrc"
DEPINC := "-I" + UNICODE89 + "/include"
TESTINC := INC + " -Itest/support"
TESTS := "test/support/dlx89_test.c"

default: build

# Build the sibling libunicode89 dependency.
deps:
	cd {{UNICODE89}} && just build

# Compile every library translation unit and archive libdlx89.a.
build: deps
	mkdir -p build
	rm -f build/*.o
	@for f in src/*.c; do \
	    name=$(basename "$f" .c); \
	    {{CC}} {{STRICT}} {{INC}} {{DEPINC}} -c "$f" -o "build/$name.o" || exit 1; \
	done
	@objs=""; \
	for f in build/*.o; do \
	    objs="$objs $f"; \
	done; \
	rm -f build/libdlx89.a; \
	ar rcs build/libdlx89.a $objs

# Compile-only gate: the public headers must compile standalone in strict C89
# under both GCC and Clang.
headers:
	mkdir -p build
	@for h in include/*.h include/dlx89/*.h; do \
	    [ -e "$h" ] || continue; \
	    printf 'headers: %s\n' "$h"; \
	    gcc {{STRICT}} {{INC}} {{DEPINC}} -x c -include "$h" -c /dev/null -o /dev/null || exit 1; \
	    clang {{STRICT}} {{INC}} {{DEPINC}} -x c -include "$h" -c /dev/null -o /dev/null || exit 1; \
	    gcc -std=c89 -pedantic -Wall -Wextra -Werror -Wno-long-long {{INC}} {{DEPINC}} -x c -include "$h" -c /dev/null -o /dev/null || exit 1; \
	    clang -std=c89 -pedantic -Wall -Wextra -Werror -Wno-long-long {{INC}} {{DEPINC}} -x c -include "$h" -c /dev/null -o /dev/null || exit 1; \
	done

# Smoke test first: one end-to-end path through the library.
smoke: build
	{{CC}} {{STRICT}} {{TESTINC}} {{DEPINC}} -o build/smoke test/smoke.c \
	    {{TESTS}} build/libdlx89.a {{UNICODE89LIB}}
	./build/smoke

# Unit tests, one small program per concern.
unit: build
	@ls test/unit/test_*.c >/dev/null 2>&1 || { echo "unit: no tests" >&2; exit 1; }
	@for t in test/unit/test_*.c; do \
	    [ -e "$t" ] || continue; \
	    name=$(basename "$t" .c); \
	    {{CC}} {{STRICT}} -Wno-unused-function {{TESTINC}} {{DEPINC}} \
	        -o "build/$name" "$t" {{TESTS}} build/libdlx89.a {{UNICODE89LIB}} || exit 1; \
	    ./build/"$name" || exit 1; \
	done

# Run every test.
test: smoke unit

# Generate the compile databases and run the green profile gate.
green:
	sh scripts/gen_compile_db gcc build/gcc/compile_commands.json
	sh scripts/gen_compile_db clang build/clang/compile_commands.json
	{{GREEN}} check

# Green-compliance gate.
check: green

# Strict C89 portability baseline over all sources and headers.
baseline:
	make -f c89-baseline.mk check EXTRA="{{INC}} {{DEPINC}} -Itest/support"

# Rebuild the library and smoke under ASan + UBSan.
sanitize:
	sh scripts/sanitize.sh

# Lint shell scripts and check C/header formatting.
lint:
	@for f in scripts/*; do \
	    [ -e "$f" ] || continue; \
	    case "$f" in *.conf) continue ;; esac; \
	    shellcheck -s sh "$f" || exit 1; \
	    shellcheck -s bash "$f" || exit 1; \
	done
	@for f in src/*.c src/*.h include/*.h include/dlx89/*.h test/*.c test/support/*.c test/support/*.h test/unit/*.c; do \
	    [ -e "$f" ] || continue; \
	    clang-format --dry-run --Werror "$f" || { echo "needs formatting: $f"; exit 1; }; \
	done

# Rewrite sources to canonical formatting.
format:
	@for f in src/*.c src/*.h include/*.h include/dlx89/*.h test/*.c test/support/*.c test/support/*.h test/unit/*.c; do \
	    [ -e "$f" ] || continue; \
	    clang-format -i "$f"; \
	done

# Family API convention check: source rules plus this archive's
# exported-symbol classification.
api-convention: build
	sh scripts/check-api-convention.sh --symbols --lib .

# CONVENTIONS.md section 14 error-surface check.
error-convention:
	sh scripts/check-error-convention.sh --lib .

# Verify required external tools are available.
doctor:
	@command -v gcc >/dev/null 2>&1 || { echo "missing: gcc"; exit 1; }
	@command -v clang >/dev/null 2>&1 || { echo "missing: clang"; exit 1; }
	@command -v clang-tidy >/dev/null 2>&1 || { echo "missing: clang-tidy"; exit 1; }
	@command -v clang-format >/dev/null 2>&1 || { echo "missing: clang-format"; exit 1; }
	@command -v shellcheck >/dev/null 2>&1 || { echo "missing: shellcheck"; exit 1; }
	@command -v just >/dev/null 2>&1 || { echo "missing: just"; exit 1; }
	@command -v ar >/dev/null 2>&1 || { echo "missing: ar"; exit 1; }
	@echo "doctor: all prerequisites present"

clean:
	rm -rf build build-san
