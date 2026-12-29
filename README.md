# outturn

*Read this in [Japanese (日本語)](README.ja.md).*

**outturn** — a result envelope specification. Every tool in the ecosystem reports its execution results to stdout as a single structured JSON document (the result envelope); *outturn* is the plain English word for what actually came out of a run, which is exactly what the envelope records. The spec asks only two things of a tool: that its output conforms to the envelope and that it runs standalone (spec §8). It does not depend on Nix, on any implementation language, or on any particular tool. Which tools make up the ecosystem is documented in [docs/ecosystem/](docs/ecosystem/).

In a UNIX-philosophy ecosystem where each tool has a single responsibility and they compose through pipes to form a distribution, outturn defines the bore of the plumbing for result reporting. Any tool, written in any language, can join a pipeline as long as it conforms to the spec. The shape of each tool's *input* JSON is owned and published by that tool, not by this spec (see ADR-0014).

This repository has two roles:

1. **The outturn specification**: the normative spec, JSON Schema, conformance test data, and reference implementations.
2. **The ecosystem's central documentation**: the overall vision for the ecosystem's tools and the distribution plan ([docs/ecosystem/](docs/ecosystem/)).

> **Status: draft (specVersion 1)** — the initial design questions are settled. We are now in the phase of stacking backward-compatible changes (adding fields) driven by feedback from real tools.

## Documentation

The design and specification documents are written in Japanese.

Specification:

| Document | Contents |
|------|------|
| [CONTEXT.md](CONTEXT.md) | Glossary — the spec's canonical vocabulary |
| [docs/concept.md](docs/concept.md) | Why it exists, its principles, and its non-goals |
| [docs/design.md](docs/design.md) | Design overview and ADR index |
| [docs/adr/](docs/adr/) | Design decisions as ADRs (context, rationale, rejected alternatives) |
| [spec/v1/spec.md](spec/v1/spec.md) | **Normative** (the specification, in RFC 2119 vocabulary) |

Ecosystem:

| Document | Contents |
|------|------|
| [docs/ecosystem/overview.md](docs/ecosystem/overview.md) | Master index: the north star, tool list, and design principles |
| [docs/ecosystem/distro-plan.md](docs/ecosystem/distro-plan.md) | The distribution vision, each tool's responsibility, and milestones |

## Repository layout

```
outturn/
├── CONTEXT.md        # Glossary (the spec's canonical vocabulary)
├── docs/             # The spec's concept and design
│   ├── adr/          # Design decisions as ADRs
│   ├── agents/       # Conventions for agents consuming the domain docs
│   └── ecosystem/    # Ecosystem central docs (vision, master index)
├── spec/v1/          # The normative specification
├── schema/v1/        # JSON Schema (the machine-readable source of truth)
├── testdata/v1/      # Conformance test data
│   ├── valid/        #   samples that must pass the schema
│   ├── invalid/      #   samples the schema must reject
│   └── id-vectors.json  # identity → expected id table (the key to cross-language compatibility)
├── go/               # Go reference implementation (envelope types + id derivation + conformance + outturn-validate CLI)
├── rust/             # Rust reference implementation (envelope types + id derivation)
├── nix/              # Nix implementation (id derivation)
├── dev/              # Development environment (devShell + mattpocock/skills placement)
└── flake.nix
```

## The spec in 30 seconds

Every tool writes a single JSON document (the envelope) — and nothing else — to stdout:

```jsonc
{
  "specVersion": 1,
  "tool": { "name": "layat", "version": "0.9.0" },
  "command": "apply",
  "status": "success",            // "success" | "error" (only two values)
  "dryRun": false,                // a plan uses the same schema as apply
  "startedAt": "...", "finishedAt": "...",
  "workingDirectory": "/home/alice/dotfiles", // the process's working directory at run time (absolute path)
  "errors": [],                   // only pre-enumeration whole-run errors
  "results": [                    // one subjectResult per subject (0..N; --all etc. yields many)
    {
      "subject": { "name": "home" },  // the operated subject (always required)
      "status": "success",
      "startedAt": "...", "finishedAt": "...",
      "result": {
        "items":   [ ... ],       // per-unit execution results (one failed → error)
        "changes": [ ... ],       // declared diffs (each always carries `reversible`)
        "info": { }               // tool-specific fields live only here (same inside items/changes)
      }
    }
  ]
}
```

The item id is derived mechanically as `sha256(JCS(identity))`. A tool decides only the contents of `identity` (`{kind, key}`); the spec absorbs the problems of format, escaping, and uniqueness.

## Conformance

A tool is outturn-conformant when:

1. **Schema validation**: its output passes `schema/v1/envelope.schema.json`.
2. **id-vectors**: its id-derivation implementation matches the expected values for every vector in `testdata/v1/id-vectors.json`.
3. **standalone**: every input can be supplied through stdin JSON or explicit arguments alone; a run that uses implicit input (input the tool resolves itself from the working directory, environment variables, or a config file at a default path) records the resolved values in the top-level `info` (see spec §8).

The Go module embeds both artifacts (byte-identical to the canonical files, enforced by CI): `conformance.NewDefaultChecker()` returns a ready-to-use checker for 1., and `outturn.IDVectorsV1()` exposes the vector table for 2., so Go consumers need no vendored copies.

For a step-by-step guide to wiring this into your own tool (as a flake input, a Go module, or a Rust crate), see the [conformance guide](docs/guides/conformance.md).

## Validation

```sh
nix flake check   # runs id-vectors (Nix impl) + go test (conformance + vectors) + cargo test (Rust vectors) + outturn-validate on the Rust example's output
```

Individually:

```sh
# The Go implementation's vector test + testdata conformance
cd go && go test ./...

# Validate a single envelope
nix run .#validate -- path/to/envelope.json
```

## Development environment

Copy the template `.envrc` and allow direnv. It loads the development shell defined in `dev/flake-module.nix` through the root flake (`use flake`), which installs the dev tooling and places mattpocock/skills into `.claude/skills/` via layat's project mode.

```sh
cp example.envrc .envrc && direnv allow    # or: nix develop
```

## Related

- [layat](https://github.com/yasunori0418/layat) — the placement primitive (the ecosystem's origin; active).
- The other tools are planned. See [docs/ecosystem/overview.md](docs/ecosystem/overview.md).
