Feature: The Laravel Rust plugin on the dashboard
  Once the plugin is activated and installed, the sites folders offer the Laravel Rust builder, each
  AI folder lists the items of its kind the plugin ships, and the Plugins page lists the plugin
  with its steps.

  # Settings lists every plugin that was added; the package and what the plugin ships are on its own page.
  Scenario: Settings lists the plugin, and its own page names its package and what it ships
    Given I am on "/settings"
     Then I should see "Laravel Rust"
     When I go to "/settings/plugin/laravel-rust"
     Then I should see "@webship.co/workspace-laravel-rust"
      And I should see "cmd-laravel-rust-project.sh"
      And I should see "laravel-rust-site-builder"

  Scenario: A sites folder offers the Laravel Rust builder
    Given I am on "/dev"
     Then "option[value='cmd-laravel-rust-project.sh']" should be attached

  # The AI folders are searched by name: with every plugin on, a folder lists more than one page of items.
  Scenario: The AI Agents folder lists the agents the plugin ships
    Given I am on "/ai-agents?q=laravel-rust-"
     Then I should see "laravel-rust-site-builder"
      And I should see "laravel-rust-tester"

  Scenario: The AI Skills folder lists the skill the plugin ships
    Given I am on "/ai-skills?q=laravel-rust-scenarios"
     Then I should see "laravel-rust-scenarios"

  Scenario: The AI Commands folder lists the command the plugin ships
    Given I am on "/ai-commands?q=laravel-rust-test"
     Then I should see "laravel-rust-test"

  Scenario: The AI Prompts folder lists the prompts the plugin ships
    Given I am on "/ai-prompts?q=laravel-rust-"
     Then I should see "laravel-rust-build-and-test"
      And I should see "laravel-rust-scenarios-for-an-account"
