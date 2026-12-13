"""Check J32 programs against pixel sequences and the original C application."""
import os
from pathlib import Path
import re
import subprocess
import tempfile

BUILD = Path("build/lang")
EXE = BUILD / "j32"
ENV = dict(os.environ, TRACE_FRAMES="4")


def run(*cmd, success=True):
    p = subprocess.run(cmd, capture_output=True, text=True, env=ENV, timeout=180)
    if (p.returncode == 0) != success:
        raise AssertionError(f"{cmd}: status {p.returncode}\n{p.stderr}")
    return p.stdout if success else p.stderr


def frame(pixels, n=0):
    h = 14695981039346656037
    for pixel in pixels:
        for value in pixel:
            for byte in (value & 0xffffffff).to_bytes(4, 'little'):
                h = ((h ^ byte) * 1099511628211) & 0xffffffffffffffff
    return f"frame={n} pixels={len(pixels)} fnv1a64={h:016x}\n"


def main():
    bindir = Path(run(os.environ.get("LLVM_CONFIG", "llvm-config"), "--bindir").strip())
    cases = {
        "math": frame([(0, 0, -2), (1, 0, -1), (2, 0, (2**32-7)//3), (3, 0, -11),
                       (0, 0, -2**31), (1, 0, 0), (2, 0, 0), (3, 1, -1),
                       (0, 0, 0), (1, 0, 0), (2, 0, 0), (3, 2, 24),
                       (4, 0, 5), (5, 0, 15), (6, 0, 2)]),
        "loops": frame([(x, y, x*10+y) for x in range(3) for y in range(x+1)]),
        "logic": frame([(2, 0, 2), (1, 0, 42), (4, 0, 1)]),
        "functions": frame([(1, 8, 15)]) + frame([(1, 0, 0xff030008)], 1),
    }
    for name, expected in cases.items():
        for engine in ("jit", "interpreter"):
            out = run(EXE, f"lang/tests/{name}.j32", "--headless", f"--engine={engine}")
            assert out == expected, (name, engine, expected, out)
    print("4 grammar examples passed in MCJIT and Interpreter", flush=True)

    errors = {
        "app { let x = 1 }": "syntax error",
        "app { @ }": "invalid character",
        "app { let x = 4294967296; }": "exceeds 32 bits",
        "app { break; }": "break outside loop",
        "app { while 1 { break; present; } }": "unreachable statement",
        "app { if 1 { let x = 5; } x = 1; }": "unknown variable",
        "app { let x = x; }": "unknown variable",
        "app { let x = 0; let x = 1; }": "duplicate variable",
        "app { for i in 0 .. 10 { i = 3; } }": "read-only",
        "app { let a = madd(1, 3); }": "wrong argument count",
        "fn f(a) { return a; } app { let b = f(); }": "wrong argument count",
        "fn f(a,a) { return a; } app {}": "duplicate variable",
        "fn f() { return f(); } app {}": "unknown function",
        "fn udiv() { return 0; } app {}": "duplicate function",
        "app {} app {}": "syntax error",
    }
    with tempfile.TemporaryDirectory(dir=BUILD) as temp:
        path = Path(temp) / "bad.j32"
        for source, expected in errors.items():
            path.write_text("// diagnostic test\n" + source)
            err = run(EXE, path, "--headless", success=False)
            assert "line 2:" in err and expected in err, (source, err)
        print(f"{len(errors)} invalid programs rejected with line numbers", flush=True)

        ir = BUILD / "app.ll"
        run(EXE, "lang/app.j32", "--emit", ir)
        run(bindir / "opt", "-passes=verify", "-disable-output", ir)
        text = ir.read_text()
        assert set(re.findall(r"^declare .*?@(\w+)\(", text, re.M)) == {"simPutPixel", "simFlush"}
        # Link emitted IR independently to the existing driver, without app.c.
        native = Path(temp) / "native"
        run(bindir / "clang", ir, "-DTRACE_HEADLESS", "tests/trace_driver.c", "-o", native)
        reference = run("build/trace/baseline-O2")
        assert len(reference.splitlines()) == 4 and run(native) == reference
        print("Verified IR and standalone native execution match C", flush=True)
        print(reference, end="", flush=True)
        for engine in ("jit", "interpreter"):
            for options in (["--headless"], []):
                actual = run(EXE, "lang/app.j32", f"--engine={engine}", *options)
                assert actual == reference, (engine, options, actual)
                print(f"{engine} / {'headless' if options else 'SDL2'}: 4 frames match C", flush=True)


if __name__ == "__main__":
    main()
