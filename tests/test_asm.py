"""ISA semantics, parser errors, IR structure and full graphics equivalence."""
import os
from pathlib import Path
import random
import re
import subprocess
import tempfile


def run(*cmd, **kwargs):
    return subprocess.run(list(map(str, cmd)), check=True, capture_output=True, text=True, timeout=180, **kwargs)


def signed(x):
    return x if x < 2**31 else x - 2**32


def expected(op, a, b, c):
    x, y = signed(a), signed(b)
    quotient = (abs(x) // abs(y)) * (-1 if (x < 0) != (y < 0) else 1) if y else 0
    return {
        'MOV': a, 'ADD': a+b, 'SUB': a-b, 'MUL': a*b, 'MADD': a*b+c,
        'SDIV': quotient, 'UDIV': a//b if b else 0, 'SREM': x-quotient*y if b else 0,
        'SHL': a << (b & 31), 'AND': a&b, 'OR': a|b, 'XOR': a^b,
        'EQ': a==b, 'SLT': x<y, 'SGT': x>y, 'ULT': a<b, 'UGT': a>b,
        'SEL': b if a else c,
    }[op] & 0xffffffff


def main():
    build = Path('build/asm')
    exe = build/'asm-headless'
    modes = ('sim', 'extern', 'full')
    log=[]
    ops = re.findall(r'^OP\((\w+), (\d+),', Path('asm/isa.def').read_text(), re.M)
    rng=random.Random(11011)
    with tempfile.TemporaryDirectory(dir=build) as temp:
        temp=Path(temp)
        source=temp/'test.s'
        dump=temp/'registers.txt'
        for case in [(0,0,0), (0x80000000,0xffffffff,2), (0xffffffff,32,1), (2,0xffffffff,17)] + [tuple(rng.getrandbits(32) for _ in range(3)) for _ in range(8)]:
            for start in range(0, len(ops), 16):
                lines=[]; oracle=[0]*16
                for index,(op,arity) in enumerate(ops[start:start+16]):
                    lines.append(f'{op} r{index} '+ ' '.join(map(str,case[:int(arity)])))
                    oracle[index]=expected(op,*case)
                source.write_text('\n'.join(lines+['HALT'])+'\n')
                for mode in modes:
                    run(exe,source,mode,'--check-registers',dump)
                    assert list(map(int,dump.read_text().split()))==oracle,(case,mode)
        source.write_text('MOV r0 0\nloop:\nADD r0 r0 1\nSLT r1 r0 5\nBR r1 loop end\nend:\nBR 2 yes no\nno:\nMOV r0 99\nHALT\nyes:\nMADD r0 r0 2 3\nHALT\n')
        for mode in modes:
            run(exe,source,mode,'--check-registers',dump)
            assert int(dump.read_text().split()[0])==13
        log.append('All 18 data opcodes: edge cases + seeded random values match independent Python semantics in 3 modes')
        log.append('Branches: forward/backward, nonzero condition=2, untaken path and register aliasing passed')
        # Phi values on a loop edge must be copied simultaneously (swap).
        import importlib.util
        spec=importlib.util.spec_from_file_location('lower_ir','asm/lower_ir.py')
        lower=importlib.util.module_from_spec(spec);spec.loader.exec_module(lower)
        phi_ir='''define void @app() {
entry:
br label %loop
loop:
%0 = phi i32 [ 0, %entry ], [ %3, %loop ]
%1 = phi i32 [ 11, %entry ], [ %2, %loop ]
%2 = phi i32 [ 22, %entry ], [ %1, %loop ]
%3 = add i32 %0, 1
%4 = icmp eq i32 %3, 3
br i1 %4, label %end, label %loop
end:
ret void
}'''
        source.write_text(lower.lower(phi_ir, allocate_registers=False))
        for mode in modes:
            run(exe,source,mode,'--check-registers',dump)
            assert list(map(int,dump.read_text().split()))[:5]==[2,11,22,3,1]
            run(exe,source,mode)  # HALT exits successfully, including normal driver path.
        log.append('Phi lowering: simultaneous cyclic copies and HALT passed in all modes')
        allocated=lower.lower(phi_ir.replace('ret void', 'call void @simPutPixel(i32 %1, i32 %2, i32 %0)\nret void'))
        source.write_text(allocated)
        pixel=re.search(r'PIXEL r(\d+) r(\d+) r(\d+)',allocated)
        for mode in modes:
            run(exe,source,mode,'--check-registers',dump)
            values=list(map(int,dump.read_text().split()))
            assert [values[int(r)] for r in pixel.groups()]==[11,22,2]
        # A dead write must not overwrite live input values after coloring.
        allocated=lower.allocate(['MOV r90 11','MOV r91 22','ADD r92 r90 r91',
                                  'MOV r93 99','PIXEL r90 r91 r92','HALT'])
        source.write_text('\n'.join(allocated)+'\n')
        pixel=re.search(r'PIXEL r(\d+) r(\d+) r(\d+)',source.read_text())
        for mode in modes:
            run(exe,source,mode,'--check-registers',dump)
            values=list(map(int,dump.read_text().split()))
            assert [values[int(r)] for r in pixel.groups()]==[11,22,33]
        try:
            lower.allocate(['MOV r0 1','MOV r1 2','PIXEL r0 r1 r0','HALT'],limit=1)
        except ValueError:
            pass
        else:
            raise AssertionError('register pressure must fail rather than overwrite values')
        log.append('16-register allocation: cyclic phi copies, simultaneous inputs, dead writes and pressure rejection passed')
        for invalid in ['ADD r16 1 2\nHALT','MOV r0 4294967296\nHALT','BAD r0\nHALT','MOV r0 2','BR 1 missing missing','x:\nx:\nHALT','ADD r0 1\nHALT','MOV 0 1\nHALT']:
            source.write_text(invalid+'\n')
            for mode in modes:
                result=subprocess.run([str(exe),str(source),mode,'--check-registers',str(dump)],capture_output=True,timeout=10)
                assert result.returncode!=0
        log.append('Parser: invalid opcode, arity, register, immediate, label and fallthrough rejected')
        for mode in ('extern','full'):
            ll=temp/(mode+'.ll')
            run(exe,'asm/app.s',mode,'--emit',ll)
            bindir=run(os.environ.get('LLVM_CONFIG','llvm-config'),'--bindir').stdout.strip()
            run(Path(bindir)/'opt','-passes=verify','-disable-output',ll)
            ir=ll.read_text()
            if mode=='extern':
                assert 'call i32 @do_MADD' in ir and 'call void @do_PIXEL' in ir
                assert not re.search(r'@do_(BR|JMP|HALT)',ir)
            else:
                assert '@do_' not in ir
                assert set(re.findall(r'^declare .*?@(\w+)\(',ir,re.M))=={'simPutPixel','simFlush'}
            (build/(mode+'.ll')).write_text(ir)
        log.append('IR: verifier passed; extern uses do_* with native IR branches; full has only graphics externals')
    regenerated=run('python3','asm/lower_ir.py','irgen/app.generated.ll').stdout
    assert regenerated==Path('asm/app.s').read_text()
    assert 'MADD' in regenerated and 'edge_' in regenerated
    assert max(map(int,re.findall(r'\br(\d+)\b',regenerated)))==14
    log.append('Fractal ASM: 15 physical registers used out of 16; deterministic regeneration passed')
    env=dict(os.environ,TRACE_FRAMES='4')
    baseline=run('build/trace/baseline-O2',env=env).stdout
    log.extend(['Original C, 4 frames:',baseline.strip()])
    for backend,binary in [('headless',exe),('SDL2',build/'asm-run')]:
        for mode in modes:
            result=run(binary,'asm/app.s',mode,env=env)
            assert result.stdout==baseline,(backend,mode,result.stdout)
            message=f'{backend} / {mode}: 4 complete frames match original C'
            print(message,flush=True);log.append(message)
    (build/'validation.txt').write_text('\n'.join(log)+'\n')
    print('ASM tests passed',flush=True)


if __name__=='__main__':
    main()
