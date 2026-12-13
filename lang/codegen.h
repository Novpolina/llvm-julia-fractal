#pragma once
#include "ast.h"
#include "llvm/IR/Module.h"
#include <memory>

std::unique_ptr<llvm::Module> compile(const j32::Program &, llvm::LLVMContext &);
