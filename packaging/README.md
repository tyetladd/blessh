# Distribution packages: Homebrew, Fedora COPR, Ubuntu PPA

How to set up the accounts and publish blessh with Homebrew (macOS), in a
Fedora COPR and in an Ubuntu (Launchpad) PPA. COPR and Launchpad build
without network access, so the Rust crates are vendored into the source
package (`packaging/vendor-tarball.sh`).

| File | What it is |
|---|---|
| `packaging/rpm/blessh.spec` | RPM spec: offline build, runs the blessh-core tests, creates the `_blessh` user and the `bluetooth` group |
| `.copr/Makefile` | COPR's `make_srpm` entry point: vendors the crates and writes the source RPM |
| `packaging/ppa/debian/` | Debian packaging for the PPA |
| `packaging/ppa/build-source.sh` | Builds the signed-to-be source package for one Ubuntu series into `dist/ppa/<series>/` |
| `packaging/ppa/upload.sh` | Signs (`debsign`) and uploads (`dput`) the source packages to a PPA |
| `packaging/homebrew/blessh.rb.in` | Homebrew formula template; `render.sh` fills in the release tarball's URL and checksum |
| `packaging/macos/build-tarball.sh`, `sign.sh` | Build and sign the macOS program |

Rust 1.89 or later is needed (`rust-version` in `Cargo.toml`). Fedora 43
and Ubuntu 26.04 have it; Ubuntu 24.04 builds with its `cargo-1.89` and
`rustc-1.89` packages.

## Homebrew (macOS)

blessh is published in a **tap**, a GitHub repository named
`<owner>/homebrew-tap` with the formula in `Formula/blessh.rb`, not in
homebrew-core. The formula installs the prebuilt, signed program from the
GitHub release; it keeps the program at a fixed path and signs it with the
same certificate in every release, because macOS keys the Bluetooth
permission to both (see the formula's comments).

Upstream already publishes this way: `brew install lomalkin/tap/blessh`.
A tag `blessh-vX.Y.Z` makes CI (`.github/workflows/blessh.yml`) build the
macOS tarball, render the formula and commit it to the tap of the
repository's owner. Changes such as resumable sessions reach that tap
only through an upstream release, so the simplest way to ship them is a
pull request upstream.

### A fork's own tap

1. **Tap repository.** Create a public, empty repository
   `<owner>/homebrew-tap` on GitHub (the `homebrew-` prefix is what lets
   `brew tap <owner>/tap` find it).
2. **Deploy key.** Make a key pair without a passphrase:
   ```
   ssh-keygen -t ed25519 -N '' -C blessh-tap -f tap_key
   ```
   Add `tap_key.pub` to the tap: Settings → Deploy keys → **Allow write
   access**. Store the private key as a secret of the blessh repository:
   ```
   gh secret set HOMEBREW_TAP_DEPLOY_KEY -R <owner>/blessh < tap_key
   ```
   Then delete both files.
3. **Signing certificate.** Without it the program is signed ad hoc and
   macOS asks for the Bluetooth permission again after every upgrade. A
   self-signed certificate is enough; `docs/development.md`, "Releases",
   has the commands. It sets `BLESSH_SIGN_P12` and
   `BLESSH_SIGN_P12_PASSWORD` (use `-R <owner>/blessh`). Keep the `.p12`
   and its password in a password manager: a new certificate costs every
   user one more permission prompt.
4. **Actions.** Forks start with Actions turned off: enable them in the
   fork's Actions tab. Public repositories have free minutes, macOS
   runners included.
5. **Release.** Set `version` in the workspace `Cargo.toml` to one that
   upstream will not use for something else, commit, and push the tag:
   ```
   git tag blessh-vX.Y.Z && git push <remote> blessh-vX.Y.Z
   ```
   The release job publishes the GitHub release and commits
   `Formula/blessh.rb` to `<owner>/homebrew-tap`. The formula's URL
   follows the repository it was built in (`render.sh` reads
   `GITHUB_REPOSITORY`).

Users then install with:

```
brew install <owner>/tap/blessh
blessh server enable        # optional: serve this Mac over Bluetooth
```

`lomalkin/tap/blessh` and `<owner>/tap/blessh` are the same program and
conflict; `brew uninstall` one before installing the other.

The Linux `install.sh` still downloads from upstream's releases
(`packaging/linux/install.sh`); a fork that publishes its own `.deb`
files would change that too.

### Trying a formula before a release

```
BLESSH_TARGETS=aarch64-apple-darwin packaging/macos/build-tarball.sh
packaging/homebrew/render.sh blessh dist/blessh-<version>-macos.tar.gz \
    "file://$PWD/dist/blessh-<version>-macos.tar.gz" > blessh.rb
brew tap-new --no-git <user>/local
cp blessh.rb "$(brew --repository <user>/local)/Formula/"
brew install <user>/local/blessh
```

### homebrew-core

A formula in homebrew-core (`brew install blessh` without a tap) is
reviewed by the Homebrew maintainers. It must build from source, it
should be a stable release, and the project has to be notable: Homebrew's
"Acceptable Formulae" page asks for at least 30 forks, 30 watchers or 75
stars, and use beyond its authors. It would also lose the fixed-path and certificate signing that
keeps the Bluetooth permission, so the tap stays the better place for
now.

## Fedora COPR

### Account

1. Create a Fedora account at <https://accounts.fedoraproject.org>. No
   group membership is needed.
2. Log in at <https://copr.fedorainfracloud.org> with it.

### Project

1. **New Project**, name `blessh`.
2. Chroots: `fedora-43-x86_64`, `fedora-43-aarch64`,
   `fedora-rawhide-x86_64`, `fedora-rawhide-aarch64` (add older releases
   as wanted).
3. Leave **network access during builds** off: the RPM builds offline
   from the vendored crates. The source RPM step always has network.

### Package

**Packages** → **New package** → **SCM**:

| Field | Value |
|---|---|
| Package name | `blessh` |
| Clone URL | the repository's HTTPS URL |
| Committish | the branch to build (for example `dev`) |
| Subdirectory | empty |
| Spec file | `packaging/rpm/blessh.spec` |
| SRPM build method | `make_srpm` |

Tick **Auto-rebuild** to build on every push; it also needs the webhook
from the project's **Settings** → **Integrations** added to the GitHub
repository (Settings → Webhooks).

### Building

Click **Rebuild** on the package, or from a shell with `copr-cli`:

1. Copy the block from <https://copr.fedorainfracloud.org/api/> into
   `~/.config/copr`. The token expires after about 180 days.
2. `copr-cli buildscm --clone-url <url> --commit <branch> --spec packaging/rpm/blessh.spec --method make_srpm <user>/blessh`

To check the source RPM step locally before pushing:

```
docker run --rm -v "$PWD:/src:ro" -v "$PWD/dist/srpm:/out" fedora:43 \
    sh -c 'dnf -y -q install make && cp -r /src /tmp/s && cd /tmp/s && make -f .copr/Makefile srpm outdir=/out'
```

### Installing

```
sudo dnf copr enable <user>/blessh
sudo dnf install blessh
```

## Ubuntu PPA (Launchpad)

### Account

1. Create a Launchpad account at <https://launchpad.net> (**Log in /
   Register**; it is an Ubuntu One account).
2. If Launchpad asks for it, sign the Ubuntu Code of Conduct on your
   profile page.

### Signing key

Uploads must be signed with a GPG key registered on Launchpad, and the
key's user ID must be the maintainer written into `debian/changelog`
(`DEBFULLNAME <DEBEMAIL>`).

```
gpg --full-generate-key            # RSA, 4096 bits, real name and email
gpg --fingerprint <email>
gpg --keyserver keyserver.ubuntu.com --send-keys <FINGERPRINT>
```

On your Launchpad profile, **OpenPGP keys** → paste the fingerprint. It
can take a few minutes until the keyserver has the key. Launchpad sends
an encrypted email: decrypt it (`gpg -d`, with the message body as input)
and open the link inside to confirm.

### PPA

1. On your profile, **Create a new PPA**: URL name `blessh`, a display
   name such as "blessh: SSH over Bluetooth LE".
2. **Change details** → **Processors**: tick **arm64** besides amd64, for
   Raspberry Pis. Save.

### Building and uploading

Source packages are built per Ubuntu series (`noble` = 24.04,
`resolute` = 26.04) in an Ubuntu container, so Docker is needed:

```
export DEBFULLNAME="Your Name" DEBEMAIL="you@example.com"
packaging/ppa/build-source.sh noble
packaging/ppa/build-source.sh resolute
packaging/ppa/upload.sh <launchpad-user>/blessh noble resolute
```

`upload.sh` runs interactively (it asks for the key's passphrase) and
uses `~/.gnupg` from the host. The version is
`<version>-0ppa<rev>~<series>1`, with `<version>` from `Cargo.toml`;
a second upload of the same upstream version needs a higher revision:
`build-source.sh noble 2`. Launchpad then builds the binaries, which takes
about 20 to 40 minutes per architecture; it emails the result.

### Installing

```
sudo add-apt-repository ppa:<launchpad-user>/blessh
sudo apt install blessh
```

## After installing

Both packages leave the server off: `blessh server enable` starts it.
The client (`blessh`, `blessh scan`) works right away.
