# Introduction

Pre-built databases:

- vulnerability database for [dep-scan](https://github.com/AppThreat/dep-scan), including OS and application vulnerabilities. The following VDB settings were used:

- NVD_START_YEAR: 2020 or 2016 (10y db)
- GITHUB_PAGE_COUNT: 10, 20 (10y db), or 30 (app only db)
- The v7.0.x full database (and the shards split from it) also carries Bottlerocket (BRSA) and Oracle Linux (ELSA) advisories. Every v7.0.x database carries Seal Security advisories for Seal-rebuilt packages; the app-only variants carry only the application ecosystems (PyPI, npm, Maven, Go, RubyGems) of that feed
- The v7.0.x databases also carry the published security advisories of the repositories in the default of `GITHUB_ADVISORY_REPOSITORIES` in vulnerability-db (cdxgen/cdxgen and its sister projects, opencontainers/runc, containerd/containerd and moby/moby), including those GitHub has not copied into its global advisory database. A repository that cannot be read is reported as a warning in the build log, and the build carries on without it

## Manual download

The v6 databases that include OS packages (`vdbxz`, `vdbxz-extended`, `vdbxz-10y`,
`vdbxz-10y-extended`, `vdbxz-ubuntu` and their `vdbzst` counterparts) are no
longer updated. The published images can still be pulled, but their data stays
as it was at the last build. For current OS data, use the VDB 7 images described
below, such as `vdb7-full` or `vdb7-full-10y`. The app-only v6 databases and the
other distro databases are still built.

To download this database manually, use the [ORAS cli](https://oras.land/cli/)

```bash
export VDB_HOME=$HOME/vdb
oras pull ghcr.io/appthreat/vdbzst:v6 -o $VDB_HOME
zstd -d *.zst
rm *.zst
```

Or use the xz version.

```bash
export VDB_HOME=$HOME/vdb
oras pull ghcr.io/appthreat/vdbxz:v6 -o $VDB_HOME
tar -xvf *.tar.xz
rm *.tar.xz
```

Use the name suffix `-app`, to download a database containing only application vulnerabilities.

```bash
export VDB_HOME=$HOME/vdb
# ghcr.io/appthreat/vdbzst-app:v6
oras pull ghcr.io/appthreat/vdbxz-app:v6 -o $VDB_HOME
tar -xvf *.tar.xz
rm *.tar.xz
```

Use the name suffix `-10y`, to download a larger database with data from 2016.

```bash
export VDB_HOME=$HOME/vdb
# ghcr.io/appthreat/vdbzst-10y:v6
oras pull ghcr.io/appthreat/vdbxz-10y:v6 -o $VDB_HOME
tar -xvf *.tar.xz
rm *.tar.xz
```

## VDB 7 images

`build-vdb7.yml` publishes two kinds of artifact, and the difference decides
how you consume them.

**Complete databases** (`completeness=full`) — install as the main database:

| Image                                     | Scope                                  | Job                        |
| :---------------------------------------- | :------------------------------------- | :------------------------- |
| `ghcr.io/appthreat/vdb7-full`             | app + OS, everything incl. CPE         | `full_builder`             |
| `ghcr.io/appthreat/vdb7-full-extended`    | app + OS, 2020+, metadata tables       | `full_variant_builder`     |
| `ghcr.io/appthreat/vdb7-full-2y`          | app + OS, 2024+                        | `full_variant_builder`     |
| `ghcr.io/appthreat/vdb7-full-2y-extended` | app + OS, 2024+, metadata tables       | `full_variant_builder`     |
| `ghcr.io/appthreat/vdb7-full-10y`         | app + OS, 2016+                        | `full_variant_builder`     |
| `ghcr.io/appthreat/vdb7-full-10y-extended`| app + OS, 2016+, metadata tables       | `full_variant_builder`     |
| `ghcr.io/appthreat/vdb7-app-only`         | app ecosystems, 2020+                  | `app_only_builder`         |
| `ghcr.io/appthreat/vdb7-app-extended`     | app ecosystems, 2020+, metadata tables | `app_extended_builder`     |
| `ghcr.io/appthreat/vdb7-app-2y`           | app ecosystems, 2024+                  | `app_2y_builder`           |
| `ghcr.io/appthreat/vdb7-app-2y-extended`  | app ecosystems, 2024+, metadata tables | `app_2y_extended_builder`  |
| `ghcr.io/appthreat/vdb7-app-10y`          | app ecosystems, 2016+                  | `app_10y_builder`          |
| `ghcr.io/appthreat/vdb7-app-10y-extended` | app ecosystems, 2016+, metadata tables | `app_10y_extended_builder` |

```bash
vdb db refresh full --app-only   # vdb7-app-only, the CLI default
vdb db refresh full --image ghcr.io/appthreat/vdb7-app-10y-extended:v7.0.x-xz
```

**Shards** (`completeness=partial`) — for the shard store only, placed with
`vdb db refresh <shard>`: `vdb7-deb`, `vdb7-rpm`, `vdb7-apk`, `vdb7-app`,
`vdb7-cpe` and one per purl type, all emitted by the `shard_builder` job,
which splits the database that `full_builder` published. `vdb db refresh full`
rejects them by design.

`vdb7-app` and `vdb7-app-only` are therefore different artifacts: the first is
a slice of the full database, the second a database built from an app-only
ingest. They used to share the `vdb7-app` repo and tag, which meant two jobs
raced every build and whichever finished last decided what `vdb7-app`
contained. Do not merge them back.

Tags follow the v7 convention: `v7.0.x-xz` / `v7.0.x-zst` for the pinned
release line and `v7-xz` / `latest-xz` (and zst equivalents) for the newest
build. Nothing publishes a bare `v7.0.x`. Every artifact is mirrored to the
Hugging Face dataset by `sync-vdb7-hf-from-oras.yml` under `v7-<name>/`;
`full`, `deb`, `rpm`, `apk` and the two `app-10y` variants are mirrored
compressed only, the rest also as raw `.vdb7`.

The OS-inclusive `-extended` and `-10y` images of the 6.7.x line are no longer
built. Their v7 equivalents are `vdb7-full-extended`, `vdb7-full-10y` and
`vdb7-full-10y-extended`.

### Workflow scripts

Manifest handling lives in `.github/scripts/vdb7_meta.py`, shared by
`build-and-upload-vdb7` and `split-and-upload-vdb7`, rather than in inline
`python -c` blocks — see the script's docstring for the indentation and
quoting failures that motivated it.

dep-scan would automatically use this database for all the scans using the environment variable `VDB_HOME`.

## Private on-premise registry

A private registry is usually not required since the entire vdb comprises only two files - an index and a db. Any mounted share is usually sufficient. If you are looking for your private registry, you can try [Zot Registry](https://zotregistry.io/v1.4.3/). In addition to Zot, ORAS cli can work with [many](https://oras.land/docs/adopters) OCI-native container image registries.

