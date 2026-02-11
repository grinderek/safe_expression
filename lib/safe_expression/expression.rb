# frozen_string_literal: true

module SafeExpression
  class Expression
    class ParseError < StandardError; end

    OPERATORS = {
      "||" => { precedence: 0, assoc: :left, arity: 2 },
      "&&" => { precedence: 1, assoc: :left, arity: 2 },
      "==" => { precedence: 2, assoc: :left, arity: 2 },
      "!=" => { precedence: 2, assoc: :left, arity: 2 },
      ">" => { precedence: 2, assoc: :left, arity: 2 },
      ">=" => { precedence: 2, assoc: :left, arity: 2 },
      "<" => { precedence: 2, assoc: :left, arity: 2 },
      "<=" => { precedence: 2, assoc: :left, arity: 2 },
      "+" => { precedence: 3, assoc: :left, arity: 2 },
      "-" => { precedence: 3, assoc: :left, arity: 2 },
      "*" => { precedence: 4, assoc: :left, arity: 2 },
      "/" => { precedence: 4, assoc: :left, arity: 2 },
      "^" => { precedence: 5, assoc: :right, arity: 2 },
      "!" => { precedence: 6, assoc: :right, arity: 1 }
    }.freeze

    FUNCTIONS = {
      "abs" => ->(a) { a.nil? ? nil : a.abs },
      "round" => ->(a, n = 0) { a.nil? ? nil : a.round(n.to_i) },
      "ceil" => ->(a) { a.nil? ? nil : a.ceil },
      "floor" => ->(a) { a.nil? ? nil : a.floor },
      "min" => ->(*args) { args.compact.min },
      "max" => ->(*args) { args.compact.max },
      "clamp" => ->(x, min, max) { [min, [x, max].min].max if x && min && max },
      "coalesce" => ->(*args) { args.find { |v| !v.nil? } },
      "sqrt" => ->(a) { a.nil? ? nil : Math.sqrt(a) },
      "log" => ->(a) { a.nil? ? nil : Math.log(a) },
      "exp" => ->(a) { a.nil? ? nil : Math.exp(a) },
      "pow" => ->(a, b) { a.nil? || b.nil? ? nil : a**b },
      "lower" => ->(a) { a.nil? ? nil : a.to_s.downcase },
      "upper" => ->(a) { a.nil? ? nil : a.to_s.upcase },
      "length" => ->(a) { a.nil? ? nil : a.to_s.length },
      "contains" => ->(a, b) { a && b ? a.to_s.include?(b.to_s) : nil },
      "starts_with" => ->(a, b) { a && b ? a.to_s.start_with?(b.to_s) : nil },
      "ends_with" => ->(a, b) { a && b ? a.to_s.end_with?(b.to_s) : nil },
      "if" => lambda { |cond, a, b|
        cond ? a : b
      }
    }.freeze

    def initialize(expression)
      @expression = expression.to_s.strip
      raise ParseError, "empty expression" if @expression.empty?
    end

    def variables
      tokens = tokenize(@expression)
      functions = tokens.select { |t| t[:type] == :function }.map { |t| t[:value] }
      vars = tokens.select { |t| t[:type] == :identifier }.map { |t| t[:value] }
      vars - functions
    end

    def functions
      tokens = tokenize(@expression)
      tokens.select { |t| t[:type] == :function }.map { |t| t[:value] }.uniq
    end

    def evaluate(variables = {})
      rpn = to_rpn(tokenize(@expression))
      eval_rpn(rpn, variables || {})
    end

    def self.allowed_functions
      FUNCTIONS.keys
    end

    def self.allowed_operators
      OPERATORS.keys
    end

    def self.allowed_keywords
      %w[and or not true false]
    end

    private

    def tokenize(expr)
      tokens = []
      i = 0
      prev_type = nil

      while i < expr.length
        ch = expr[i]

        if ch =~ /\s/
          i += 1
          next
        end

        if ch == "-" && unary_context?(prev_type)
          j = i + 1
          j += 1 while j < expr.length && expr[j] =~ /\s/
          nxt = j < expr.length ? expr[j] : nil

          if nxt && (nxt =~ /[0-9]/ || nxt == ".")
            num = read_number(expr, j)
            tokens << { type: :number, value: -num[:value] }
            i = num[:index]
            prev_type = :number
            next
          end

          tokens << { type: :number, value: 0.0 }
          tokens << { type: :operator, value: "-", arity: OPERATORS["-"][:arity] }
          i += 1
          prev_type = :operator
          next
        end

        if ch =~ /[0-9]/ || ch == "."
          num = read_number(expr, i)
          tokens << { type: :number, value: num[:value] }
          i = num[:index]
          prev_type = :number
          next
        end

        if ch == "\"" || ch == "'"
          str = read_string(expr, i)
          tokens << { type: :string, value: str[:value] }
          i = str[:index]
          prev_type = :string
          next
        end

        op = read_operator(expr, i)
        if op
          tokens << { type: :operator, value: op[:value], arity: OPERATORS[op[:value]][:arity] }
          i = op[:index]
          prev_type = :operator
          next
        end

        if ch =~ /[A-Za-z_]/
          ident = read_identifier(expr, i)
          i = ident[:index]
          keyword = ident[:value].downcase

          if keyword == "true" || keyword == "false"
            tokens << { type: :boolean, value: keyword == "true" }
            prev_type = :boolean
            next
          end

          if keyword == "and" || keyword == "or"
            op_value = keyword == "and" ? "&&" : "||"
            tokens << { type: :operator, value: op_value, arity: OPERATORS[op_value][:arity] }
            prev_type = :operator
            next
          end

          if keyword == "not"
            tokens << { type: :operator, value: "!", arity: OPERATORS["!"][:arity] }
            prev_type = :operator
            next
          end

          j = i
          j += 1 while j < expr.length && expr[j] =~ /\s/
          if j < expr.length && expr[j] == "("
            tokens << { type: :function, value: ident[:value] }
            prev_type = :function
          else
            tokens << { type: :identifier, value: ident[:value] }
            prev_type = :identifier
          end
          next
        end

        if ch == "("
          tokens << { type: :lparen, value: ch }
          i += 1
          prev_type = :lparen
          next
        end

        if ch == ")"
          tokens << { type: :rparen, value: ch }
          i += 1
          prev_type = :rparen
          next
        end

        if ch == ","
          tokens << { type: :comma, value: ch }
          i += 1
          prev_type = :comma
          next
        end

        raise ParseError, "invalid character '#{ch}'"
      end

      tokens
    end

    def unary_context?(prev_type)
      prev_type.nil? || prev_type == :operator || prev_type == :lparen || prev_type == :comma
    end

    def read_operator(expr, start)
      two = expr[start, 2]
      return { value: two, index: start + 2 } if %w[<= >= == != && ||].include?(two)

      one = expr[start, 1]
      return { value: one, index: start + 1 } if %w[< > + - * / ^ !].include?(one)

      nil
    end

    def read_number(expr, start)
      i = start
      digits_before = 0
      digits_after = 0

      while i < expr.length && expr[i] =~ /[0-9]/
        digits_before += 1
        i += 1
      end

      if i < expr.length && expr[i] == "."
        i += 1
        while i < expr.length && expr[i] =~ /[0-9]/
          digits_after += 1
          i += 1
        end
      end

      if digits_before.zero? && digits_after.zero?
        raise ParseError, "invalid number"
      end

      if i < expr.length && (expr[i] == "e" || expr[i] == "E")
        j = i + 1
        j += 1 if j < expr.length && (expr[j] == "+" || expr[j] == "-")
        exp_digits = 0
        while j < expr.length && expr[j] =~ /[0-9]/
          exp_digits += 1
          j += 1
        end
        raise ParseError, "invalid number" if exp_digits.zero?
        i = j
      end

      str = expr[start...i]
      { value: Float(str), index: i }
    rescue ArgumentError
      raise ParseError, "invalid number"
    end

    def read_identifier(expr, start)
      i = start
      i += 1 while i < expr.length && expr[i] =~ /[A-Za-z0-9_]/
      { value: expr[start...i], index: i }
    end

    def read_string(expr, start)
      quote = expr[start]
      i = start + 1
      value = +""

      while i < expr.length
        ch = expr[i]

        if ch == "\\"
          next_char = expr[i + 1]
          raise ParseError, "invalid escape" unless next_char
          value << unescape_char(next_char)
          i += 2
          next
        end

        if ch == quote
          return { value: value, index: i + 1 }
        end

        value << ch
        i += 1
      end

      raise ParseError, "unterminated string"
    end

    def unescape_char(ch)
      case ch
      when "n" then "\n"
      when "t" then "\t"
      when "r" then "\r"
      when "\\" then "\\"
      when "\"" then "\""
      when "'" then "'"
      else ch
      end
    end

    def to_rpn(tokens)
      output = []
      stack = []
      call_stack = []
      prev_type = nil

      tokens.each do |token|
        case token[:type]
        when :number, :identifier, :boolean, :string
          output << token
          if call_stack.any? && call_stack.last[:expecting_arg]
            call_stack.last[:argc] += 1
            call_stack.last[:expecting_arg] = false
          end
        when :function
          stack << token
          if call_stack.any? && call_stack.last[:expecting_arg]
            call_stack.last[:argc] += 1
            call_stack.last[:expecting_arg] = false
          end
        when :comma
          while stack.any? && stack.last[:type] != :lparen
            output << stack.pop
          end
          raise ParseError, "misplaced comma" if stack.empty?
          raise ParseError, "misplaced comma" if call_stack.empty?
          call_stack.last[:expecting_arg] = true
        when :operator
          while stack.any? && stack.last[:type] == :operator
            o1 = token[:value]
            o2 = stack.last[:value]
            p1 = OPERATORS[o1][:precedence]
            p2 = OPERATORS[o2][:precedence]
            if (OPERATORS[o1][:assoc] == :left && p1 <= p2) ||
               (OPERATORS[o1][:assoc] == :right && p1 < p2)
              output << stack.pop
            else
              break
            end
          end
          stack << token
        when :lparen
          stack << token
          if prev_type == :function
            call_stack << { argc: 0, expecting_arg: true }
          elsif call_stack.any? && call_stack.last[:expecting_arg]
            call_stack.last[:argc] += 1
            call_stack.last[:expecting_arg] = false
          end
        when :rparen
          while stack.any? && stack.last[:type] != :lparen
            output << stack.pop
          end
          raise ParseError, "mismatched parentheses" if stack.empty?
          stack.pop

          if stack.any? && stack.last[:type] == :function
            fn = stack.pop
            frame = call_stack.pop
            fn[:arity] = frame ? frame[:argc] : 0
            output << fn
          end
        else
          raise ParseError, "invalid token"
        end

        prev_type = token[:type]
      end

      while stack.any?
        raise ParseError, "mismatched parentheses" if stack.last[:type] == :lparen
        output << stack.pop
      end

      output
    end

    def eval_rpn(tokens, variables)
      stack = []

      tokens.each do |token|
        case token[:type]
        when :number, :boolean, :string
          stack << token[:value]
        when :identifier
          stack << variables[token[:value]]
        when :operator
          if token[:arity] == 1
            raise ParseError, "missing operand" if stack.empty?
            a = stack.pop
            stack << apply_unary_operator(token[:value], a)
          else
            raise ParseError, "missing operand" if stack.size < 2
            b = stack.pop
            a = stack.pop
            stack << apply_operator(token[:value], a, b)
          end
        when :function
          fn = FUNCTIONS[token[:value]]
          raise ParseError, "unknown function '#{token[:value]}'" unless fn

          arity = token[:arity] || 0
          raise ParseError, "missing operand" if stack.size < arity

          args = stack.pop(arity)
          stack << fn.call(*args)
        else
          raise ParseError, "invalid token"
        end
      end

      raise ParseError, "invalid expression" unless stack.size == 1
      stack[0]
    end

    def apply_operator(op, a, b)
      return nil if a.nil? || b.nil?

      case op
      when "+" then numeric_operands?(a, b) ? a + b : nil
      when "-" then numeric_operands?(a, b) ? a - b : nil
      when "*" then numeric_operands?(a, b) ? a * b : nil
      when "/" then numeric_operands?(a, b) && !b.to_f.zero? ? a / b : nil
      when "^" then numeric_operands?(a, b) ? a**b : nil
      when "==" then a == b
      when "!=" then a != b
      when ">" then a > b
      when ">=" then a >= b
      when "<" then a < b
      when "<=" then a <= b
      when "&&" then truthy?(a) && truthy?(b)
      when "||" then truthy?(a) || truthy?(b)
      else nil
      end
    rescue StandardError
      nil
    end

    def apply_unary_operator(op, a)
      case op
      when "!" then !truthy?(a)
      else nil
      end
    end

    def truthy?(value)
      !(value.nil? || value == false)
    end

    def numeric_operands?(a, b)
      a.is_a?(Numeric) && b.is_a?(Numeric)
    end
  end
end
