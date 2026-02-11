# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "safe_expression"
  spec.version = "0.1.0"
  spec.summary = "A small, dependency-free Ruby expression engine with a strict whitelist."
  spec.license = "MIT"

  spec.authors = ["Danila Berazhny"]
  spec.email = ["d.berazhny@sumatosoft.com"]

  spec.files = Dir["lib/**/*.rb", "README.md"]
  spec.require_paths = ["lib"]

  spec.required_ruby_version = ">= 3.0"

  spec.add_development_dependency "rspec", "~> 3.13"
end
