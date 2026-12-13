#include "codegen.h"
#include "parser.hpp"
#include "llvm/ExecutionEngine/ExecutionEngine.h"
#include "llvm/ExecutionEngine/GenericValue.h"
#include "llvm/ExecutionEngine/Interpreter.h"
#include "llvm/ExecutionEngine/MCJIT.h"
#include "llvm/Support/DynamicLibrary.h"
#include "llvm/Support/TargetSelect.h"
#include <cinttypes>
#include <cstdio>
#include <cstdlib>
#include <stdexcept>
#include <SDL2/SDL.h>
extern "C" {
#include "../sim.h"
}
extern FILE *yyin;
using namespace llvm;

namespace {
bool headless = false;
unsigned frames = 0, limit = 2;
uint64_t pixels = 0;
constexpr uint64_t seed = 14695981039346656037ULL;
uint64_t checksum = seed;

void draw(int x, int y, int color) {
  if (x < 0 || x >= SIM_X_SIZE || y < 0 || y >= SIM_Y_SIZE) {
    errs() << "pixel outside framebuffer: " << x << ", " << y << "\n";
    std::exit(1);
  }
  if (!headless) simPutPixel(x, y, color);
  ++pixels;
  // Same ordered FNV-1a byte stream as tests/trace_driver.c.
  for (uint32_t value : {uint32_t(x), uint32_t(y), uint32_t(color)})
    for (unsigned byte = 0; byte < 4; ++byte) {
      checksum ^= (value >> (8 * byte)) & 255u;
      checksum *= 1099511628211ULL;
    }
}

void present() {
  if (!headless) {
    SDL_PumpEvents();
    if (SDL_HasEvent(SDL_QUIT)) std::exit(0);
    simFlush();
  }
  std::printf("frame=%u pixels=%" PRIu64 " fnv1a64=%016" PRIx64 "\n",
              frames, pixels, checksum);
  pixels = 0;
  checksum = seed;
  if (++frames == limit) std::exit(0);
}

// Interpreter uses GenericValue adapters even on builds without libffi.
GenericValue interpretPixel(FunctionType *, ArrayRef<GenericValue> args) {
  draw(args[0].IntVal.getSExtValue(), args[1].IntVal.getSExtValue(),
       args[2].IntVal.getSExtValue());
  return {};
}
GenericValue interpretFlush(FunctionType *, ArrayRef<GenericValue>) {
  present();
  return {};
}

void execute(std::unique_ptr<Module> module, bool interpret) {
  if (const char *n = std::getenv("TRACE_FRAMES"))
    if (StringRef(n).getAsInteger(10, limit) || !limit || limit > 1000000)
      throw std::runtime_error("TRACE_FRAMES must be 1..1000000");
  Function *entry = module->getFunction("app");
  Function *pixel = module->getFunction("simPutPixel");
  Function *flush = module->getFunction("simFlush");

  InitializeNativeTarget();
  InitializeNativeTargetAsmPrinter();
  std::string error;
  std::unique_ptr<ExecutionEngine> engine(
      EngineBuilder(std::move(module)).setErrorStr(&error)
          .setEngineKind(interpret ? EngineKind::Interpreter : EngineKind::JIT)
          .create());
  if (!engine) throw std::runtime_error(error);
  if (interpret) {
    sys::DynamicLibrary::AddSymbol("lle_X_simPutPixel", reinterpret_cast<void *>(interpretPixel));
    sys::DynamicLibrary::AddSymbol("lle_X_simFlush", reinterpret_cast<void *>(interpretFlush));
  } else {
    if (pixel) engine->addGlobalMapping(pixel, reinterpret_cast<void *>(draw));
    if (flush) engine->addGlobalMapping(flush, reinterpret_cast<void *>(present));
  }
  engine->finalizeObject();
  if (!headless && (pixel || flush)) {
    simInit();
    std::atexit(SDL_Quit);
  }
  engine->runFunction(entry, {});
}
} // namespace

int main(int argc, char **argv) {
  const char *usage = "usage: j32 program.j32 [--emit file.ll | --engine=jit|interpreter] [--headless]";
  if (argc < 2) { errs() << usage << "\n"; return 1; }
  try {
    bool interpret = false;
    const char *output = nullptr;
    for (int i = 2; i < argc; ++i) {
      StringRef flag(argv[i]);
      if (flag == "--headless") headless = true;
      else if (flag == "--engine=interpreter") interpret = true;
      else if (flag == "--engine=jit") interpret = false;
      else if (flag == "--emit" && i + 1 < argc) output = argv[++i];
      else throw std::runtime_error(usage);
    }
    std::unique_ptr<FILE, decltype(&fclose)> input(fopen(argv[1], "rb"), fclose);
    if (!input) throw std::runtime_error("cannot open source");
    yyin = input.get();
    j32::Program program;
    if (yy::parser(program).parse()) return 1;
    LLVMContext context;
    auto module = compile(program, context);
    module->setSourceFileName(argv[1]);
    if (output) {
      std::error_code ec;
      raw_fd_ostream out(output, ec);
      if (ec) throw std::runtime_error(ec.message());
      module->print(out, nullptr);
      out.close();
      if (out.has_error()) {
        out.clear_error();
        throw std::runtime_error("cannot write IR");
      }
    } else {
      execute(std::move(module), interpret);
    }
  } catch (const std::exception &e) {
    errs() << argv[1] << ": " << e.what() << "\n";
    return 1;
  }
}
