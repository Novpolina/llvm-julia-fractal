; Julia32: lowered from irgen/app.generated.ll; regenerate: make asm-regenerate
bb0:
    JMP edge_bb0_bb2
bb2:
    SREM r1 r0 600
    SLT r2 r1 0
    SEL r3 r2 600 0
    ADD r4 r3 r1
    SLT r5 r4 300
    SUB r6 600 r4
    SEL r7 r5 r4 r6
    MUL r8 r7 880
    SDIV r9 r8 600
    ADD r10 r9 -3430
    ADD r11 r0 170
    SREM r12 r11 840
    SLT r13 r12 0
    SEL r14 r13 840 0
    ADD r15 r14 r12
    SLT r16 r15 420
    SUB r17 840 r15
    SEL r18 r16 r15 r17
    MUL r19 r18 1040
    SDIV r20 r19 840
    ADD r21 r20 380
    SDIV r22 r0 3
    JMP edge_bb2_bb27
bb27:
    MUL r24 r23 7372
    UDIV r25 r24 191
    ADD r26 r25 -3686
    SHL r27 r23 2
    OR r28 r27 1
    OR r29 r27 2
    JMP edge_bb27_bb36
bb36:
    MUL r31 r30 14746
    UDIV r32 r31 383
    ADD r33 r32 -7373
    JMP edge_bb36_bb42
bb42:
    ADD r37 r34 -8193
    ULT r38 r37 -16385
    SGT r39 r35 8192
    SEL r40 r38 1 r39
    SLT r41 r35 -8192
    SEL r42 r40 1 r41
    BR r42 bb70 bb53
bb53:
    MUL r43 r34 r34
    MUL r44 r35 r35
    ADD r45 r44 r43
    UGT r46 r45 67108864
    BR r46 bb70 bb59
bb59:
    SUB r47 r43 r44
    SDIV r48 r47 4096
    ADD r49 r10 r48
    SHL r50 r34 1
    MUL r51 r50 r35
    SDIV r52 r51 4096
    ADD r53 r21 r52
    ADD r54 r36 1
    EQ r55 r54 48
    BR r55 edge_bb59_bb108 edge_bb59_bb42
bb70:
    EQ r56 r36 48
    BR r56 edge_bb70_bb108 bb73
bb73:
    MADD r58 r36 9 r22
    AND r59 r58 255
    MUL r60 r36 207
    UDIV r61 r60 48
    ADD r62 r61 48
    ULT r63 r59 128
    SHL r64 r59 1
    XOR r65 r64 510
    SEL r66 r63 r64 r65
    MUL r67 r66 r62
    UDIV r68 r67 255
    ADD r69 r58 85
    AND r70 r69 255
    ULT r71 r70 128
    SHL r72 r70 1
    XOR r73 r72 510
    SEL r74 r71 r72 r73
    MUL r75 r74 r62
    UDIV r76 r75 255
    ADD r77 r58 170
    AND r78 r77 255
    ULT r79 r78 128
    SHL r80 r78 1
    XOR r81 r80 510
    SEL r82 r79 r80 r81
    MUL r83 r82 r62
    UDIV r84 r83 255
    SHL r85 r68 16
    SHL r86 r76 8
    OR r87 r84 r85
    OR r88 r87 r86
    OR r89 r88 -16777216
    JMP edge_bb73_bb108
bb108:
    SHL r91 r30 2
    OR r92 r91 1
    PIXEL r92 r28 r90
    OR r93 r91 2
    PIXEL r93 r28 r90
    PIXEL r92 r29 r90
    PIXEL r93 r29 r90
    ADD r94 r30 1
    EQ r95 r94 384
    BR r95 bb120 edge_bb108_bb36
bb120:
    ADD r96 r23 1
    EQ r97 r96 192
    BR r97 bb124 edge_bb120_bb27
bb124:
    FLUSH
    ADD r98 r0 1
    EQ r99 r98 1000000
    SEL r100 r99 0 r98
    JMP edge_bb124_bb2
edge_bb0_bb2:
    MOV r112 0
    MOV r0 r112
    JMP bb2
edge_bb2_bb27:
    MOV r112 0
    MOV r23 r112
    JMP bb27
edge_bb27_bb36:
    MOV r112 0
    MOV r30 r112
    JMP bb36
edge_bb36_bb42:
    MOV r112 r33
    MOV r113 r26
    MOV r114 0
    MOV r34 r112
    MOV r35 r113
    MOV r36 r114
    JMP bb42
edge_bb59_bb108:
    MOV r112 -16580600
    MOV r90 r112
    JMP bb108
edge_bb59_bb42:
    MOV r112 r49
    MOV r113 r53
    MOV r114 r54
    MOV r34 r112
    MOV r35 r113
    MOV r36 r114
    JMP bb42
edge_bb70_bb108:
    MOV r112 -16580600
    MOV r90 r112
    JMP bb108
edge_bb73_bb108:
    MOV r112 r89
    MOV r90 r112
    JMP bb108
edge_bb108_bb36:
    MOV r112 r94
    MOV r30 r112
    JMP bb36
edge_bb120_bb27:
    MOV r112 r96
    MOV r23 r112
    JMP bb27
edge_bb124_bb2:
    MOV r112 r100
    MOV r0 r112
    JMP bb2
