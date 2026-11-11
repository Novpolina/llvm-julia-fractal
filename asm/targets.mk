ASM_BUILD := build/asm
.PHONY: asm asm-regenerate asm-test asm-run
$(ASM_BUILD):
	mkdir -p $@
$(ASM_BUILD)/asm-run: asm/main.cpp asm/isa.def $(IRGEN_BUILD)/host.o $(IRGEN_BUILD)/sim.o | $(ASM_BUILD)
	$(TRACE_CXX) $(IRGEN_FLAGS) -fexceptions -Wno-unused-parameter asm/main.cpp $(IRGEN_BUILD)/host.o $(IRGEN_BUILD)/sim.o $(IRGEN_LIBS) -lSDL2 -Wl,--wrap=simFlush,--wrap=simPutPixel -o $@
$(ASM_BUILD)/asm-headless: asm/main.cpp asm/isa.def $(IRGEN_BUILD)/headless-host.o | $(ASM_BUILD)
	$(TRACE_CXX) $(IRGEN_FLAGS) -fexceptions -Wno-unused-parameter -DTRACE_HEADLESS asm/main.cpp $(IRGEN_BUILD)/headless-host.o $(IRGEN_LIBS) -o $@
asm: $(ASM_BUILD)/asm-run $(ASM_BUILD)/asm-headless
asm-regenerate: | $(ASM_BUILD)
	python3 asm/lower_ir.py irgen/app.generated.ll > $(ASM_BUILD)/app.s
	cp $(ASM_BUILD)/app.s asm/app.s
asm-run: $(ASM_BUILD)/asm-run
	TRACE_FRAMES=$(TRACE_FRAMES) $< asm/app.s full
asm-test: asm $(TRACE_BUILD)/baseline-O2
	python3 tests/test_asm.py
