# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'tmpdir'

RSpec.describe 'scripts/parse-mise-toml.sh' do
  let(:script) { File.expand_path('../scripts/parse-mise-toml.sh', __dir__) }
  let(:bash_bin) do
    ENV.fetch('PATH', '').split(File::PATH_SEPARATOR)
       .map { |dir| File.join(dir, 'bash') }
       .find { |candidate| File.executable?(candidate) } || '/bin/bash'
  end

  def parse_mise_toml(content, env: {})
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'mise.toml')
      File.write(path, content)
      Open3.capture3(env, bash_bin, '--noprofile', '--norc', script, path)
    end
  end

  it 'ignores ruby mentions in tasks and other sections (issue #27)' do
    stdout, stderr, status = parse_mise_toml(<<~TOML)
      [tools]
      ruby = "4.0.10"

      [tasks.local-core-package-test]
      run = "ruby bin/test_installed_core_family.rb"
    TOML

    expect(status).to be_success
    expect(stderr).to be_empty
    expect(stdout.strip).to eq('4.0.10')
  end

  it 'ignores ruby in comments, env, and settings sections' do
    stdout, stderr, status = parse_mise_toml(<<~TOML)
      # ruby = "2.7.0"
      [env]
      RUBY_YJIT_ENABLE = "1"
      ruby = "not-a-tool"

      [settings]
      ruby_compile = false

      [tools]
      node = "22"
      ruby = '3.4.2' # inline comment with ruby = "1.9"
    TOML

    expect(status).to be_success
    expect(stderr).to be_empty
    expect(stdout.strip).to eq('3.4.2')
  end

  it 'parses dotted tools.ruby keys' do
    stdout, _stderr, status = parse_mise_toml(<<~TOML)
      tools.ruby = "3.3.6"
    TOML

    expect(status).to be_success
    expect(stdout.strip).to eq('3.3.6')
  end

  it 'parses inline table tool configuration' do
    stdout, _stderr, status = parse_mise_toml(<<~TOML)
      [tools]
      ruby = { version = "3.4.1", postinstall = "gem install bundler" }
    TOML

    expect(status).to be_success
    expect(stdout.strip).to eq('3.4.1')
  end

  it 'parses sub-table [tools.ruby] configuration' do
    stdout, _stderr, status = parse_mise_toml(<<~TOML)
      [tools.ruby]
      version = "4.0.1"
    TOML

    expect(status).to be_success
    expect(stdout.strip).to eq('4.0.1')
  end

  it 'selects the first version when tools.ruby is an array' do
    stdout, _stderr, status = parse_mise_toml(<<~TOML)
      [tools]
      ruby = ["3.4.2", "3.3.6"]
    TOML

    expect(status).to be_success
    expect(stdout.strip).to eq('3.4.2')
  end

  it 'selects the first version when tools.ruby is an array of tables' do
    stdout, _stderr, status = parse_mise_toml(<<~TOML)
      [tools]
      ruby = [{ version = "4.0.10" }, "3.4.2"]
    TOML

    expect(status).to be_success
    expect(stdout.strip).to eq('4.0.10')
  end

  it 'prints nothing and succeeds when tools.ruby is absent' do
    stdout, stderr, status = parse_mise_toml(<<~TOML)
      [tools]
      node = "22"

      [tasks.test]
      run = "ruby -v"
    TOML

    expect(status).to be_success
    expect(stderr).to be_empty
    expect(stdout).to be_empty
  end

  it 'fails with a clear error on invalid TOML' do
    stdout, stderr, status = parse_mise_toml(<<~TOML)
      [tools
      ruby = "4.0.10"
    TOML

    expect(status).not_to be_success
    expect(stdout).to be_empty
    expect(stderr).to include('::error::Failed to parse')
  end

  it 'fails with a clear error when the file does not exist' do
    Dir.mktmpdir do |dir|
      missing = File.join(dir, 'mise.toml')
      stdout, stderr, status = Open3.capture3('bash', '--noprofile', '--norc', script, missing)

      expect(status).not_to be_success
      expect(stdout).to be_empty
      expect(stderr).to include('::error::mise.toml not found')
    end
  end

  it 'fails with a clear error when Python 3.11+ is not available' do
    Dir.mktmpdir do |empty_bin|
      stdout, stderr, status = parse_mise_toml(
        "[tools]\nruby = \"4.0.10\"\n",
        env: { 'PATH' => empty_bin, 'BASH_ENV' => '' }
      )

      expect(status).not_to be_success
      expect(stdout).to be_empty
      expect(stderr).to include('Python 3.11+ with stdlib tomllib is required')
    end
  end
end
