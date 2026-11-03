"""Compare generated IR in Interpreter/MCJIT with the original app.c."""
import os
from pathlib import Path
import re
import subprocess
import tempfile


def run(*command, **kwargs):
    return subprocess.run([str(arg) for arg in command], check=True,
                          capture_output=True, text=True, **kwargs)


def main():
    build = Path("build/irgen")
    bindir = Path(run(os.environ.get("LLVM_CONFIG", "llvm-config"), "--bindir").stdout.strip())
    env = dict(os.environ, TRACE_FRAMES="4")
    baseline = run("build/trace/baseline-O2", env=env).stdout
    assert len(baseline.splitlines()) == 4
    assert baseline.splitlines()[:2] == Path("statistics/O2/frames.txt").read_text().splitlines()
    regenerated = run(build / "emit-builder", build / "source.ll").stdout
    assert regenerated == Path("irgen/app_ir_gen.cpp").read_text()
    log = ["LLVM " + run(os.environ.get("LLVM_CONFIG", "llvm-config"), "--version").stdout.strip(),
           "Generator regeneration: identical", "Baseline (original app.c):", baseline.strip()]
    with tempfile.TemporaryDirectory(dir=build) as directory:
        temp = Path(directory)
        output = temp / "generated.ll"
        run(build / "app-ir-gen-headless", "--emit", output)
        run(bindir / "opt", "-passes=verify", "-disable-output", output)
        ir = output.read_text()
        assert re.findall(r"^define .*?@([^(]+)", ir, re.M) == ["app"]
        assert set(re.findall(r"^declare .*?@([^(]+)", ir, re.M)) == {"simPutPixel", "simFlush"}
        assert "phi i32" in ir
        # Compile the generated IR independently, with no C logic linked in.
        native = temp / "generated-native"
        run(bindir / "clang", "-O0", output, "tests/trace_driver.c", "-DTRACE_HEADLESS", "-o", native)
        assert run(native, env=env).stdout == baseline
        log.append("Generated IR: verifier OK; only app + two graphics declarations; native frames match")
        for backend, executable in [("headless", "app-ir-gen-headless"), ("SDL2", "app-ir-gen")]:
            for engine in ("interpreter", "jit"):
                result = run(build / executable, f"--engine={engine}", env=env, timeout=180)
                assert result.stdout == baseline, (backend, engine, result.stdout, baseline)
                expected = "Interpreter" if engine == "interpreter" else "MCJIT"
                assert f"ExecutionEngine={expected}" in result.stderr
                message = f"{backend} / {expected}: 4 complete frames match original C"
                log.append(message)
                print(message, flush=True)
        # A changed app with a non-inlined helper must fail, never lose a call.
        unsupported = temp / "unsupported.ll"
        unsupported.write_text('define void @helper() { ret void }\n'
                               'define void @app() { call void @helper()\n ret void }\n')
        failure = subprocess.run([str(build / "emit-builder"), str(unsupported)], capture_output=True)
        assert failure.returncode != 0
        log.append("Unsupported internal call: rejected")
    (build / "validation.txt").write_text("\n".join(log) + "\n")
    print("IR generator tests passed", flush=True)


if __name__ == "__main__":
    main()
