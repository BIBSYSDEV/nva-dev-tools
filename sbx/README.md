# Docker sandbox kit

`nva/` is a [kit](https://docs.docker.com/sandboxes/kits/) for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`).
It is a mixin: it adds what the NVA repositories need on top of an agent such as Claude Code, and holds no agent of its own.

## What it adds

- Amazon Corretto 25 and 21 under `/usr/lib/jvm`, where Gradle finds them as toolchains.
  Each NVA build asks for one of these Java versions and Gradle picks it.
  `JAVA_HOME` and the `java` on the path are Corretto 25, which is what starts Gradle.
  At startup the JDKs are made to trust the certificate of the sandbox proxy, which all HTTPS goes through.
- Node 24 with `npm`, which Spotless needs to format Markdown.
- Open network access, so the agent reaches the whole internet unless you [narrow it](#narrow-the-network).
- Git rewrites `git@github.com:` remotes to HTTPS, where the sandbox injects credentials, so `git push` works in clones made with `wt:clone`.
- Your git name and email on commits, if you let the sandbox have them.
- A short note that tells the agent about the above.

## Use it

Kits in this format need `sbx` 0.45 or later.
`sbx` builds the kit with Docker, which must use the containerd image store: in Docker Desktop, turn on "Use containerd for pulling and storing images" under Settings, General.
`mise run sbx:run` (alias `cs`) starts a sandbox with the kit for the repository you are standing in.

To do it by hand, start a sandbox from the folder that holds your NVA clones, and point `--kit` at the kit folder:

```bash
cd "$NVA_REPOS_DIR"
sbx run claude --kit "$NVA_REPOS_DIR/nva-dev-tools/sbx/nva" .
```

`sbx` builds the kit the first time, which downloads the JDKs, and may ask you to approve the network access and the git identity.
If `sbx run claude` refuses the kit, see the `sbx` documentation for which agent references accept version 3 mixins in your version.
A sandbox keeps the kits it was created with, so create a new sandbox to pick up a change to the kit.

`sbx kit inspect "$NVA_REPOS_DIR/nva-dev-tools/sbx/nva"` shows what the kit asks for before you run it.

## Narrow the network

The kit's `network` argument is `**` by default, which allows every host.
Set it to a host pattern to allow only that, on top of what a Gradle build downloads from: Maven Central, the Gradle plugin portal, the Gradle distribution servers and JitPack.
Naming one of those, such as `jitpack.io`, allows nothing more.

To make that your own default, keep the argument in a file outside the repository and pass it when you create a sandbox:

```bash
echo "network=jitpack.io" > ~/.config/nva-sbx.args
sbx run claude --kit "$NVA_REPOS_DIR/nva-dev-tools/sbx/nva" --kit-args-file ~/.config/nva-sbx.args .
```

`--kit-arg network=jitpack.io` does the same for one sandbox.
To block single hosts and leave the rest open, add a deny rule to your own policy, which wins over the kit: `sbx policy deny network example.com`.

## Change it

- `nva/nva.yaml` is the descriptor: the network access, the startup command and the note to the agent.
- `nva/nva.dockerfile` installs the JDKs and Node.
  The Node version and its checksums are in `SHASUMS256.txt` at [nodejs.org](https://nodejs.org/dist/latest-v24.x/).
  To move to a new Corretto release, copy the version and both checksums from its release notes ([25](https://github.com/corretto/corretto-25/releases), [21](https://github.com/corretto/corretto-21/releases)) into the Dockerfile, and update `provides` in the descriptor.

The descriptor follows [version 3 of the kit specification](https://github.com/docker/sandbox-kit-spec/blob/main/docs/spec/SPEC-v3.md), which rejects unknown fields.
Check it against the specification's JSON schema after an edit:

```bash
git clone --depth 1 https://github.com/docker/sandbox-kit-spec /tmp/sandbox-kit-spec
uvx check-jsonschema --schemafile /tmp/sandbox-kit-spec/schema/kit.schema.json sbx/nva/nva.yaml
```

Keep personal settings and credentials out of the kit.
Hosts that only some of us need, such as an AWS endpoint, belong in your own `sbx policy`.
