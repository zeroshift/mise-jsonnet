# mise-jsonnet

A [mise](https://mise.jdx.dev) backend plugin that installs Jsonnet libraries from git tags. It replaces
`jsonnetfile.json` and `jsonnetfile.lock.json` from jsonnet-bundler (`jb`) with `mise.toml` and `mise.lock`.

## Usage

```sh
mise plugin install jsonnet-bundler https://github.com/zeroshift/mise-jsonnet
```

```toml
# mise.toml
[tools]
go-jsonnet = "latest"
"jsonnet-bundler:github.com/bitnami-labs/kube-libsonnet" = { version = "1.14", name = "kube" }
```

```sh
mise install
mise exec -- jsonnet main.jsonnet
```

Each library is a normal mise tool. Versions are the repository's git tags with a leading `v` removed, and
mise resolves `latest`, exact versions and prefixes (`1.14` picks the newest `1.14.x`). mise does **not** support
semver ranges such as `~1.14` or `>=1 <2` for plugin backends; it warns and ignores them.

Libraries are installed into mise's install directory and linked into one shared directory,
`<mise data dir>/jsonnet-bundler`, which the backend sets as `JSONNET_PATH`. (mise keeps only the first
`JSONNET_PATH` when several tools set it, so all libraries share this one path.) Both import styles work with a
plain `jsonnet`, for any number of libraries:

```jsonnet
local g = import "github.com/bitnami-labs/kube-libsonnet/kube.libsonnet"; // jb-style path
local g = import "kube/kube.libsonnet";                     // short alias, needs the `name` option
```

### Options

| Option   | Meaning                                                                                            |
| -------- | -------------------------------------------------------------------------------------------------- |
| `name`   | Also expose the library as `<name>/...`. Must be a plain directory name (no `/`).                  |
| `commit` | Git commit (7-40 hex characters) the tag must point at. The install fails if the tag has moved.    |
| `sha256` | SHA-256 of the downloaded `.tar.gz`. The install fails on a mismatch, before anything is extracted. |

### Pinning

`mise.lock` records only the resolved version for backend plugin tools; a plugin cannot add a commit or checksum
to it. To pin more, put `commit` (and optionally `sha256`) in the tool's options in `mise.toml`, with an exact
version. Every install logs the values to copy:

```
jsonnet-bundler: github.com/bitnami-labs/kube-libsonnet@1.14.6 commit=73bf127... sha256=eaea511...
```

```toml
"jsonnet-bundler:github.com/bitnami-labs/kube-libsonnet" = { version = "1.14.6", commit = "73bf12745b86718083df402e89c6c903edd327d2" }
```

Prefer `commit`: it detects a moved or re-created tag. GitHub does not promise that a tag's archive stays
byte-identical, so `sha256` can start failing without any change to the code. The commit is looked up through
the GitHub API, the same service that serves the archive, so a pin guards against retagging rather than against
GitHub itself being compromised. Pins are checked at install time only, not on every run.

## Limits

- Versions are git tags only (no branches or commits), so a repository without tags, such as `grafana/grafonnet`
  at the time of writing, has nothing to install.
- Only `github.com/<org>/<repo>` is supported. Other git hosts are not implemented.
- The link directory is shared by all projects. If two projects pin different versions of the same library, the
  links point at whichever project activated mise last, so run `jsonnet` through `mise exec` or an activated shell.
  Uninstalling a library leaves its links dangling until the next install replaces them.
- There is no project `vendor/` directory. Backend plugins have no hook that knows the project root, so the
  library path comes from `JSONNET_PATH` instead.
- Pins (`commit`, `sha256`) are opt-in and live in `mise.toml`, not `mise.lock` (see Pinning).
- Two libraries that use the same `name` are not detected; the later link replaces the earlier one.
- Listing versions uses the GitHub API. Set `GITHUB_TOKEN` to avoid the unauthenticated rate limit.

## Development

```sh
mise plugin link --force jsonnet-bundler .
mise ls-remote "jsonnet-bundler:github.com/bitnami-labs/kube-libsonnet"
mise run test   # end-to-end: install kube-libsonnet, import it with jsonnet
mise run lint   # stylua, lua-language-server, actionlint via hk
mise run ci
```

Files: `metadata.lua`, `hooks/backend_*.lua` (the three backend hooks), `lib/repo.lua` (shared helpers),
`mise-tasks/test`, `types/mise-plugin.lua` (editor type stubs).

## License

MIT
