#include "app_ir_gen.h"
#include "llvm/ExecutionEngine/ExecutionEngine.h"
#include "llvm/ExecutionEngine/GenericValue.h"
#include "llvm/ExecutionEngine/Interpreter.h"
#include "llvm/ExecutionEngine/MCJIT.h"
#include "llvm/IR/Verifier.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/DynamicLibrary.h"
#include "llvm/Support/TargetSelect.h"
#include "llvm/Support/raw_ostream.h"
#include <string>

extern "C" int irgen_host_main(void);
#ifdef TRACE_HEADLESS
extern "C" void simPutPixel(int, int, int);
extern "C" void simFlush(void);
#else
extern "C" void __wrap_simPutPixel(int, int, int);
extern "C" void __wrap_simFlush(void);
#endif

static llvm::ExecutionEngine *Engine;
static llvm::Function *Entry;
static void putPixel(int X, int Y, int Color) {
#ifdef TRACE_HEADLESS
  simPutPixel(X, Y, Color);
#else
  __wrap_simPutPixel(X, Y, Color);
#endif
}
static void flush() {
#ifdef TRACE_HEADLESS
  simFlush();
#else
  __wrap_simFlush();
#endif
}
// Interpreter external-call ABI; works even when LLVM lacks libffi.
static llvm::GenericValue interpretPixel(llvm::FunctionType *,
                                         llvm::ArrayRef<llvm::GenericValue> Args) {
  putPixel(static_cast<int>(Args[0].IntVal.getSExtValue()),
           static_cast<int>(Args[1].IntVal.getSExtValue()),
           static_cast<int>(Args[2].IntVal.getSExtValue()));
  return {};
}
static llvm::GenericValue interpretFlush(llvm::FunctionType *,
                                         llvm::ArrayRef<llvm::GenericValue>) {
  flush();
  return {};
}
// The native host calls this bridge; all fractal logic lives in generated IR.
extern "C" void app(void) { Engine->runFunction(Entry, {}); }

int main(int argc, char **argv) {
  bool Jit = false;
  std::string Output;
  for (int I = 1; I < argc; ++I) {
    std::string Arg = argv[I];
    if (Arg == "--engine=jit") Jit = true;
    else if (Arg == "--engine=interpreter") Jit = false;
    else if (Arg == "--emit" && I + 1 < argc) Output = argv[++I];
    else { llvm::errs() << "usage: app-ir-gen [--emit file.ll] [--engine=interpreter|jit]\n"; return 1; }
  }
  llvm::LLVMContext Context;
  auto M = buildAppModule(Context);
  if (llvm::verifyModule(*M, &llvm::errs())) return 1;
  if (!Output.empty()) {
    std::error_code EC;
    llvm::raw_fd_ostream File(Output, EC, llvm::sys::fs::OF_Text);
    if (EC) { llvm::errs() << EC.message() << '\n'; return 1; }
    M->print(File, nullptr);
    File.close();
    return File.has_error() ? 1 : 0;
  }
  Entry = M->getFunction("app");
  llvm::sys::DynamicLibrary::AddSymbol("lle_X_simPutPixel", reinterpret_cast<void *>(interpretPixel));
  llvm::sys::DynamicLibrary::AddSymbol("lle_X_simFlush", reinterpret_cast<void *>(interpretFlush));
  llvm::InitializeNativeTarget();
  llvm::InitializeNativeTargetAsmPrinter();
  std::string Error;
  std::unique_ptr<llvm::ExecutionEngine> EE(
      llvm::EngineBuilder(std::move(M)).setErrorStr(&Error)
          .setEngineKind(Jit ? llvm::EngineKind::JIT : llvm::EngineKind::Interpreter).create());
  if (!EE) { llvm::errs() << "ExecutionEngine: " << Error << '\n'; return 1; }
  EE->InstallLazyFunctionCreator([](const std::string &Name) -> void * {
    if (Name == "simPutPixel") return reinterpret_cast<void *>(putPixel);
    if (Name == "simFlush") return reinterpret_cast<void *>(flush);
    llvm::errs() << "Unresolved external function: " << Name << '\n';
    return nullptr;
  });
  EE->finalizeObject();
  Engine = EE.get();
  llvm::errs() << "IR verified; ExecutionEngine=" << (Jit ? "MCJIT" : "Interpreter") << '\n';
  return irgen_host_main();
}
