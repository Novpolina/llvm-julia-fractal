%skeleton "lalr1.cc"
%require "3.8"
%define api.value.type variant
%define api.token.constructor
%define parse.error detailed
%define parse.lac full
%locations
%parse-param { j32::Program &program }

%code requires {
  #include "ast.h"
}
%code {
  #include <stdexcept>
  yy::parser::symbol_type yylex();
  using namespace j32;

  // Move subtrees into the argument list without copying nested expressions.
  template<class... T>
  std::vector<Expr> args(T&... items) {
    std::vector<Expr> result;
    (result.push_back(std::move(items)), ...);
    return result;
  }
}

%token <std::string> ID "identifier" NUMBER "integer"
%token FN "fn" RETURN "return" APP "app" LET "let" IF "if" ELSE "else"
%token WHILE "while" FOR "for" IN "in" RANGE ".." BREAK "break"
%token PIXEL "pixel" PRESENT "present"
%token EQ "==" NE "!=" LE "<=" GE ">=" SHL "<<" LAND "&&" LOR "||"

%left LOR
%left LAND
%left '|'
%left '^'
%left '&'
%left EQ NE
%left '<' LE '>' GE
%left SHL
%left '+' '-'
%left '*' '/' '%'
%precedence UNARY

%type <std::vector<std::string>> parameters names
%type <std::vector<j32::Expr>> arguments expressions
%type <j32::Block> block statements alternative
%type <j32::Stmt> stmt
%type <j32::Expr> expr

%%
program: routines APP block { program.app = std::move($3); };
routines:
    %empty
  | routines FN ID '(' parameters ')' '{' statements RETURN expr ';' '}'
      { program.routines.push_back({@3.begin.line, $3, std::move($5),
                                    std::move($8), std::move($10)}); }
;
parameters: %empty {} | names { $$ = std::move($1); };
names:
    ID { $$.push_back($1); }
  | names ',' ID { $$ = std::move($1); $$.push_back($3); }
;
block: '{' statements '}' { $$ = std::move($2); };
statements:
    %empty {}
  | statements stmt { $$ = std::move($1); $$.push_back(std::move($2)); }
;
alternative: %empty {} | ELSE block { $$ = std::move($2); };
stmt:
    LET ID '=' expr ';' { $$ = {Stmt::Let, @1.begin.line, $2, args($4), {}, {}}; }
  | ID '=' expr ';'     { $$ = {Stmt::Assign, @1.begin.line, $1, args($3), {}, {}}; }
  | IF expr block alternative
      { $$ = {Stmt::If, @1.begin.line, {}, args($2), std::move($3), std::move($4)}; }
  | WHILE expr block
      { $$ = {Stmt::While, @1.begin.line, {}, args($2), std::move($3), {}}; }
  | FOR ID IN expr RANGE expr block
      { $$ = {Stmt::For, @1.begin.line, $2, args($4, $6), std::move($7), {}}; }
  | BREAK ';' { $$ = {Stmt::Break, @1.begin.line, {}, {}, {}, {}}; }
  | PIXEL '(' expr ',' expr ',' expr ')' ';'
      { $$ = {Stmt::Pixel, @1.begin.line, {}, args($3, $5, $7), {}, {}}; }
  | PRESENT ';' { $$ = {Stmt::Present, @1.begin.line, {}, {}, {}, {}}; }
;
arguments: %empty {} | expressions { $$ = std::move($1); };
expressions:
    expr { $$ = args($1); }
  | expressions ',' expr { $$ = std::move($1); $$.push_back(std::move($3)); }
;
expr:
    NUMBER { $$ = {Expr::Literal, @1.begin.line, $1, {}}; }
  | ID { $$ = {Expr::Variable, @1.begin.line, $1, {}}; }
  | ID '(' arguments ')' { $$ = {Expr::Call, @1.begin.line, $1, std::move($3)}; }
  | '(' expr ')' { $$ = std::move($2); }
  | '-' expr %prec UNARY { $$ = {Expr::Unary, @1.begin.line, "-", args($2)}; }
  | '!' expr %prec UNARY { $$ = {Expr::Unary, @1.begin.line, "!", args($2)}; }
  | expr '+' expr { $$ = {Expr::Binary, @2.begin.line, "+", args($1, $3)}; }
  | expr '-' expr { $$ = {Expr::Binary, @2.begin.line, "-", args($1, $3)}; }
  | expr '*' expr { $$ = {Expr::Binary, @2.begin.line, "*", args($1, $3)}; }
  | expr '/' expr { $$ = {Expr::Binary, @2.begin.line, "/", args($1, $3)}; }
  | expr '%' expr { $$ = {Expr::Binary, @2.begin.line, "%", args($1, $3)}; }
  | expr SHL expr { $$ = {Expr::Binary, @2.begin.line, "<<", args($1, $3)}; }
  | expr '&' expr { $$ = {Expr::Binary, @2.begin.line, "&", args($1, $3)}; }
  | expr '|' expr { $$ = {Expr::Binary, @2.begin.line, "|", args($1, $3)}; }
  | expr '^' expr { $$ = {Expr::Binary, @2.begin.line, "^", args($1, $3)}; }
  | expr EQ expr { $$ = {Expr::Binary, @2.begin.line, "==", args($1, $3)}; }
  | expr NE expr { $$ = {Expr::Binary, @2.begin.line, "!=", args($1, $3)}; }
  | expr '<' expr { $$ = {Expr::Binary, @2.begin.line, "<", args($1, $3)}; }
  | expr '>' expr { $$ = {Expr::Binary, @2.begin.line, ">", args($1, $3)}; }
  | expr LE expr { $$ = {Expr::Binary, @2.begin.line, "<=", args($1, $3)}; }
  | expr GE expr { $$ = {Expr::Binary, @2.begin.line, ">=", args($1, $3)}; }
  | expr LAND expr { $$ = {Expr::Binary, @2.begin.line, "&&", args($1, $3)}; }
  | expr LOR expr { $$ = {Expr::Binary, @2.begin.line, "||", args($1, $3)}; }
;
%%
void yy::parser::error(const location_type &loc, const std::string &message) {
  throw std::runtime_error("line " + std::to_string(loc.begin.line) + ": " + message);
}
