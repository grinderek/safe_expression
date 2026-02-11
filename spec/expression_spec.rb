# frozen_string_literal: true

require "rspec"
require_relative "spec_helper"

RSpec.describe SafeExpression::Expression do
  def eval_expr(expr, vars = {})
    described_class.new(expr).evaluate(vars)
  end

  it "respects arithmetic precedence" do
    expect(eval_expr("1 + 2 * 3")).to eq(7.0)
    expect(eval_expr("(1 + 2) * 3")).to eq(9.0)
  end

  it "supports unary minus" do
    expect(eval_expr("-1")).to eq(-1.0)
    expect(eval_expr("-(1 + 2)")).to eq(-3.0)
    expect(eval_expr("-x", { "x" => 5.0 })).to eq(-5.0)
  end

  it "treats exponent as right-associative" do
    expect(eval_expr("2 ^ 3 ^ 2")).to eq(512.0)
  end

  it "evaluates whitelisted functions" do
    expect(eval_expr("max(1, 2, 3)")).to eq(3.0)
    expect(eval_expr("round(2.4)")).to eq(2.0)
    expect(eval_expr("round(2.46, 1)")).to eq(2.5)
  end

  it "evaluates string functions" do
    expect(eval_expr("contains('abc', 'b')")).to eq(true)
    expect(eval_expr("upper('abc')")).to eq("ABC")
  end

  it "can list variables and functions" do
    e = described_class.new("a + max(b, 2)")
    expect(e.variables).to matcch_array(["a", "b"])
    expect(e.functions).to eq(["max"])
  end

  it "raises ParseError on invalid input" do
    expect { eval_expr("") }.to raise_error(described_class::ParseError)
    expect { eval_expr("(1 + 2") }.to raise_error(described_class::ParseError)
    expect { eval_expr("unknown_fn(1)") }.to raise_error(described_class::ParseError)
  end
end
