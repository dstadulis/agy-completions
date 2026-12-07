# typed: strict
# frozen_string_literal: true
# SPDX-License-Identifier: MIT

# Homebrew tap formula for Google Antigravity CLI (`agy`) shell completions.
# Install from a local checkout or GitHub tap:
#   brew install --HEAD ./Formula/agy-completions.rb
class AgyCompletions < Formula
  desc "Zsh, Bash, and Fish tab completions for Google Antigravity CLI (agy)"
  homepage "https://github.com/dstadulis/agy-completions"
  license "MIT"
  head "https://github.com/dstadulis/agy-completions.git", branch: "main"

  def install
    zsh_completion.install "completions/zsh/_agy"
    bash_completion.install "completions/bash/agy"
    bash_completion.install_symlink "agy" => "antigravity"
    fish_completion.install "completions/fish/agy.fish"
    fish_completion.install_symlink "agy.fish" => "antigravity.fish"
  end

  test do
    assert_match "#compdef agy antigravity", (zsh_completion/"_agy").read
    output = shell_output("bash -c 'source #{bash_completion}/agy && complete -p agy'")
    assert_match "complete -F _agy agy", output
  end
end
