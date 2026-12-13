; Julia32: lowered from irgen/app.generated.ll; regenerate: make asm-regenerate
; Physical registers used: 15/16
bb0:
    JMP edge_bb0_bb2
bb2:
    SREM r1 r0 600
    SLT r2 r1 0
    SEL r2 r2 600 0
    ADD r1 r2 r1
    SLT r2 r1 300
    SUB r3 600 r1
    SEL r1 r2 r1 r3
    MUL r1 r1 880
    SDIV r1 r1 600
    ADD r1 r1 -3430
    ADD r2 r0 170
    SREM r2 r2 840
    SLT r3 r2 0
    SEL r3 r3 840 0
    ADD r2 r3 r2
    SLT r3 r2 420
    SUB r4 840 r2
    SEL r2 r3 r2 r4
    MUL r2 r2 1040
    SDIV r2 r2 840
    ADD r2 r2 380
    SDIV r3 r0 3
    JMP edge_bb2_bb27
bb27:
    MUL r5 r4 7372
    UDIV r5 r5 191
    ADD r5 r5 -3686
    SHL r7 r4 2
    OR r6 r7 1
    OR r7 r7 2
    JMP edge_bb27_bb36
bb36:
    MUL r9 r8 14746
    UDIV r9 r9 383
    ADD r9 r9 -7373
    JMP edge_bb36_bb42
bb42:
    ADD r12 r10 -8193
    ULT r12 r12 -16385
    SGT r13 r11 8192
    SEL r12 r12 1 r13
    SLT r13 r11 -8192
    SEL r12 r12 1 r13
    BR r12 bb70 bb53
bb53:
    MUL r12 r10 r10
    MUL r13 r11 r11
    ADD r14 r13 r12
    UGT r14 r14 67108864
    BR r14 bb70 bb59
bb59:
    SUB r12 r12 r13
    SDIV r12 r12 4096
    ADD r12 r1 r12
    SHL r10 r10 1
    MUL r10 r10 r11
    SDIV r10 r10 4096
    ADD r10 r2 r10
    ADD r9 r9 1
    EQ r11 r9 48
    BR r11 edge_bb59_bb108 edge_bb59_bb42
bb70:
    EQ r10 r9 48
    BR r10 edge_bb70_bb108 bb73
bb73:
    MADD r10 r9 9 r3
    AND r11 r10 255
    MUL r9 r9 207
    UDIV r9 r9 48
    ADD r9 r9 48
    ULT r12 r11 128
    SHL r11 r11 1
    XOR r13 r11 510
    SEL r11 r12 r11 r13
    MUL r11 r11 r9
    UDIV r11 r11 255
    ADD r12 r10 85
    AND r13 r12 255
    ULT r12 r13 128
    SHL r13 r13 1
    XOR r14 r13 510
    SEL r12 r12 r13 r14
    MUL r12 r12 r9
    UDIV r12 r12 255
    ADD r10 r10 170
    AND r13 r10 255
    ULT r10 r13 128
    SHL r13 r13 1
    XOR r14 r13 510
    SEL r10 r10 r13 r14
    MUL r9 r10 r9
    UDIV r9 r9 255
    SHL r10 r11 16
    SHL r11 r12 8
    OR r9 r9 r10
    OR r9 r9 r11
    OR r9 r9 -16777216
    JMP edge_bb73_bb108
bb108:
    SHL r11 r8 2
    OR r10 r11 1
    PIXEL r10 r6 r9
    OR r11 r11 2
    PIXEL r11 r6 r9
    PIXEL r10 r7 r9
    PIXEL r11 r7 r9
    ADD r8 r8 1
    EQ r9 r8 384
    BR r9 bb120 edge_bb108_bb36
bb120:
    ADD r4 r4 1
    EQ r5 r4 192
    BR r5 bb124 edge_bb120_bb27
bb124:
    FLUSH
    ADD r0 r0 1
    EQ r1 r0 1000000
    SEL r0 r1 0 r0
    JMP edge_bb124_bb2
edge_bb0_bb2:
    MOV r11 0
    MOV r0 r11
    JMP bb2
edge_bb2_bb27:
    MOV r11 0
    MOV r4 r11
    JMP bb27
edge_bb27_bb36:
    MOV r11 0
    MOV r8 r11
    JMP bb36
edge_bb36_bb42:
    MOV r11 r9
    MOV r12 r5
    MOV r9 0
    MOV r10 r11
    MOV r11 r12
    JMP bb42
edge_bb59_bb108:
    MOV r11 -16580600
    MOV r9 r11
    JMP bb108
edge_bb59_bb42:
    MOV r11 r12
    MOV r12 r10
    MOV r10 r11
    MOV r11 r12
    JMP bb42
edge_bb70_bb108:
    MOV r11 -16580600
    MOV r9 r11
    JMP bb108
edge_bb73_bb108:
    MOV r11 r9
    MOV r9 r11
    JMP bb108
edge_bb108_bb36:
    MOV r11 r8
    MOV r8 r11
    JMP bb36
edge_bb120_bb27:
    MOV r11 r4
    MOV r4 r11
    JMP bb27
edge_bb124_bb2:
    MOV r11 r0
    MOV r0 r11
    JMP bb2
