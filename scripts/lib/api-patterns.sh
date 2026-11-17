# shellcheck shell=bash
# What makes a change API work: the two patterns scripts/api-surface.sh and
# scripts/adversarial-techniques.sh share, so "API-shaped" means one thing in both
# (ROADMAP.md Phase 87, Wave 2 item 6b; docs/quality-programme-design.md § The standards agent's lenses). Sourced, not run.
#
# Both are awk EREs, passed with `awk -v`, so they hold no backslash: `[.]` is a literal dot.
# Both are matched against lowercased text.

# The flag the spec stage writes (context/stages/spec.md § API analysis), bold or not: `REST API: Yes`,
# `**GraphQL API**: Yes`. `No` does not match, and neither does a bare "API", which a library
# task uses for its own functions. Wrap it in word boundaries where it is used.
# shellcheck disable=SC2034  # read by the scripts that source this file
API_FLAG_ERE='(rest|graphql) api[* ]*:[* ]*yes'

# An interface schema, matched against a file's base name: an OpenAPI, Swagger or AsyncAPI
# document, a protobuf definition, or a GraphQL schema.
# shellcheck disable=SC2034
API_SCHEMA_ERE='^(openapi|swagger|asyncapi)[^/]*[.](ya?ml|json)$|[.](proto|graphqls?|gql)$'
