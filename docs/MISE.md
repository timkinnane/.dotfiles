[Mise]: https://mise.jdx.dev/

# Mise

[Mise] is installed (via the [brewfile](../brewfile)) for installing and switching NodeJS and Python
environment versions. It is activated in the shell by the [mise module](../environment/mise.sh) and
configured by the [global config](../config/mise/config.toml), which sets:
- A default global Node version
- [uv](https://docs.astral.sh/uv/) for managing Python projects, with venvs created automatically
- Support for `.nvmrc` / `.node-version` files in projects (idiomatic version files)
- PNPM plugin disabled, so [Corepack](https://nodejs.org/api/corepack.html) manages PNPM instead

## Setup NodeJS

The global Node version is defined in the config file, so install it with:

```sh
mise install
```

List all available Node versions (or find the [LTS versions
online](https://nodejs.org/en/about/previous-releases))

```sh
mise ls-remote node
```

To change the **global** Node version, e.g. `24.21.0` for new features...

```sh
mise use --global node@24.21.0
```

When you move into project directories, you may need to install the local version.

**For example** in a project path there might be a `mise.toml`, `.tool-versions`, `.nvmrc` or
`.node-version` specifying Node `20.9.0`.

To make that version available, install it with:

```sh
mise install
```

To pin a version in a project, run:

```sh
mise use node@20.9.0
```

> [!NOTE]
> For MAC M1, if you want to install Node version `<16.x` run with `arch -x86_64`

```sh
arch -x86_64 mise install node@14.15.4
```

### Setup PNPM

PNPM is managed by [Corepack](https://nodejs.org/api/corepack.html), not Mise (the Mise `pnpm`
plugin is disabled in the config so it doesn't shadow Corepack's shim).

Mise should enable Corepack by default, otherwise run this once per Node install:

```sh
corepack enable
```

Corepack then uses the `packageManager` field in a project's `package.json`, e.g.
`"packageManager": "pnpm@9.12.0"`, to run the right PNPM version.

### Setup Python

Python projects use [uv](https://docs.astral.sh/uv/), which Mise installs globally. Mise creates
and activates a project `.venv` automatically (`python.uv_venv_auto`).

List all Python 3 versions to find latest

```sh
mise ls-remote python 3
```

Install any version greater than `3.9` for compatibility, e.g. `3.12.3`

```sh
mise install python@3.12.3
```

Set the global version if you need to for system utils and ad-hoc scripts outside projects:

```sh
mise use --global python@3.12.3
```

---
Continue to [AWSSSO](./AWSSSO.md)
