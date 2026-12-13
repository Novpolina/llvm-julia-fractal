"""Lower this project's scalar LLVM IR to Julia32 ASM, including phi copies."""
import re
from pathlib import Path
import sys


REGISTER_COUNT = 16


def allocate(lines, limit=REGISTER_COUNT):
    """Color an interference graph after phi lowering, including loop edges."""
    code = []
    labels = {}
    for line in lines:
        tokens = line.split()
        if not tokens or tokens[0].startswith(';'):
            continue
        if tokens[0].endswith(':'):
            labels[tokens[0][:-1]] = len(code)
        else:
            code.append(tokens)
    def regs(tokens):
        return {t for t in tokens if re.fullmatch(r'r\d+', t)}
    definitions, uses, successors = [], [], []
    for pc, tokens in enumerate(code):
        op = tokens[0]
        data = op not in ('BR', 'JMP', 'HALT', 'PIXEL', 'FLUSH')
        definitions.append({tokens[1]} if data else set())
        uses.append(regs(tokens[2:] if data else tokens[1:2] if op == 'BR'
                         else tokens[1:] if op == 'PIXEL' else []))
        successors.append([labels[t] for t in tokens[-2:]] if op == 'BR'
                          else [labels[tokens[1]]] if op == 'JMP'
                          else [] if op == 'HALT' else [pc + 1])
    live_in = [set() for _ in code]
    live_out = [set() for _ in code]
    changed = True
    while changed:
        changed = False
        for pc in reversed(range(len(code))):
            out = set().union(*(live_in[s] for s in successors[pc]))
            incoming = uses[pc] | (out - definitions[pc])
            changed |= incoming != live_in[pc] or out != live_out[pc]
            live_in[pc], live_out[pc] = incoming, out
    graph = {r: set() for tokens in code for r in regs(tokens)}
    for pc in range(len(code)):
        # A dead destination still writes a register; it must not clobber
        # another live value. Also keep simultaneous input operands distinct.
        for group in (live_in[pc], live_out[pc] | definitions[pc]):
            for r in group:
                graph[r].update(group - {r})
    colors = {}
    while len(colors) < len(graph):
        r = max((r for r in graph if r not in colors), key=lambda r: (
            len({colors[n] for n in graph[r] if n in colors}),
            len(graph[r]), -int(r[1:])))
        forbidden = {colors[n] for n in graph[r] if n in colors}
        color = next((c for c in range(limit) if c not in forbidden), None)
        if color is None:
            raise ValueError(f'not enough registers ({limit}); spilling is not implemented')
        colors[r] = color
    result = []
    for line in lines:
        if not line.lstrip().startswith(';'):
            line = re.sub(r'\br\d+\b', lambda m: f'r{colors[m[0]]}', line)
            tokens = line.split()
            if len(tokens) == 3 and tokens[0] == 'MOV' and tokens[1] == tokens[2]:
                continue
        result.append(line)
    result.insert(1, f'; Physical registers used: {max(colors.values(), default=-1) + 1}/{limit}')
    return result


def lower(text, allocate_registers=True):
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
    scratch = 1 + max(map(int, re.findall(r'%(\d+)', text)), default=-1)
    for name, (src,dst) in edges.items():
        output.append(name+':')
        for n, (_, incoming) in enumerate(phis[dst]):
            output.append(f'    MOV r{scratch+n} {incoming[src]}')
        for n, (register, _) in enumerate(phis[dst]):
            output.append(f'    MOV {register} r{scratch+n}')
        output.append('    JMP '+dst)
    if allocate_registers:
        output = allocate(output)
    return '\n'.join(output)+'\n'


if __name__ == '__main__':
    print(lower(Path(sys.argv[1]).read_text()), end='')
