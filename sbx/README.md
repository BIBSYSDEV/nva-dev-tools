# Docker sandbox kit

`nva/` is a [kit](https://docs.docker.com/sandboxes/kits/) for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`).
It is a mixin: it adds what the NVA repositories need on top of an agent such as Claude Code, and holds no agent of its own.

## What it adds

- Amazon Corretto 25 at `/usr/lib/jvm/amazon-corretto-25`, where Gradle finds it as a toolchain.
  The NVA builds ask for this vendor and version, and a sandbox cannot download it while a build runs.
- Network access to what a Gradle build downloads from: Maven Central, the Gradle plugin portal, the Gradle distribution servers and JitPack.
- Git rewrites `git@github.com:` remotes to HTTPS, where the sandbox injects credentials, so `git push` works in clones made with `wt:clone`.
- Your git name and email on commits, if you let the sandbox have them.
- A short note that tells the agent about the above.

## Use it

Kits in this format need `sbx` 0.45 or later.
Start a sandbox from the folder that holds your NVA clones, and point `--kit` at the kit folder:

```bash
cd "$NVA_REPOS_DIR"
sbx run claude --kit "$NVA_REPOS_DIR/nva-dev-tools/sbx/nva" .
```

`sbx` builds the kit the first time, which downloads the JDK, and may ask you to approve the network access and the git identity.
If `sbx run claude` refuses the kit, see the `sbx` documentation for which agent references accept version 3 mixins in your version.
A sandbox keeps the kits it was created with, so create a new sandbox to pick up a change to the kit.

`sbx kit inspect "$NVA_REPOS_DIR/nva-dev-tools/sbx/nva"` shows what the kit asks for before you run it.

## Change it

- `nva/nva.yaml` is the descriptor: the network access, the startup command and the note to the agent.
- `nva/nva.dockerfile` installs the JDK.
  To move to a new Corretto release, copy the version and both checksums from its [release notes](https://github.com/corretto/corretto-25/releases) into the Dockerfile, and update `provides` in the descriptor.

The descriptor follows [version 3 of the kit specification](https://github.com/docker/sandbox-kit-spec/blob/main/docs/spec/SPEC-v3.md), which rejects unknown fields.
Check it against the specification's JSON schema after an edit:

```bash
git clone --depth 1 https://github.com/docker/sandbox-kit-spec /tmp/sandbox-kit-spec
uvx check-jsonschema --schemafile /tmp/sandbox-kit-spec/schema/kit.schema.json sbx/nva/nva.yaml
```

Keep personal settings and credentials out of the kit.
Hosts that only some of us need, such as an AWS endpoint, belong in your own `sbx policy`.
