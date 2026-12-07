Feature: An app of the Rust edition on Docker Compose
  The builder builds on DDEV by default, and with --runtime on Docker Compose or Podman, through the
  workspace's runtime layer (Rust's image at the pinned version, Node.js and the installer on top). An app
  built on Docker Compose has the row a DDEV app has: its state, its own address and the runtime's menu.

  # Each scenario drives a real app of that runtime, built with cmd-laravel-rust-project.sh --runtime docker:
  # the first running one the workspace holds of this platform. Without one it is skipped, with the reason.
  # In the plugin's CI it is the one the manifest's featuresSite builds, as the installer makes it
  # (--no-test-app: the step pack's test app comes from npm once the pack is published).

  @needs-runtime-docker @needs-platform-laravel-rust
  Scenario: An app built on Docker Compose runs at its own address, with the DOCKER menu
    Given I am on the folder of the "docker" site
     Then the row of the "docker" site should show "Running"
      And the row of the "docker" site should link to the address of its runtime
      And the address of the "docker" site should answer
      And the row of the "docker" site should carry the "DOCKER" menu and no DDEV menu

  @needs-runtime-docker @needs-platform-laravel-rust
  Scenario: The app on Docker Compose is the installer's: its front page and its health route
    Given I am on the folder of the "docker" site
     When I open "/" on the "docker" site
     Then I should see "Documentation"
     When I open "/up" on the "docker" site
     Then I wait until the page title is "Application up"
