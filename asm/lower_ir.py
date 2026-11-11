"""Lower this project's scalar LLVM IR to Julia32 ASM, including phi copies."""
import re
from pathlib import Path
import sys


def lower(text):
    blocks = {}
    active = None
    for line in text.splitlines():
        line = line.split(';')[0].strip()
        if re.fullmatch(r'\w+:', line):
            active = line[:-1]
            blocks[active] = []
        elif active and line and line != '}':
            blocks[active].append(line)
    if not blocks:
        raise ValueError('no basic blocks')
    def value(s):
        s = s.strip()
        if s.startswith('%'):
            n = int(s[1:])
            if n >= 112:
                raise ValueError('SSA register allocation exceeds r111')
            return 'r' + str(n)
        return {'true': '1', 'false': '0'}.get(s, s)
    phis = {}
    for label, lines in blocks.items():
        phis[label] = []
        for line in lines:
            match = re.fullmatch(r'(%\d+) = phi i\d+ (.*)', line)
            if match:
                incoming = re.findall(r'\[\s*([^,]+),\s*%(\w+)\s*\]', match[2])
                phis[label].append((value(match[1]), dict((pred, value(v)) for v, pred in incoming)))
    output = ['; Julia32: lowered from irgen/app.generated.ll; regenerate: make asm-regenerate']
    edges = {}
    def target(src, dst):
        if not phis[dst]:
            return dst
        name = f'edge_{src}_{dst}'
        edges[name] = (src, dst)
        return name
    for label, lines in blocks.items():
        output.append(label + ':')
        code = []
        for line in lines:
            if ' = phi ' in line:
                continue
            m = re.fullmatch(r'(%\d+) = (add|sub|mul|sdiv|udiv|srem|shl|and|or|xor) i\d+ ([^,]+), (.+)', line)
            if m:
                code.append([m[2].upper(), value(m[1]), value(m[3]), value(m[4])]); continue
            m = re.fullmatch(r'(%\d+) = icmp (eq|slt|sgt|ult|ugt) i\d+ ([^,]+), (.+)', line)
            if m:
                code.append([m[2].upper(), value(m[1]), value(m[3]), value(m[4])]); continue
            m = re.fullmatch(r'(%\d+) = select i1 ([^,]+), i\d+ ([^,]+), i\d+ (.+)', line)
            if m:
                code.append(['SEL', value(m[1]), value(m[2]), value(m[3]), value(m[4])]); continue
            m = re.fullmatch(r'br label %(\w+)', line)
            if m:
                code.append(['JMP', target(label, m[1])]); continue
            m = re.fullmatch(r'br i1 ([^,]+), label %(\w+), label %(\w+)', line)
            if m:
                code.append(['BR', value(m[1]), target(label,m[2]),target(label,m[3])]); continue
            m = re.fullmatch(r'call void @simPutPixel\(i32 ([^,]+), i32 ([^,]+), i32 ([^)]+)\)', line)
            if m:
                code.append(['PIXEL', *map(value, m.groups())]); continue
            if line == 'call void @simFlush()': code.append(['FLUSH']); continue
            if line == 'ret void': code.append(['HALT']); continue
            raise ValueError('unsupported IR: ' + line)
        # Fuse adjacent mul/add only when the product has exactly one use.
        pos = 0
        while pos < len(code):
            a = code[pos]
            if a[0]=='MUL' and pos+1<len(code):
                b=code[pos+1]
                ssa='%'+a[1][1:]
                if b[0]=='ADD' and b[2]==a[1] and len(re.findall(re.escape(ssa)+r'(?!\d)', text))==2:
                    output.append('    '+' '.join(['MADD', b[1], a[2], a[3], b[3]]))
                    pos+=2
                    continue
            output.append('    '+' '.join(a));pos+=1
    for name, (src,dst) in edges.items():
        output.append(name+':')
        if len(phis[dst])>16: raise ValueError('too many parallel copies')
        for n, (_, incoming) in enumerate(phis[dst]):
            output.append(f'    MOV r{112+n} {incoming[src]}')
        for n, (register, _) in enumerate(phis[dst]):
            output.append(f'    MOV {register} r{112+n}')
        output.append('    JMP '+dst)
    return '\n'.join(output)+'\n'


if __name__ == '__main__':
    print(lower(Path(sys.argv[1]).read_text()), end='')
