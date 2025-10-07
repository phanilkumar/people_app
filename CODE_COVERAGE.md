# Code Coverage Testing Guide

A comprehensive guide for testing code coverage in your Rails ecommerce application using SimpleCov.

## 📋 Table of Contents

- [Overview](#overview)
- [Quick Start](#quick-start)
- [Configuration](#configuration)
- [Running Tests](#running-tests)
- [Understanding Coverage](#understanding-coverage)
- [Available Scripts](#available-scripts)
- [Coverage Reports](#coverage-reports)
- [Improving Coverage](#improving-coverage)
- [Best Practices](#best-practices)
- [Troubleshooting](#troubleshooting)
- [Advanced Usage](#advanced-usage)

## 🎯 Overview

This application uses **SimpleCov** for code coverage analysis, providing detailed insights into which parts of your code are tested and which need additional test coverage.

### Current Coverage Status
- **User Model**: 100% coverage (59/59 lines) ✅
- **Overall Application**: 21.3% coverage (61/286 lines)
- **Files Analyzed**: 8 files

### Key Features
- ✅ Automatic coverage tracking
- ✅ HTML and terminal reports
- ✅ Custom coverage thresholds
- ✅ File grouping (Models, Controllers, Services)
- ✅ Flexible test execution
- ✅ Coverage trend tracking

## 🚀 Quick Start

### 1. Run Tests with Coverage
```bash
# Basic coverage test
bin/test_with_coverage

# Run specific test files
bin/test_with_coverage spec/models/user_comprehensive_spec.rb

# Advanced coverage with custom settings
bin/coverage_report --threshold 20 --verbose --open
```

### 2. View Coverage Reports
```bash
# Terminal summary
bin/coverage_summary

# Open detailed HTML report
open coverage/index.html
```

## ⚙️ Configuration

### SimpleCov Setup
The coverage testing is configured in `spec/simplecov_config.rb`:

```ruby
require 'simplecov'

SimpleCov.start 'rails' do
  minimum_coverage 20                    # Set coverage threshold
  
  # Exclude test files and configuration
  add_filter '/spec/'
  add_filter '/config/'
  add_filter '/db/'
  add_filter '/bin/'
  add_filter '/lib/tasks/'
  add_filter '/vendor/'
  add_filter '/node_modules/'
  add_filter '/app/assets/'
  add_filter '/app/helpers/'
  add_filter '/app/mailers/'
  add_filter '/app/jobs/'
  add_filter '/app/channels/'
  
  # Group files by type
  add_group 'Models', 'app/models'
  add_group 'Controllers', 'app/controllers'
  add_group 'Services', 'app/services'
  add_group 'Libraries', 'lib'
  
  # Output formats
  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter,
    SimpleCov::Formatter::SimpleFormatter
  ])
  
  # Track specific files
  track_files 'app/**/*.rb'
end

SimpleCov.coverage_dir 'coverage'
```

### RSpec Integration
SimpleCov is loaded in `spec/rails_helper.rb`:

```ruby
# Start SimpleCov before loading Rails
require 'simplecov'
require_relative 'simplecov_config'

ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
```

## 🧪 Running Tests

### Basic Test Execution
```bash
# Run all User model tests with coverage
bin/test_with_coverage

# Run specific test files
bin/test_with_coverage spec/models/user_comprehensive_spec.rb
bin/test_with_coverage spec/models/user_integration_spec.rb

# Run all model tests
bin/test_with_coverage spec/models/
```

### Advanced Test Execution
```bash
# Custom threshold and options
bin/coverage_report --threshold 80 --verbose --open

# Run all test suites
bin/coverage_report --all

# Show help
bin/coverage_report --help
```

### Manual Test Execution
```bash
# Set environment variables
export RAILS_ENV=test
export DB_HOST=localhost
export DB_PORT=5433

# Run RSpec with coverage
bundle exec rspec spec/models/user_*.rb --format progress
```

## 📊 Understanding Coverage

### Coverage Metrics

#### Line Coverage
- **Definition**: Percentage of executable lines that were executed during tests
- **Current**: 21.3% (61/286 lines)
- **Target**: 80%+ for production code

#### Branch Coverage
- **Definition**: Percentage of conditional branches (if/else) executed
- **Status**: Tracked by SimpleCov
- **Importance**: Critical for error handling paths

#### Function Coverage
- **Definition**: Percentage of methods called during tests
- **Status**: Automatically tracked
- **Focus**: Test all public methods

### Coverage Levels

| Level | Percentage | Description |
|-------|------------|-------------|
| 🟢 Excellent | 90%+ | Production-ready coverage |
| 🟡 Good | 80-89% | Solid coverage, minor gaps |
| 🟠 Acceptable | 70-79% | Basic coverage, needs improvement |
| 🔴 Poor | <70% | Insufficient coverage |

### Current File Coverage

| File | Coverage | Status | Lines |
|------|----------|--------|-------|
| `user.rb` | 100% | ✅ Complete | 59/59 |
| `application_record.rb` | 100% | ✅ Complete | 2/2 |
| `application_controller.rb` | 0% | ❌ Needs tests | 0/16 |
| `home_controller.rb` | 0% | ❌ Needs tests | 0/4 |
| `legal_controller.rb` | 0% | ❌ Needs tests | 0/14 |
| `omniauth_callbacks_controller.rb` | 0% | ❌ Needs tests | 0/64 |
| `geo_ip_service.rb` | 0% | ❌ Needs tests | 0/121 |

## 🛠️ Available Scripts

### `bin/test_with_coverage`
Basic test runner with coverage analysis.

**Usage:**
```bash
bin/test_with_coverage                    # Run all tests
bin/test_with_coverage spec/models/      # Run specific directory
bin/test_with_coverage spec/models/user_comprehensive_spec.rb  # Run specific file
```

**Features:**
- Automatic environment setup
- Coverage report generation
- Terminal output with progress
- HTML report creation

### `bin/coverage_report`
Advanced coverage analysis with custom options.

**Usage:**
```bash
bin/coverage_report                      # Default settings
bin/coverage_report --threshold 80       # Set 80% threshold
bin/coverage_report --verbose --open    # Verbose output + open report
bin/coverage_report --all               # Run all test suites
bin/coverage_report --help              # Show help
```

**Options:**
- `--threshold N`: Set minimum coverage threshold (default: 20)
- `--verbose, -v`: Show verbose output
- `--open, -o`: Open coverage report in browser
- `--all, -a`: Run all test suites
- `--help, -h`: Show help message

### `bin/coverage_summary`
Quick coverage overview in terminal.

**Usage:**
```bash
bin/coverage_summary                     # Show coverage summary
```

**Output:**
- Overall coverage percentage
- Total and covered lines
- Per-file coverage breakdown
- Link to detailed HTML report

## 📈 Coverage Reports

### HTML Report
**Location:** `coverage/index.html`

**Features:**
- Interactive file browser
- Line-by-line coverage highlighting
- Coverage statistics
- File grouping
- Search functionality

**Access:**
```bash
# Open in browser
open coverage/index.html

# Or via coverage_report script
bin/coverage_report --open
```

### Terminal Report
**Generated by:** `bin/coverage_summary`

**Example Output:**
```
📊 Code Coverage Summary
========================

📄 user.rb: 100.0% (59/59)
📄 application_record.rb: 100.0% (2/2)
📄 application_controller.rb: 0.0% (0/16)

📈 Overall Coverage: 21.3%
📝 Total Lines: 286
✅ Covered Lines: 61
❌ Uncovered Lines: 225
📁 Files Analyzed: 8

📁 Detailed report: file:///path/to/coverage/index.html
```

### Raw Data
**Location:** `coverage/.resultset.json`

**Contains:**
- Line-by-line execution counts
- File coverage data
- Test run metadata

## 🎯 Improving Coverage

### 1. Identify Uncovered Code
```bash
# Open detailed report
open coverage/index.html

# Look for:
# - Red lines (uncovered)
# - Yellow lines (partially covered)
# - Critical business logic
```

### 2. Add Missing Tests

#### Test Edge Cases
```ruby
# Example: Test nil handling
it 'handles nil values gracefully' do
  user = User.new
  expect(user.normalize_phone_number).to be_nil
end
```

#### Test Error Scenarios
```ruby
# Example: Test validation failures
it 'rejects invalid phone numbers' do
  user = User.new(phone_number: 'invalid')
  expect(user).not_to be_valid
  expect(user.errors[:phone_number]).to be_present
end
```

#### Test Boundary Conditions
```ruby
# Example: Test minimum/maximum values
it 'accepts minimum valid password length' do
  user = User.new(password: 'Test1!@#')
  expect(user).to be_valid
end
```

### 3. Focus Areas for Improvement

#### High Priority
- **Controllers**: Add controller tests
- **Services**: Test business logic
- **Error Handling**: Test exception paths
- **Edge Cases**: Test boundary conditions

#### Medium Priority
- **Helpers**: Test utility methods
- **Jobs**: Test background processing
- **Mailers**: Test email functionality

#### Low Priority
- **Assets**: CSS/JS files
- **Configuration**: Initializers
- **Routes**: URL routing

## 📚 Best Practices

### 1. Test Strategy
- **Start with Models**: Core business logic
- **Add Controllers**: User interactions
- **Include Services**: External integrations
- **Test Edge Cases**: Boundary conditions

### 2. Test Quality
```ruby
# Good: Clear, descriptive test names
it 'validates phone number format for Indian numbers' do
  # test implementation
end

# Good: Test one thing at a time
it 'rejects phone numbers without country code' do
  user = User.new(phone_number: '9876543210')
  expect(user).not_to be_valid
end
```

### 3. Coverage Goals
- **Models**: 95%+ coverage
- **Controllers**: 80%+ coverage
- **Services**: 90%+ coverage
- **Overall**: 80%+ coverage

### 4. Regular Monitoring
```bash
# Run coverage before commits
bin/coverage_report --threshold 80

# Track coverage trends
git log --oneline --grep="coverage"
```

## 🐛 Troubleshooting

### Common Issues

#### 1. Low Coverage
**Problem:** Coverage below threshold
**Solution:**
```bash
# Check what's not covered
open coverage/index.html

# Focus on critical files
bin/coverage_summary
```

#### 2. Coverage Not Generated
**Problem:** No coverage report created
**Solution:**
```bash
# Check SimpleCov configuration
cat spec/simplecov_config.rb

# Verify RSpec setup
cat spec/rails_helper.rb
```

#### 3. Threshold Failures
**Problem:** Tests fail due to coverage threshold
**Solution:**
```bash
# Lower threshold temporarily
bin/coverage_report --threshold 20

# Or disable threshold
# Comment out minimum_coverage in simplecov_config.rb
```

#### 4. Environment Issues
**Problem:** Database connection errors
**Solution:**
```bash
# Set environment variables
export RAILS_ENV=test
export DB_HOST=localhost
export DB_PORT=5433

# Ensure test database exists
bin/rails db:create RAILS_ENV=test
bin/rails db:migrate RAILS_ENV=test
```

### Debug Commands
```bash
# Check SimpleCov version
bundle show simplecov

# Verify test environment
echo $RAILS_ENV
echo $DB_HOST

# Check coverage directory
ls -la coverage/
```

## 🔧 Advanced Usage

### Custom Coverage Configuration
```ruby
# spec/simplecov_config.rb
SimpleCov.start 'rails' do
  # Custom threshold
  minimum_coverage 85
  
  # Custom filters
  add_filter do |source_file|
    source_file.filename.include?('legacy/')
  end
  
  # Custom groups
  add_group 'API', 'app/controllers/api/'
  add_group 'Admin', 'app/controllers/admin/'
  
  # Custom formatters
  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter,
    SimpleCov::Formatter::JSONFormatter
  ])
end
```

### CI/CD Integration
```yaml
# .github/workflows/coverage.yml
name: Coverage
on: [push, pull_request]
jobs:
  coverage:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - name: Setup Ruby
        uses: ruby/setup-ruby@v1
      - name: Run tests with coverage
        run: bin/coverage_report --threshold 80
      - name: Upload coverage
        uses: codecov/codecov-action@v1
```

### Coverage Trends
```bash
# Track coverage over time
git log --oneline --grep="coverage" --since="1 month ago"

# Compare coverage between branches
git checkout feature-branch
bin/coverage_report --threshold 80
git checkout main
bin/coverage_report --threshold 80
```

## 📊 Coverage Metrics Dashboard

### Current Status
```
📊 Code Coverage Summary
========================

📄 user.rb: 100.0% (59/59) ✅
📄 application_record.rb: 100.0% (2/2) ✅
📄 application_controller.rb: 0.0% (0/16) ❌
📄 home_controller.rb: 0.0% (0/4) ❌
📄 legal_controller.rb: 0.0% (0/14) ❌
📄 omniauth_callbacks_controller.rb: 0.0% (0/64) ❌
📄 geo_ip_service.rb: 0.0% (0/121) ❌

📈 Overall Coverage: 21.3%
📝 Total Lines: 286
✅ Covered Lines: 61
❌ Uncovered Lines: 225
📁 Files Analyzed: 8
```

### Coverage Goals
- **Short Term**: 50% overall coverage
- **Medium Term**: 70% overall coverage
- **Long Term**: 80%+ overall coverage

## 🎯 Next Steps

### Immediate Actions
1. **Run coverage tests**: `bin/test_with_coverage`
2. **Review HTML report**: `open coverage/index.html`
3. **Identify gaps**: Focus on controllers and services
4. **Add missing tests**: Start with critical paths

### Long-term Goals
1. **Controller Tests**: Add comprehensive controller test suite
2. **Service Tests**: Test business logic and external integrations
3. **Integration Tests**: End-to-end user workflows
4. **Performance Tests**: Load and stress testing

## 📚 Additional Resources

- [SimpleCov Documentation](https://github.com/simplecov-ruby/simplecov)
- [RSpec Best Practices](https://rspec.info/documentation/)
- [Rails Testing Guide](https://guides.rubyonrails.org/testing.html)
- [Coverage Best Practices](https://martinfowler.com/articles/practical-test-pyramid.html)

---

**Happy Testing! 🧪✨**

*Last updated: October 2024*
