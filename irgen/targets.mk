IRGEN_BUILD := build/irgen
IRGEN_FLAGS := $(shell $(LLVM_CONFIG) --cxxflags) -O2 -Wall -Wextra -Wno-unused-parameter
IRGEN_LIBS := $(shell $(LLVM_CONFIG) --ldflags --libs core irreader executionengine interpreter mcjit native --system-libs)

.PHONY: irgen irgen-regenerate irgen-run irgen-test
$(IRGEN_BUILD):
	mkdir -p $@

$(IRGEN_BUILD)/emit-builder: irgen/emit_builder.cpp | $(IRGEN_BUILD)
	$(TRACE_CXX) $(IRGEN_FLAGS) $< $(IRGEN_LIBS) -o $@

$(IRGEN_BUILD)/source.ll: app.c sim.h | $(IRGEN_BUILD)
	$(TRACE_CC) $(CFLAGS) $(IR_FLAGS) -O2 app.c -o $@

irgen-regenerate: $(IRGEN_BUILD)/emit-builder $(IRGEN_BUILD)/source.ll
	$(IRGEN_BUILD)/emit-builder $(IRGEN_BUILD)/source.ll > $(IRGEN_BUILD)/app_ir_gen.cpp
	cp $(IRGEN_BUILD)/app_ir_gen.cpp irgen/app_ir_gen.cpp

$(IRGEN_BUILD)/host.o: tests/trace_driver.c sim.h | $(IRGEN_BUILD)
	$(TRACE_CC) $(CFLAGS) -O2 -Dmain=irgen_host_main -c $< -o $@

$(IRGEN_BUILD)/headless-host.o: tests/trace_driver.c sim.h | $(IRGEN_BUILD)
	$(TRACE_CC) $(CFLAGS) -O2 -Dmain=irgen_host_main -DTRACE_HEADLESS -c $< -o $@

$(IRGEN_BUILD)/sim.o: sim.c sim.h | $(IRGEN_BUILD)
	$(TRACE_CC) $(CFLAGS) -O2 -c $< -o $@

$(IRGEN_BUILD)/app-ir-gen: irgen/app_ir_gen.cpp irgen/app_ir_gen.h irgen/run.cpp $(IRGEN_BUILD)/host.o $(IRGEN_BUILD)/sim.o
	$(TRACE_CXX) $(IRGEN_FLAGS) irgen/app_ir_gen.cpp irgen/run.cpp $(IRGEN_BUILD)/host.o $(IRGEN_BUILD)/sim.o $(IRGEN_LIBS) -lSDL2 -Wl,--wrap=simFlush,--wrap=simPutPixel -o $@

$(IRGEN_BUILD)/app-ir-gen-headless: irgen/app_ir_gen.cpp irgen/app_ir_gen.h irgen/run.cpp $(IRGEN_BUILD)/headless-host.o
	$(TRACE_CXX) $(IRGEN_FLAGS) -DTRACE_HEADLESS irgen/app_ir_gen.cpp irgen/run.cpp $(IRGEN_BUILD)/headless-host.o $(IRGEN_LIBS) -o $@

irgen: $(IRGEN_BUILD)/app-ir-gen $(IRGEN_BUILD)/app-ir-gen-headless

irgen-run: $(IRGEN_BUILD)/app-ir-gen
	TRACE_FRAMES=$(TRACE_FRAMES) $< --engine=interpreter

irgen-test: irgen $(IRGEN_BUILD)/emit-builder $(IRGEN_BUILD)/source.ll $(TRACE_BUILD)/baseline-O2
	python3 tests/test_irgen.py
