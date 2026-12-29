# Changelog

All notable changes to this project are documented in this file. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this
project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- `enable_firewall` now defaults to `true` (was `false`), so a cluster is created
  with a Vultr managed firewall group unless explicitly disabled. ForceNew.
- `required_version` raised to `>= 1.16` (was `>= 1.6`).
- The `vultr` provider constraint is now `~> 2.33` (was pinned to `2.33.1`).

### Added

- Standalone module documentation in `README.md` (usage, per-resource inputs,
  outputs, security guidance, and a dated cost estimate).
- `CONTRIBUTING.md`, `AGENTS.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, and
  `CODEOWNERS`.
- CI workflow (`fmt` / `validate` / `terraform test`), PR/issue templates, and
  Dependabot configuration.
- `examples/basic/` and a `tests/` plan smoke test that runs against a mocked
  `vultr` provider (no account required).
- `Makefile`, `.editorconfig`, `skills/`, and `pre-commit` / `terraform-docs`
  configuration.

### Security

- Pinned GitHub Actions in the CI workflow to full commit SHAs
  (`actions/checkout` v7.0.1, `hashicorp/setup-terraform` v4.0.1) so builds
  cannot be affected by a retagged or compromised mutable tag.
