LANG_BUILD := build/lang
J32 := $(LANG_BUILD)/j32
LANG_FLAGS = $(IRGEN_FLAGS) -fexceptions -Ilang -I$(LANG_BUILD)
LANG_LIBS = $(shell $(LLVM_CONFIG) --ldflags --libs core transformutils executionengine interpreter mcjit native --system-libs)
LANG_OBJECTS := $(addprefix $(LANG_BUILD)/,lexer.o parser.o codegen.o main.o)

.PHONY: lang lang-ir lang-run lang-test
lang: $(J32)

$(LANG_BUILD):
	mkdir -p $@

$(LANG_BUILD)/parser.cpp $(LANG_BUILD)/parser.hpp $(LANG_BUILD)/location.hh &: lang/parser.y | $(LANG_BUILD)
	bison -Wall -Werror --defines=$(LANG_BUILD)/parser.hpp -o $(LANG_BUILD)/parser.cpp $<

$(LANG_BUILD)/lexer.cpp: lang/lexer.l | $(LANG_BUILD)
	flex -o $@ $<

$(LANG_BUILD)/lexer.o $(LANG_BUILD)/parser.o: $(LANG_BUILD)/%.o: $(LANG_BUILD)/%.cpp $(LANG_BUILD)/parser.hpp $(LANG_BUILD)/location.hh lang/ast.h
	$(TRACE_CXX) $(LANG_FLAGS) -c $< -o $@

$(LANG_BUILD)/codegen.o $(LANG_BUILD)/main.o: $(LANG_BUILD)/%.o: lang/%.cpp lang/codegen.h lang/ast.h | $(LANG_BUILD)
	$(TRACE_CXX) $(LANG_FLAGS) -c $< -o $@

$(LANG_BUILD)/main.o: $(LANG_BUILD)/parser.hpp $(LANG_BUILD)/location.hh sim.h

$(J32): $(LANG_OBJECTS) $(IRGEN_BUILD)/sim.o
	$(TRACE_CXX) $^ $(LANG_LIBS) $(SDL_LIBS) -o $@

lang-ir: $(J32)
	$(J32) lang/app.j32 --emit $(LANG_BUILD)/app.ll

lang-run: $(J32)
	TRACE_FRAMES=$(TRACE_FRAMES) $(J32) lang/app.j32

lang-test: $(J32) $(TRACE_BUILD)/baseline-O2
	python3 tests/test_lang.py
