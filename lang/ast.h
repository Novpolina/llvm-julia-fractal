#pragma once
#include <string>
#include <vector>

namespace j32 {
struct Expr {
  enum Kind { Literal, Variable, Call, Unary, Binary } kind;
  int line;
  std::string text;
  std::vector<Expr> args;
};

struct Stmt {
  enum Kind { Let, Assign, If, While, For, Break, Pixel, Present } kind;
  int line;
  std::string name;
  std::vector<Expr> args;
  std::vector<Stmt> body, alternative;
};
using Block = std::vector<Stmt>;

struct Routine {
  int line;
  std::string name;
  std::vector<std::string> params;
  Block body;
  Expr result;
};

struct Program {
  std::vector<Routine> routines;
  Block app;
};
}
