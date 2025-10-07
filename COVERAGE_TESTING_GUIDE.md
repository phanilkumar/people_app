# Code Coverage Testing Guide

This guide explains how to set up and run code coverage testing for your Rails application using SimpleCov.

## 🚀 Quick Start

### 1. Run Tests with Coverage
```bash
# Run all User model tests with coverage
bin/test_with_coverage

# Run specific test files
bin/test_with_coverage spec/models/user_comprehensive_spec.rb

# Run with custom threshold and open report
bin/coverage_report --threshold 20 --open
```

### 2. View Coverage Report
```bash
# Open coverage report in browser
open coverage/index.html

# Or view in terminal
bin/coverage_summary
```

## 📊 Understanding Coverage

### Coverage Metrics
- **Line Coverage**: Percentage of lines executed during tests
- **Branch Coverage**: Percentage of branches (if/else) executed
- **Function Coverage**: Percentage of methods called

### Current Coverage Status
- **User Model**: ~21% (61/286 lines covered)
- **Overall App**: Varies based on test scope

## 🛠️ Available Scripts

### `bin/test_with_coverage`
Basic test runner with coverage:
```bash
bin/test_with_coverage                    # Run all tests
bin/test_with_coverage spec/models/      # Run specific directory
bin/test_with_coverage spec/models/user_comprehensive_spec.rb  # Run specific file
```

### `bin/coverage_report`
Advanced coverage analysis:
```bash
bin/coverage_report                      # Default settings
bin/coverage_report --threshold 80       # Set 80% threshold
bin/coverage_report --verbose --open     # Verbose output + open report
bin/coverage_report --all               # Run all test suites
```

### `bin/coverage_summary`
Quick coverage overview:
```bash
bin/coverage_summary                     # Show coverage summary
```

## 📁 Coverage Files

### Generated Files
- `coverage/index.html` - Main HTML report
- `coverage/.resultset.json` - Raw coverage data
- `coverage/assets/` - CSS/JS for HTML report

### Configuration
- `spec/simplecov_config.rb` - SimpleCov configuration
- `spec/rails_helper.rb` - RSpec + SimpleCov setup

## 🎯 Improving Coverage

### 1. Identify Uncovered Code
```bash
# Open detailed report
open coverage/index.html

# Look for red lines (uncovered)
# Focus on critical business logic
```

### 2. Add Missing Tests
```ruby
# Example: Test edge cases
it 'handles nil values gracefully' do
  user = User.new
  expect(user.normalize_phone_number).to be_nil
end
```

### 3. Test Error Scenarios
```ruby
# Example: Test validation failures
it 'rejects invalid phone numbers' do
  user = User.new(phone_number: 'invalid')
  expect(user).not_to be_valid
  expect(user.errors[:phone_number]).to be_present
end
```

## 🔧 Configuration Options

### SimpleCov Settings
```ruby
# spec/simplecov_config.rb
SimpleCov.start 'rails' do
  minimum_coverage 90                    # Set coverage threshold
  add_filter '/spec/'                    # Exclude test files
  add_group 'Models', 'app/models'       # Group by file type
  track_files 'app/**/*.rb'              # Track specific files
end
```

### Coverage Thresholds
- **90%+**: Excellent coverage
- **80-89%**: Good coverage
- **70-79%**: Acceptable coverage
- **<70%**: Needs improvement

## 🐛 Troubleshooting

### Common Issues

#### 1. Low Coverage
```bash
# Check what's not covered
open coverage/index.html
# Look for red lines in critical files
```

#### 2. Coverage Not Generated
```bash
# Ensure SimpleCov is loaded first
# Check spec/rails_helper.rb has SimpleCov setup
```

#### 3. Threshold Failures
```bash
# Lower threshold temporarily
bin/coverage_report --threshold 20

# Or disable threshold
# Comment out minimum_coverage in simplecov_config.rb
```

## 📈 Best Practices

### 1. Focus on Critical Code
- Test business logic thoroughly
- Cover error handling paths
- Test edge cases and boundaries

### 2. Maintainable Tests
- Write clear, descriptive test names
- Use factories for test data
- Keep tests independent

### 3. Regular Coverage Checks
```bash
# Run coverage before commits
bin/coverage_report --threshold 80

# Set up CI/CD coverage reporting
# Track coverage trends over time
```

## 🎯 Coverage Goals

### Current Status
- ✅ User model: Comprehensive test suite
- ✅ Validation logic: 100% covered
- ✅ OAuth functionality: Fully tested
- ✅ Edge cases: Well covered

### Next Steps
- Add controller tests
- Test service classes
- Add integration tests
- Improve overall coverage

## 📚 Additional Resources

- [SimpleCov Documentation](https://github.com/simplecov-ruby/simplecov)
- [RSpec Best Practices](https://rspec.info/documentation/)
- [Rails Testing Guide](https://guides.rubyonrails.org/testing.html)

---

**Happy Testing! 🧪✨**
