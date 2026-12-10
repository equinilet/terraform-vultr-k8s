# Security Policy

## Reporting a vulnerability

Please report security issues privately rather than opening a public issue. Use
GitHub's **Security → Report a vulnerability** flow on this repository, or
contact a maintainer directly.

Include:

- a description of the issue and its impact
- steps to reproduce, or the affected configuration/resource
- your suggested fix, if you have one

We aim to acknowledge a report within a few days and to fix confirmed issues
promptly.

## Scope

- The module itself does not store credentials. The Vultr API key is supplied by
  the caller through the standard `VULTR_API_KEY` environment variable /
  provider configuration.
- The module *produces* sensitive outputs — `client_token` and
  `cluster_ca_certificate`. Treat these as secrets: plan output is already
  redacted, but never write them to unencrypted state or commit them.

## Supported versions

The latest released tag is supported. Older tags receive fixes only when a
vulnerability is severe and practical to backport.
