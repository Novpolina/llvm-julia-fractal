#include "llvm/ExecutionEngine/ExecutionEngine.h"
#include "llvm/ExecutionEngine/GenericValue.h"
#include "llvm/ExecutionEngine/MCJIT.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/Verifier.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/TargetSelect.h"
#include <array>
#include <fstream>
#include <iostream>
#include <map>
#include <sstream>
#include <stdexcept>
#include <vector>
using namespace llvm;
static constexpr unsigned RegisterCount = 16;
static uint32_t R[RegisterCount]{};
static int64_t signedValue(uint32_t a) {
  return a <= INT32_MAX ? int64_t(a) : int64_t(a) - 4294967296LL;
}
using Emulate = uint32_t (*)(uint32_t, uint32_t, uint32_t);
#define OP(name, count, expr)                                                  \
  static uint32_t do_##name(uint32_t a, uint32_t b, uint32_t c) {              \
    return uint32_t(expr);                                                     \
  }
#include "isa.def"
#undef OP
struct Spec {
  unsigned count;
  Emulate emulate;
};
static const std::map<std::string, Spec> Specs = {
#define OP(name, count, expr) {#name, {count, do_##name}},
#include "isa.def"
#undef OP
};
extern "C" int irgen_host_main();
#ifdef TRACE_HEADLESS
extern "C" void simPutPixel(int, int, int);
extern "C" void simFlush();
#else
extern "C" void __wrap_simPutPixel(int, int, int);
extern "C" void __wrap_simFlush();
#endif
static void do_PIXEL(uint32_t x, uint32_t y, uint32_t color) {
#ifdef TRACE_HEADLESS
  simPutPixel(int(signedValue(x)), int(signedValue(y)),
              int(signedValue(color)));
#else
  __wrap_simPutPixel(int(signedValue(x)), int(signedValue(y)),
                     int(signedValue(color)));
#endif
}
static void do_FLUSH() {
#ifdef TRACE_HEADLESS
  simFlush();
#else
  __wrap_simFlush();
#endif
}
struct Operand {
  bool reg;
  uint32_t value;
};
struct Inst {
  std::string op;
  unsigned dest = 0;
  std::vector<Operand> args;
  std::vector<std::string> labels;
  std::vector<size_t> targets;
};
static std::vector<Inst> Code;
static Operand operand(const std::string &s) {
  bool reg = !s.empty() && s[0] == 'r';
  std::string number = reg ? s.substr(1) : s;
  size_t used = 0;
  long long n = std::stoll(number, &used, 10);
  if (used != number.size() ||
      (reg ? (n < 0 || n >= RegisterCount) : (n < INT32_MIN || n > UINT32_MAX)))
    throw std::runtime_error("invalid operand: " + s);
  return {reg, uint32_t(n)};
}
static void parse(const std::string &path) {
  std::ifstream f(path);
  if (!f)
    throw std::runtime_error("cannot open ASM: " + path);
  std::map<std::string, size_t> labels;
  std::string line;
  unsigned lineNumber = 0;
  while (std::getline(f, line)) {
    ++lineNumber;
    line = line.substr(0, line.find(';'));
    std::istringstream in(line);
    std::vector<std::string> t;
    std::string s;
    while (in >> s)
      t.push_back(s);
    if (t.empty())
      continue;
    try {
      if (t[0].back() == ':') {
        if (t.size() != 1 || t[0].size() == 1 ||
            !labels.emplace(t[0].substr(0, t[0].size() - 1), Code.size())
                 .second)
          throw std::runtime_error("invalid or duplicate label");
        continue;
      }
      Inst i;
      i.op = t[0];
      auto spec = Specs.find(i.op);
      size_t expected = spec != Specs.end() ? spec->second.count + 2
                        : i.op == "PIXEL" || i.op == "BR"   ? 4
                        : i.op == "JMP"                     ? 2
                        : i.op == "FLUSH" || i.op == "HALT" ? 1
                                                            : 0;
      if (!expected || t.size() != expected)
        throw std::runtime_error("unknown opcode or incorrect arity");
      if (spec != Specs.end()) {
        auto d = operand(t[1]);
        if (!d.reg)
          throw std::runtime_error("destination must be a register");
        i.dest = d.value;
        for (size_t j = 2; j < t.size(); ++j)
          i.args.push_back(operand(t[j]));
      } else if (i.op == "PIXEL")
        for (size_t j = 1; j < 4; ++j)
          i.args.push_back(operand(t[j]));
      else if (i.op == "BR") {
        i.args.push_back(operand(t[1]));
        i.labels = {t[2], t[3]};
      } else if (i.op == "JMP")
        i.labels = {t[1]};
      Code.push_back(i);
    } catch (const std::exception &e) {
      throw std::runtime_error("line " + std::to_string(lineNumber) + ": " +
                               e.what());
    }
  }
  if (Code.empty())
    throw std::runtime_error("empty program");
  for (auto &i : Code)
    for (auto &label : i.labels) {
      auto it = labels.find(label);
      if (it == labels.end() || it->second >= Code.size())
        throw std::runtime_error("undefined or empty target: " + label);
      i.targets.push_back(it->second);
    }
  auto last = Code.back().op;
  if (last != "HALT" && last != "JMP" && last != "BR")
    throw std::runtime_error("program falls past end");
}
static uint32_t read(Operand a) { return a.reg ? R[a.value] : a.value; }
static void simulate() {
  size_t pc = 0;
  while (true) {
    auto &i = Code.at(pc);
    if (i.op == "HALT")
      return;
    if (i.op == "JMP") {
      pc = i.targets[0];
      continue;
    }
    if (i.op == "BR") {
      pc = i.targets[read(i.args[0]) ? 0 : 1];
      continue;
    }
    if (i.op == "PIXEL")
      do_PIXEL(read(i.args[0]), read(i.args[1]), read(i.args[2]));
    else if (i.op == "FLUSH")
      do_FLUSH();
    else {
      std::array<uint32_t, 3> a{};
      for (size_t j = 0; j < i.args.size(); ++j)
        a[j] = read(i.args[j]);
      R[i.dest] = Specs.at(i.op).emulate(a[0], a[1], a[2]);
    }
    ++pc;
  }
}
static Value *equivalent(IRBuilder<> &b, const std::string &op, Value *a,
                         Value *v, Value *c) {
  if (op == "MOV")
    return a;
  if (op == "ADD")
    return b.CreateAdd(a, v);
  if (op == "SUB")
    return b.CreateSub(a, v);
  if (op == "MUL")
    return b.CreateMul(a, v);
  if (op == "MADD")
    return b.CreateAdd(b.CreateMul(a, v), c);
  if (op == "AND")
    return b.CreateAnd(a, v);
  if (op == "OR")
    return b.CreateOr(a, v);
  if (op == "XOR")
    return b.CreateXor(a, v);
  if (op == "SHL")
    return b.CreateShl(a, b.CreateAnd(v, b.getInt32(31)));
  if (op == "SEL")
    return b.CreateSelect(b.CreateICmpNE(a, b.getInt32(0)), v, c);
  if (op == "SDIV" || op == "SREM" || op == "UDIV") {
    auto *zero = b.CreateICmpEQ(v, b.getInt32(0));
    auto *safe = b.CreateSelect(zero, b.getInt32(1), v);
    Value *result;
    if (op == "UDIV")
      result = b.CreateUDiv(a, safe);
    else {
      auto *x = b.CreateSExt(a, b.getInt64Ty()),
           *y = b.CreateSExt(safe, b.getInt64Ty());
      result =
          b.CreateTrunc(op == "SDIV" ? b.CreateSDiv(x, y) : b.CreateSRem(x, y),
                        b.getInt32Ty());
    }
    return b.CreateSelect(zero, b.getInt32(0), result);
  }
  CmpInst::Predicate pred;
  if (op == "EQ")
    pred = CmpInst::ICMP_EQ;
  else if (op == "SLT")
    pred = CmpInst::ICMP_SLT;
  else if (op == "SGT")
    pred = CmpInst::ICMP_SGT;
  else if (op == "ULT")
    pred = CmpInst::ICMP_ULT;
  else if (op == "UGT")
    pred = CmpInst::ICMP_UGT;
  else
    throw std::runtime_error("missing IR equivalent: " + op);
  return b.CreateZExt(b.CreateICmp(pred, a, v), b.getInt32Ty());
}
static std::unique_ptr<Module> generate(LLVMContext &ctx, bool external) {
  auto m = std::make_unique<Module>(
      external ? "julia.asm.extern" : "julia.asm.full", ctx);
  IRBuilder<> b(ctx);
  auto *ty = ArrayType::get(b.getInt32Ty(), RegisterCount);
  auto *regs = new GlobalVariable(*m, ty, false, GlobalValue::ExternalLinkage,
                                  nullptr, "registers");
  auto *f = Function::Create(FunctionType::get(b.getVoidTy(), false),
                             GlobalValue::ExternalLinkage, "asm_app", *m);
  std::vector<BasicBlock *> blocks;
  for (size_t pc = 0; pc < Code.size(); ++pc)
    blocks.push_back(BasicBlock::Create(ctx, "pc" + std::to_string(pc), f));
  for (size_t pc = 0; pc < Code.size(); ++pc) {
    auto &i = Code[pc];
    b.SetInsertPoint(blocks[pc]);
    auto ptr = [&](unsigned r) {  return b.CreateConstGEP2_32(ty,  regs,  0,  r); };
    auto val = [&](Operand o) -> Value * {
      if (o.reg)
        return b.CreateLoad(b.getInt32Ty(), ptr(o.value));
      return b.getInt32(o.value);
    };
    if (i.op == "HALT") {
      b.CreateRetVoid();
      continue;
    }
    if (i.op == "JMP") {
      b.CreateBr(blocks[i.targets[0]]);
      continue;
    }
    if (i.op == "BR") {
      b.CreateCondBr(b.CreateICmpNE(val(i.args[0]), b.getInt32(0)),
                     blocks[i.targets[0]], blocks[i.targets[1]]);
      continue;
    }
    std::vector<Value *> a;
    for (auto o : i.args)
      a.push_back(val(o));
    if (i.op == "PIXEL" || i.op == "FLUSH") {
      std::string name = external          ? "do_" + i.op
                         : i.op == "PIXEL" ? "simPutPixel"
                                           : "simFlush";
      b.CreateCall(
          m->getOrInsertFunction(
              name, FunctionType::get(
                        b.getVoidTy(),
                        std::vector<Type *>(a.size(), b.getInt32Ty()), false)),
          a);
    } else {
      while (a.size() < 3)
        a.push_back(b.getInt32(0));
      Value *result =
          external ? b.CreateCall(
                         m->getOrInsertFunction(
                             "do_" + i.op,
                             FunctionType::get(b.getInt32Ty(),
                                               {b.getInt32Ty(), b.getInt32Ty(),
                                                b.getInt32Ty()},
                                               false)),
                         a)
                   : equivalent(b, i.op, a[0], a[1], a[2]);
      b.CreateStore(result, ptr(i.dest));
    }
    b.CreateBr(blocks.at(pc + 1));
  }
  if (verifyModule(*m, &errs()))
    throw std::runtime_error("IR verification failed");
  return m;
}
static ExecutionEngine *EE;
static Function *Entry;
static bool Halted = false;
extern "C" void app() {
  if (EE)
    EE->runFunction(Entry, {});
  else
    simulate();
  Halted = true;
}
int main(int argc, char **argv) {
  try {
    if (argc != 3 && argc != 5)
      throw std::runtime_error("usage: asm-run file.s sim|extern|full [--emit "
                               "file.ll | --check-registers file.txt]");
    std::string mode = argv[2];
    if (mode != "sim" && mode != "extern" && mode != "full")
      throw std::runtime_error("invalid mode");
    bool emit = argc == 5 && std::string(argv[3]) == "--emit";
    bool check = argc == 5 && std::string(argv[3]) == "--check-registers";
    if (argc == 5 && !emit && !check)
      throw std::runtime_error("invalid option");
    if (emit && mode == "sim")
      throw std::runtime_error("simulation does not generate IR");
    parse(argv[1]);
    LLVMContext ctx;
    std::unique_ptr<ExecutionEngine> engine;
    if (mode != "sim") {
      auto m = generate(ctx, mode == "extern");
      if (emit) {
        std::error_code ec;
        raw_fd_ostream out(argv[4], ec, sys::fs::OF_Text);
        if (ec)
          throw std::runtime_error(ec.message());
        m->print(out, nullptr);
        out.close();
        return out.has_error() ? 1 : 0;
      }
      Entry = m->getFunction("asm_app");
      auto *regs = m->getNamedGlobal("registers");
      InitializeNativeTarget();
      InitializeNativeTargetAsmPrinter();
      std::string error;
      engine.reset(EngineBuilder(std::move(m))
                       .setEngineKind(EngineKind::JIT)
                       .setErrorStr(&error)
                       .create());
      if (!engine)
        throw std::runtime_error(error);
      engine->addGlobalMapping(regs, R);
      engine->InstallLazyFunctionCreator([](const std::string &n) -> void * {
        if (n == "do_PIXEL" || n == "simPutPixel")
          return reinterpret_cast<void *>(do_PIXEL);
        if (n == "do_FLUSH" || n == "simFlush")
          return reinterpret_cast<void *>(do_FLUSH);
        if (n.rfind("do_", 0) == 0) {
          auto s = Specs.find(n.substr(3));
          if (s != Specs.end())
            return reinterpret_cast<void *>(s->second.emulate);
        }
        return nullptr;
      });
      engine->finalizeObject();
      EE = engine.get();
    }
    if (check) {
      app();
      std::ofstream out(argv[4]);
      for (auto r : R)
        out << r << '\n';
      if (!out)
        throw std::runtime_error("cannot write register dump");
      return 0;
    }
    int status = irgen_host_main();
    return Halted ? 0 : status;
  } catch (const std::exception &e) {
    std::cerr << e.what() << '\n';
    return 1;
  }
}
