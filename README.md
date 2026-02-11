# SafeExpression

A small, dependency-free Ruby expression engine.

## Why

Useful when you need user-defined formulas (custom fields, rule engines, configuration-driven calculations) but you do not want to execute Ruby code via `eval`.

## Features

- Tokenizer + shunting-yard (RPN) parser
- Strict whitelist of operators and functions
- Variables are provided explicitly via a Hash

## Language

Operators:

- Arithmetic: `+ - * / ^`
- Comparisons: `== != > >= < <=`
- Boolean: `&& || !`

Keywords:

- `and` / `or` / `not`
- `true` / `false`

Functions (whitelisted):

- Numeric: `abs, round, ceil, floor, min, max, clamp, coalesce, sqrt, log, exp, pow`
- String: `lower, upper, length, contains, starts_with, ends_with`
- Conditional: `if(cond, a, b)`

## Usage

```ruby
require "safe_expression"

expr = SafeExpression::Expression.new("round((gross_rate / aqh) * 1000, 2)")
value = expr.evaluate({ "gross_rate" => 12.5, "aqh" => 2.0 })
# => 6250.0

expr.variables
# => ["gross_rate", "aqh"]
```
