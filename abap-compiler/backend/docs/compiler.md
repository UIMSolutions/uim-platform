# Compiler reference

The pipeline (`domain/services/pipeline.d`) runs four stages. A syntax check (`checkOnly`) skips the last one, and so does any run that has errors.

1. **Lexer** (`lexer.d`): keywords, names (incl. namespaces `/UIM/`), numbers, literals `'…'` (`''` escapes a quote) and `` `…` ``, string templates `|…|`, comments (`*` in column 1, `"` to the end of the line), operators (`->`, `=>`, `+=` …), the period, the colon and commas.
2. **Parser** (`parser.d`): statements up to a period. Chained statements (`WRITE: a, b.`) become one statement per comma, each with the shared prefix.
3. **Semantic analysis** (`semantic_analyser.d`):
   - block structure (IF, CASE, DO, WHILE, LOOP, TRY, FORM, FUNCTION, MODULE, METHOD, CLASS, INTERFACE, SELECT, AT)
   - statements that belong inside a block (ELSE, ELSEIF, WHEN, CATCH, CLEANUP …)
   - duplicate declarations per context
   - the introductory statement of the program type
   - obsolete statements
4. **Code generator** (`code_generator.d`): one line per statement, `line  depth  KEYWORD  operands`. Assignments appear as `ASSIGN`. A header line `; program <name>` comes first and a trailer `; <n> statements` comes last.

## Diagnostics

Every message is stored as a code plus its arguments and rendered in the caller's language (English or German).

| Code | Severity | Message (en) |
|---|---|---|
| ABAP-L001 | error | Literal opened with {0} is not closed on this line |
| ABAP-P001 | error | Statement '{0}' is not terminated by a period |
| ABAP-P002 | error | Chained statement without operands after ':' |
| ABAP-S001 | error | '{0}' without matching '{1}' |
| ABAP-S002 | error | Block '{0}' is not closed: '{1}' is missing |
| ABAP-S003 | error | '{0}' is already declared in this context |
| ABAP-S004 | error | '{0}' is only allowed inside '{1}' |
| ABAP-S005 | error | '{0}' does not introduce a program of type {1} |
| ABAP-W001 | warning | PERFORM (subroutine call) is obsolete in ABAP Objects: call a method instead |
| ABAP-W002 | warning | The program does not start with its introductory statement ({0}) |
| ABAP-W003 | warning | Unknown statement '{0}' |
| ABAP-I001 | info | '{0}' is obsolete: use the modern syntax (assignments, internal tables without header lines) |

A run succeeds when it has no errors. Warnings and hints do not fail a compilation.

## Program types and introductory statements

| Type | Introductory statement |
|---|---|
| report | REPORT or PROGRAM |
| include | (none) |
| modulePool | PROGRAM |
| functionGroup | FUNCTION-POOL |
| classPool | CLASS-POOL or CLASS … DEFINITION |
| interfacePool | INTERFACE-POOL or INTERFACE |
| subroutinePool | PROGRAM |
| typePool | TYPE-POOL |
