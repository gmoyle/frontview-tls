#!/usr/bin/env python3
"""Works around a fault in the ReadyNAS (Infrant) SPARC chip. Usage: python fix-sdiv.py PROGRAM OUTPUT

The chip's signed division, sdiv, is off by 1 or 2 for some negative numbers. Unsigned division, udiv, is right.
This replaces each sdiv in a finished static program, the C library's included, with a jump to a small routine
that divides the absolute values with udiv and then puts the sign back. The routines go in the unused space after
the program's code, so nothing else moves. It stops if anything is not the plain 32-bit division it expects."""
import struct, sys
ADD, SUB, XOR, UDIV, SDIV, SDIVCC, SRA, WRY = 0x00, 0x04, 0x03, 0x0e, 0x0f, 0x1f, 0x27, 0x30
SP, NOP = 14, 1 << 24
def op(o3, rd, rs1, rs2=0, imm=None, kind=2):
    return kind << 30 | rd << 25 | o3 << 19 | rs1 << 14 | (1 << 13 | imm & 0x1fff if imm is not None else rs2)
def branch(frm, to):  # ba,a: the instruction after it is not run
    d = (to - frm) >> 2
    assert -(1 << 21) <= d < 1 << 21
    return 1 << 29 | 8 << 25 | 2 << 22 | d & 0x3fffff
def routine(w, at, back):
    """The replacement for the sdiv w, placed at address at. Keeps every register and the condition codes."""
    rd, rs1, imm = w >> 25 & 31, w >> 14 & 31, w >> 13 & 1
    rs2 = None if imm else w & 31
    a, b, c, d = [r for r in range(16, 24) if r not in (rd, rs1, rs2)][:4]
    assert SP not in (rd, rs1, rs2)
    slots = list(zip((a, b, c, d), (96, 100, 104, 108)))
    code = [op(ADD, SP, SP, imm=-112)] + [op(4, r, SP, imm=o, kind=3) for r, o in slots]
    code += [op(SRA, a, rs1, imm=31), op(XOR, b, rs1, a), op(SUB, b, b, a)]                   # a sign, b |x|
    if imm:
        v = (w & 0x1fff ^ 0x1000) - 0x1000
        assert v not in (0, -4096)
        code += [op(2, d, 0, imm=abs(v))] + ([op(XOR, a, a, imm=-1)] if v < 0 else [])
    else:
        code += [op(SRA, c, rs2, imm=31), op(XOR, d, rs2, c), op(SUB, d, d, c), op(XOR, a, a, c)]  # d |y|
    code += [op(WRY, 0, 0, imm=0), NOP, NOP, NOP, op(UDIV, b, b, d), op(XOR, b, b, a), op(SUB, rd, b, a)]
    code += [op(0, r, SP, imm=o, kind=3) for r, o in slots] + [op(ADD, SP, SP, imm=112)]
    return code + [branch(at + 4 * len(code), back)]
def fix(b):
    b = bytearray(b); u = lambda f, o: struct.unpack_from('>' + f, b, o)
    assert b[:6] == b'\x7fELF\x01\x02' and u('H', 18) == (2,), 'not a 32-bit SPARC program'
    ph, sh = u('II', 28); pn, = u('H', 44); sn, = u('H', 48)
    loads = [(ph + 32 * i, *u('8I', ph + 32 * i)) for i in range(pn) if u('I', ph + 32 * i)[0] == 1]
    text, data = loads; at, off, va, size = text[0], text[2], text[3], text[5]
    assert text[7] == 5 and size == text[6]
    end = off + size + 15 & ~15; new = b''; sites = []
    for s in (u('10I', sh + 40 * i) for i in range(sn)):
        if s[1] != 1 or not s[2] & 4: continue
        n = s[5] // 4; W = u('%dI' % n, s[4])
        for k, w in enumerate(W):
            if w >> 30 != 2 or w >> 19 & 63 not in (SDIV, SDIVCC): continue
            where = s[3] + 4 * k; pre = W[max(0, k - 8):k]; rs1 = w >> 14 & 31
            assert w >> 19 & 63 == SDIV, 'sdivcc at %x' % where
            y = [j for j, q in enumerate(pre) if q >> 30 == 2 and q >> 19 & 63 == WRY and q >> 25 & 31 == 0]
            assert y, 'unknown division at %x' % where
            r = pre[y[-1]] >> 14 & 31
            assert any(q == op(SRA, r, rs1, imm=31) for q in pre), 'not a 32-bit division at %x' % where
            q = W[k - 1]
            assert not (q >> 30 == 1 or q >> 30 == 0 and q >> 22 & 7 in (2, 6, 7) or q >> 30 == 2 and q >> 19 & 63 in (0x38, 0x39)), 'after a jump at %x' % where
            for q in W[k + 1:k + 9]:
                if q >> 30 == 2 and q >> 19 & 63 in (WRY, 0x0a, 0x0b, 0x1a, 0x1b): break  # %y is replaced here, also by a multiplication
                assert not (q >> 30 == 2 and q >> 19 & 63 == 0x28), 'remainder read at %x' % where
            here = va + end - off + len(new); code = routine(w, here, where + 4)
            new += struct.pack('>%dI' % len(code), *code)
            struct.pack_into('>I', b, s[4] + 4 * k, branch(where, here)); sites.append((where, w, here))
    if not sites: return bytes(b), sites
    assert end + len(new) <= data[2] and not any(b[off + size:data[2]]), 'no room after the code'
    assert va + end - off + len(new) <= data[3] & ~0xffff, 'no room in memory after the code'
    b[end:end + len(new)] = new
    struct.pack_into('>II', b, at + 16, end + len(new) - off, end + len(new) - off)
    return bytes(b), sites
if __name__ == '__main__':
    out, sites = fix(open(sys.argv[1], 'rb').read())
    assert not fix(out)[1]
    open(sys.argv[2], 'wb').write(out)
    print(sys.argv[2], len(sites), 'divisions replaced')
