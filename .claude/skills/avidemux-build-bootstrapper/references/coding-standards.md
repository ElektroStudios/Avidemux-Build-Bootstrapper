# Coding standards

Use Bash strict mode (`set -Eeuo pipefail`), arrays for command arguments, quoted paths, explicit checks and descriptive stage errors. English-only identifiers, comments, console messages and documentation. Keep LF line endings and executable script permission. Preserve consistent blank lines and `=== Stage ===` headings. Avoid eval, untrusted shell sourcing, unchecked substitutions and destructive globs. Use literal parsers with ambiguity checks rather than regex guesses for unsupported upstream expressions. Use Python standard library for structured validation when appropriate; do not introduce unnecessary runtime dependencies.

Keep configuration, host provisioning, source acquisition, requirements, MXE preparation, application build and export separate. Menu input must be explicit, including cancellation. Test failure paths and no-install conflicts; do not rely on errexit in conditional functions without explicit return checks.
