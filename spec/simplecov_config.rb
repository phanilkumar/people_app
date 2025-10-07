require 'simplecov'

SimpleCov.start 'rails' do
  minimum_coverage 20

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

  add_group 'Models', 'app/models'
  add_group 'Controllers', 'app/controllers'
  add_group 'Services', 'app/services'
  add_group 'Libraries', 'lib'

  merge_timeout 3600

  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter,
    SimpleCov::Formatter::SimpleFormatter
  ])

  track_files 'app/**/*.rb'

  add_filter do |source_file|
    source_file.filename.include?('spec/') ||
    source_file.filename.include?('test/') ||
    source_file.filename.include?('config/') ||
    source_file.filename.include?('db/') ||
    source_file.filename.include?('bin/') ||
    source_file.filename.include?('vendor/') ||
    source_file.filename.include?('node_modules/')
  end
end

SimpleCov.coverage_dir 'coverage'
