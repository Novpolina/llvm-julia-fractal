#include "codegen.h"
#include "llvm/IR/Dominators.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/Verifier.h"
#include "llvm/Transforms/Utils/PromoteMemToReg.h"
#include <map>
#include <stdexcept>

using namespace llvm;
using namespace j32;

namespace {
[[noreturn]] void error(int line, const std::string &message) {
  throw std::runtime_error("line " + std::to_string(line) + ": " + message);
}

struct Local {
  AllocaInst *slot;
  bool readonly;
};

class Generator {
  LLVMContext &ctx;
  IRBuilder<> b;
  Module &module;
  IntegerType *word;
  Function *fn = nullptr;
  std::map<std::string, Function *> functions;
  std::vector<std::map<std::string, Local>> scopes;
  std::vector<BasicBlock *> exits;

  BasicBlock *block(StringRef name) { return BasicBlock::Create(ctx, name, fn); }
  Value *truth(Value *v) { return b.CreateICmpNE(v, b.getInt32(0)); }
  Value *boolean(Value *v) { return b.CreateZExt(v, word); }

  AllocaInst *declare(const std::string &name, int line, Value *init,
                      bool readonly = false) {
    if (scopes.back().count(name)) error(line, "duplicate variable " + name);
    // Allocate once per call, even when the declaration is inside a loop.
    IRBuilder<> entry(&fn->getEntryBlock(), fn->getEntryBlock().begin());
    auto *slot = entry.CreateAlloca(word, nullptr, name);
    scopes.back().emplace(name, Local{slot, readonly});
    b.CreateStore(init, slot);
    return slot;
  }

  Local lookup(const std::string &name, int line) {
    for (auto s = scopes.rbegin(); s != scopes.rend(); ++s)
      if (s->count(name)) return s->at(name);
    error(line, "unknown variable " + name);
  }

  // Julia32 division is total. Widen signed operands for INT_MIN / -1.
  Value *divide(StringRef op, Value *x, Value *y) {
    auto *nonzero = truth(y);
    auto *safe = b.CreateSelect(nonzero, y, b.getInt32(1));
    Value *result;
    if (op == "udiv") {
      result = b.CreateUDiv(x, safe);
    } else {
      auto *a = b.CreateSExt(x, b.getInt64Ty());
      auto *d = b.CreateSExt(safe, b.getInt64Ty());
      result = b.CreateTrunc(op == "/" ? b.CreateSDiv(a, d) : b.CreateSRem(a, d), word);
    }
    return b.CreateSelect(nonzero, result, b.getInt32(0));
  }

  Value *logical(const Expr &e, Value *lhs) {
    bool isOr = e.text == "||";
    auto *start = b.GetInsertBlock();
    auto *rhs = block("logic.rhs");
    auto *done = block("logic.end");
    b.CreateCondBr(truth(lhs), isOr ? done : rhs, isOr ? rhs : done);
    b.SetInsertPoint(rhs);
    auto *value = boolean(truth(expression(e.args[1])));
    auto *from = b.GetInsertBlock(); // RHS may itself contain a branch.
    b.CreateBr(done);
    b.SetInsertPoint(done);
    auto *result = b.CreatePHI(word, 2);
    result->addIncoming(b.getInt32(isOr), start);
    result->addIncoming(value, from);
    return result;
  }

  std::vector<Value *> arguments(const std::vector<Expr> &args) {
    std::vector<Value *> values;
    for (const auto &arg : args) values.push_back(expression(arg));
    return values;
  }

  Value *call(const Expr &e) {
    const auto &name = e.text;
    auto args = arguments(e.args);
    auto count = [&](size_t n) {
      if (args.size() != n) error(e.line, "wrong argument count for " + name);
    };
    if (name == "madd") {
      count(3);
      return b.CreateAdd(b.CreateMul(args[0], args[1]), args[2]);
    }
    if (name == "udiv") {
      count(2);
      return divide(name, args[0], args[1]);
    }
    if (!functions.count(name)) error(e.line, "unknown function " + name);
    auto *callee = functions.at(name);
    count(callee->arg_size());
    return b.CreateCall(callee, args);
  }

  Value *expression(const Expr &e) {
    const auto &op = e.text;
    if (e.kind == Expr::Literal) {
      StringRef digits(op);
      bool hex = digits.consume_front("0x") || digits.consume_front("0X");
      uint32_t n;
      if (digits.getAsInteger(hex ? 16 : 10, n))
        error(e.line, "integer literal exceeds 32 bits");
      return b.getInt32(n);
    }
    if (e.kind == Expr::Variable)
      return b.CreateLoad(word, lookup(op, e.line).slot);
    if (e.kind == Expr::Call) return call(e);
    auto *x = expression(e.args[0]);
    if (e.kind == Expr::Unary)
      return op == "-" ? b.CreateNeg(x) : boolean(b.CreateNot(truth(x)));
    if (op == "&&" || op == "||") return logical(e, x);
    auto *y = expression(e.args[1]);
    if (op == "+") return b.CreateAdd(x, y);
    if (op == "-") return b.CreateSub(x, y);
    if (op == "*") return b.CreateMul(x, y);
    if (op == "/" || op == "%") return divide(op, x, y);
    if (op == "<<") return b.CreateShl(x, b.CreateAnd(y, b.getInt32(31)));
    if (op == "&") return b.CreateAnd(x, y);
    if (op == "|") return b.CreateOr(x, y);
    if (op == "^") return b.CreateXor(x, y);
    if (op == "==") return boolean(b.CreateICmpEQ(x, y));
    if (op == "!=") return boolean(b.CreateICmpNE(x, y));
    if (op == "<") return boolean(b.CreateICmpSLT(x, y));
    if (op == ">") return boolean(b.CreateICmpSGT(x, y));
    if (op == "<=") return boolean(b.CreateICmpSLE(x, y));
    if (op == ">=") return boolean(b.CreateICmpSGE(x, y));
    error(e.line, "unknown operator " + op);
  }

  void conditional(const Stmt &s) {
    auto *yes = block("if.then");
    auto *no = block("if.else");
    auto *done = block("if.end");
    b.CreateCondBr(truth(expression(s.args[0])), yes, no);
    auto branch = [&](BasicBlock *bb, const Block &body) {
      b.SetInsertPoint(bb);
      scopes.emplace_back();
      statements(body);
      scopes.pop_back();
      if (!b.GetInsertBlock()->getTerminator()) b.CreateBr(done);
    };
    branch(yes, s.body);
    branch(no, s.alternative);
    if (done->use_empty()) done->eraseFromParent(); // both arms break
    else b.SetInsertPoint(done);
  }

  void loop(const Stmt &s) {
    auto *test = block("loop.test");
    auto *body = block("loop.body");
    auto *done = block("loop.end");
    scopes.emplace_back();
    AllocaInst *index = nullptr;
    Value *limit = nullptr;
    if (s.kind == Stmt::For) {
      auto *first = expression(s.args[0]);
      limit = expression(s.args[1]);
      index = declare(s.name, s.line, first, true);
    }
    b.CreateBr(test);
    b.SetInsertPoint(test);
    auto *condition = index ? b.CreateICmpSLT(b.CreateLoad(word, index), limit)
                            : truth(expression(s.args[0]));
    b.CreateCondBr(condition, body, done);
    b.SetInsertPoint(body);
    exits.push_back(done);
    statements(s.body);
    exits.pop_back();
    scopes.pop_back();
    if (!b.GetInsertBlock()->getTerminator()) {
      if (index)
        b.CreateStore(b.CreateAdd(b.CreateLoad(word, index), b.getInt32(1)), index);
      b.CreateBr(test);
    }
    b.SetInsertPoint(done);
  }

  void statements(const Block &body) {
    for (const auto &s : body) {
      if (b.GetInsertBlock()->getTerminator()) error(s.line, "unreachable statement");
      switch (s.kind) {
      case Stmt::Let:
        declare(s.name, s.line, expression(s.args[0]));
        break;
      case Stmt::Assign: {
        auto local = lookup(s.name, s.line);
        if (local.readonly) error(s.line, "read-only loop index " + s.name);
        b.CreateStore(expression(s.args[0]), local.slot);
        break;
      }
      case Stmt::If: conditional(s); break;
      case Stmt::While:
      case Stmt::For: loop(s); break;
      case Stmt::Break:
        if (exits.empty()) error(s.line, "break outside loop");
        b.CreateBr(exits.back());
        break;
      case Stmt::Pixel:
        b.CreateCall(module.getOrInsertFunction("simPutPixel", b.getVoidTy(), word, word, word),
                     arguments(s.args));
        break;
      case Stmt::Present:
        b.CreateCall(module.getOrInsertFunction("simFlush", b.getVoidTy()));
        break;
      }
    }
  }

public:
  Generator(LLVMContext &ctx, Module &module)
      : ctx(ctx), b(ctx), module(module), word(b.getInt32Ty()) {}

  void generate(const Program &program) {
    for (const auto &r : program.routines) {
      if (functions.count(r.name) || r.name == "madd" || r.name == "udiv")
        error(r.line, "duplicate function " + r.name);
      auto *type = FunctionType::get(word, std::vector<Type *>(r.params.size(), word), false);
      fn = Function::Create(type, Function::InternalLinkage, "j32." + r.name, module);
      b.SetInsertPoint(block("entry"));
      scopes.emplace_back();
      for (auto &arg : fn->args())
        declare(r.params[arg.getArgNo()], r.line, &arg);
      statements(r.body);
      b.CreateRet(expression(r.result));
      scopes.pop_back();
      functions.emplace(r.name, fn);
    }
    fn = Function::Create(FunctionType::get(b.getVoidTy(), false),
                          Function::ExternalLinkage, "app", module);
    b.SetInsertPoint(block("entry"));
    scopes.emplace_back();
    statements(program.app);
    b.CreateRetVoid();
  }
};
} // namespace

std::unique_ptr<Module> compile(const Program &program, LLVMContext &ctx) {
  auto m = std::make_unique<Module>("J32", ctx);
  Generator(ctx, *m).generate(program);
  if (verifyModule(*m, &errs())) throw std::runtime_error("invalid generated IR");
  // Convert mutable locals to SSA, inserting phi at joins and loop headers.
  for (auto &fn : *m) {
    if (fn.isDeclaration()) continue;
    SmallVector<AllocaInst *> slots;
    for (auto &i : fn.getEntryBlock())
      if (auto *slot = dyn_cast<AllocaInst>(&i)) slots.push_back(slot);
    DominatorTree dt(fn);
    PromoteMemToReg(slots, dt);
  }
  if (verifyModule(*m, &errs())) throw std::runtime_error("invalid SSA form");
  return m;
}
