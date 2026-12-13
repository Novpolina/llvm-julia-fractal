%option noyywrap nounput noinput nodefault
%{
#include "parser.hpp"
using P = yy::parser;
#define YY_DECL P::symbol_type yylex()
static yy::location loc;
#define YY_USER_ACTION loc.step(); loc.columns(yyleng);
%}
%%
[ \t\r]+         {}
\n               { loc.lines(); }
"//"[^\n]*       {}
"fn"             { return P::make_FN(loc); }
"return"         { return P::make_RETURN(loc); }
"app"            { return P::make_APP(loc); }
"let"            { return P::make_LET(loc); }
"if"             { return P::make_IF(loc); }
"else"           { return P::make_ELSE(loc); }
"while"          { return P::make_WHILE(loc); }
"for"            { return P::make_FOR(loc); }
"in"             { return P::make_IN(loc); }
".."             { return P::make_RANGE(loc); }
"break"          { return P::make_BREAK(loc); }
"pixel"          { return P::make_PIXEL(loc); }
"present"        { return P::make_PRESENT(loc); }
"=="             { return P::make_EQ(loc); }
"!="             { return P::make_NE(loc); }
"<="             { return P::make_LE(loc); }
">="             { return P::make_GE(loc); }
"<<"             { return P::make_SHL(loc); }
"&&"             { return P::make_LAND(loc); }
"||"             { return P::make_LOR(loc); }
[0-9]+|0[xX][0-9a-fA-F]+   { return P::make_NUMBER(yytext, loc); }
[a-zA-Z_][a-zA-Z_0-9]*     { return P::make_ID(yytext, loc); }
[-+*/%<>=!&|^(){},;]       { return P::symbol_type(yytext[0], loc); }
.                { throw P::syntax_error(loc, "invalid character"); }
<<EOF>>          { loc.step(); return P::make_YYEOF(loc); }
%%
