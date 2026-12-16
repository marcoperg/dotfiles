# Dotfiles

Personal workstation configuration and bootstrap scripts. `create-links.sh`
links the tracked files into their expected locations; system package changes
remain an explicit, separate step.

Bootstrap `~/knowledge` before running Emacs: the init file intentionally loads
Lisp packages from the Episteme and Praxis repositories. Ciao is not installed
by `install-system-deps.sh`; install it separately when reverse source navigation
is required.

## Mail

The password-based mail accounts use `~/.authinfo.gpg` entries of the form:

```
machine imap.domain.tld login [USER] password [PASS] port 993
machine smtp.domain.tld login [USER] password [PASS] port 587
```

UPM, IMDEA and UCM share `~/.mbsyncrc`; `mbsync -a` syncs all three.
For UCM authentication, use [the Gmail OAuth2 setup](mail/README.md).

## AI Tool Configuration

`create-links.sh --managed` manages these configuration files individually,
leaving their runtime state directories intact and moving replaced files into
`~/.dotfiles.backups`:

- `~/.zshenv`
- `~/.local/bin/opencode`
- `~/.claude/settings.json`
- `~/.claude/keybindings.json`
- `~/.config/opencode-v2/opencode/opencode.jsonc`
- `~/.config/opencode-v2/opencode/cli.json`

OpenCode V2 is the default. The single `opencode` launcher
preserves the working V2 profile without moving credentials
or sessions. Retired V1 configuration and service definitions have been removed;
bootstrap does not link V1 configuration, merge its state, or install its service.
On Linux, bootstrap still installs and starts the Emacs daemon when available.
Run `./create-links.sh --managed` to apply managed settings.
Use `./create-links.sh --opencode` to apply only the OpenCode launcher and
configuration, without touching other managed files or services. Existing local
CLI settings are backed up before linking the tracked file.

The OpenCode configuration discovers reusable Ciao guidance from
`~/clip/Systems/ciao-skills/skills` and the private `knowledge-ecosystem` skill
from `~/knowledge/praxis/skills`. Bootstrap the knowledge repositories before
linking dotfiles so that the latter exists. Loading `knowledge-ecosystem`
requires an OpenCode permission prompt; its private content remains in Praxis
and is not copied into this public repository.

### OpenCode V2

On Linux, install V2 with the standalone installer:

```sh
curl -fsSL https://opencode.ai/v2/install | bash
./create-links.sh --opencode
```

For Homebrew installations:

```sh
brew install anomalyco/tap/opencode-v2
brew unlink opencode-v2
./create-links.sh --managed
opencode --version
opencode debug paths
```

On Linux, `opencode` prefers the standalone V2 binary at
`~/.opencode/bin/opencode` (a leftover V1 binary is ignored). Otherwise it uses
the Homebrew `opt/opencode-v2/bin/opencode` executable on
Apple Silicon, Intel macOS, or Linuxbrew. It also discovers a manually installed
binary at `~/.local/opt/opencode-v2/bin/opencode`. For another installation, set
`OPENCODE_BIN` to the absolute path of the v2 executable. On Linux, the V2 curl
installer manages the standalone binary; keep `~/.local/bin` first on PATH so
the managed launcher continues to select the V2 profile.

The launcher keeps all four XDG roots under directories named `opencode-v2`:
configuration in `~/.config`, data in `~/.local/share`, state in `~/.local/state`,
and cache in `~/.cache`. OpenCode appends `opencode/` to each root. Inherited
explicit OpenCode config/database overrides are cleared. Project configuration
is still loaded normally and must use a format compatible with v2.

Interactive launches, `opencode run`, and `opencode mini` use private servers
with `--standalone`. Management commands pass through normally; commands that
start a shared server use the isolated v2 profile. Authenticate with `/connect`
on first use. No legacy server or V1 binary is required. V1 runtime data is not
used by the default entry points and may be retained separately.

From Emacs, `M-x my/opencode` (`C-c a o`) opens V2 directly in a fresh vterm in
the current project root, or the current directory outside a project, on every
host. The redundant `opencode2` launcher and Emacs command are retired; bootstrap
removes the old launcher symlink when it belongs to this checkout.
The `C-c a 1` and `C-c a 2` bindings are retired. Restart Emacs or evaluate the
updated definitions and keybindings to apply the change to a running instance.

Disable any previously installed V1 server once on each existing host:

```sh
# macOS (if the legacy LaunchAgent was installed)
launchctl disable "gui/$(id -u)/local.opencode.server"
launchctl bootout "gui/$(id -u)/local.opencode.server"
# Linux (if the legacy user service was installed)
systemctl --user disable --now opencode.service
```

After confirming no V1 work remains, remove `~/.opencode/bin/opencode` only if
it reports a V1 version, plus obsolete V1 config links and the retired service
definition. Do not remove credentials or session databases, or recursively
delete `~/.opencode` or `~/.config/opencode`. Keep `~/.local/bin` on PATH for
the managed V2 launcher. The Mac's V1 binary, managed config links, and legacy
LaunchAgent were removed on 2026-11-01; other hosts require separate checks.

`dotfiles/opencode-v2/` owns the active skills, skill permissions, MCP
connections, and CLI settings. Ciao, Isabelle and Rocq tools are exposed directly with
`codemode: false`. `Alt+o` / leader-`o` cycle v2 transcript verbosity. The v1
`shell-env.ts` plugin has been removed; v2 inherits the launcher's shell
environment. Managed configuration changes reload automatically.

The v2 `chatgpt-compat.ts` plugin removes outgoing OpenAI reasoning-effort update
markers. GPT-6 normally lowers these to `configuration_update` input items,
which ChatGPT subscription sharing rejects. The selected reasoning level still
applies to the request; stored history is preserved.

V2's own update checks are disabled. On Linux with the standalone installation,
update with `opencode upgrade --method curl`, then restart V2.
For Homebrew installations, update the binary explicitly with
`brew upgrade anomalyco/tap/opencode-v2`, then `brew unlink opencode-v2` again
and restart V2. To uninstall the binary, use `brew uninstall opencode-v2`.
Runtime data and credentials remain local and are not tracked or backed up.

### Other managed configuration

The managed configuration also installs:

- `~/.local/bin/e`, which attaches a terminal frame and self-starts an Emacs
  daemon if necessary
- `~/.ssh/config`, with a local untracked override at `~/.ssh/config.local`
- the native macOS Ghostty configuration, including Ghostty SSH environment and
  terminfo integration

On a remote development host, install Emacs and OpenCode first, clone the
knowledge and Ciao repositories at the paths used below, run
`./install-system-deps.sh`, and then run `./create-links.sh`. The Linux bootstrap
only starts services whose executables are present.

The `marco` user must have lingering enabled for these services to start at
boot without an interactive login:

```sh
sudo loginctl enable-linger marco
loginctl show-user marco -p Linger
```

Do not add `~/.claude.json`, `~/.claude/` runtime state, or
`~/.config/opencode/node_modules/`; they contain account data, sessions, and
generated dependencies.

Do not back up or track `~/.opencode`, `~/.local/share/opencode`,
the corresponding directories under `~/.local/state`, or any current or retired
OpenCode account profile's runtime/cache directories, including `opencode-v2`. They
contain authentication, sessions, logs, and generated state. Reinstall OpenCode
and authenticate again on a rebuilt host.

The Ghostty configuration allows OSC 52 clipboard reads and writes so remote
Emacs can integrate with the Mac clipboard. Treat processes on SSH hosts as able
to request clipboard contents; change `clipboard-read` back to `ask` when that
trust is not appropriate.

## System Dependencies

Emacs packages listed in `dotfiles/emacs/init.el` install automatically on
first startup. Install system-backed integrations such as mu4e, mail
synchronization, vterm, PDF Tools, spelling, and LaTeX with:

```sh
./install-system-deps.sh
```

The script supports Ubuntu/Debian (`apt-get`), Arch Linux (`pacman`, plus
`paru` or `yay` for the AUR `mu` package), and macOS or Linux with Homebrew.
LaTeX is included on apt, Arch, and macOS; a Linuxbrew installation requires a
separate TeX distribution.
It also installs the remote-development shell, compiler/LSP, Node, search, and
terminal tools, including `clangd`, TypeScript Language Server, `jq`, Neovim,
ripgrep, rlwrap, tmux, and Zsh. It installs Clingo where the package manager
provides it and reports when apt requires a separate installation. Emacs, Ciao,
and OpenCode remain explicit installations because their required versions and
source trees are selected separately. Native `ciao_asp` sessions require both
the Clingo executable and matching `clingo.h` and libclingo files.
The pinned TypeScript tooling requires Node.js 18 or newer; on distributions
whose package repository provides an older Node, install an approved current
Node release before running this script.
When the `apt-get` version of mu is too old for current Emacs releases, the
script builds a pinned mu release under `~/.local` and verifies its checksum.
It does not run from `create-links.sh`, so linking dotfiles never changes
system packages unexpectedly.

### mu4e mail index

mu4e reads its personal addresses from the mu index. On a new host, initialize
`~/Mail` with the Emacs context addresses and the older IMDEA alias:

```sh
mu init --maildir="$HOME/Mail" \
  --personal-address=marco.perez@alumnos.upm.es \
  --personal-address=marco.perez@software.imdea.org \
  --personal-address=marco.perez@imdea.org \
  --personal-address=marcop20@ucm.es &&
  mu index
```

`mu info store` lists the registered addresses. To update an existing index,
quit mu4e first (`q` in its main view) and keep any other addresses or custom
index settings. If you use mu labels, export them with `mu labels export FILE`
before `mu init` and restore them with `mu labels import FILE` after `mu index`.

Saving a mu4e draft (`C-x C-s`) still puts it in the account's synced Drafts
folder. Emacs keeps its separate `#...#` crash-recovery files under
`$XDG_STATE_HOME/emacs/mail-auto-save/` (default `~/.local/state/emacs/mail-auto-save/`),
so mbsync doesn't upload them as additional drafts.

## Local Emacs Configuration

Put optional, machine-specific Emacs configuration in `~/.emacs.d/local.d/`.
With the usual dotfiles links, this is `dotfiles/emacs/local.d/` in this
checkout. The entire directory is ignored by Git.

```sh
mkdir -p ~/.emacs.d/local.d
```

For example, create `~/.emacs.d/local.d/10-preferences.el`:

```elisp
;;; 10-preferences.el --- Local preferences -*- lexical-binding: t; -*-
(setq display-time-24hr-format t)
```

At the end of startup, `init.el` loads top-level `.el` files from that directory
in alphabetical order, after the shared configuration. Numeric prefixes such
as `10-` and `20-` make the order explicit. A missing directory is fine; hidden
files, editor backups, and subdirectories are skipped. A broken snippet emits
a warning and the remaining snippets still load.

- Run `M-x my/load-local-config` to re-evaluate all local snippets.
- Rename a snippet to end in `.el.disabled` to skip it on future loads.
  Restart Emacs to clear settings already applied by that snippet.
- Keep local package installation in the snippet, using
  `(package-install 'some-package t)` when needed. The second argument prevents
  package.el from saving the package selection into the tracked `init.el`.
- Install any required system tools explicitly on each machine. Local snippets
  are not distributed by Git; copy them separately when setting up another host.

## MiniZinc

`dotfiles/emacs/my-minizinc.el` provides the MiniZinc menu and commands, loaded
by `init.el`. The shared package list installs `minizinc-ts-mode` automatically.
Editing requires Emacs 29.1 or newer with tree-sitter support.

Install the MiniZinc tools and bundled solvers explicitly. On macOS:

```sh
HOMEBREW_NO_INSTALL_CLEANUP=1 brew install --cask minizincide
minizinc --solvers
```

On Linux, install the [official MiniZinc bundle](https://www.minizinc.org/downloads/)
and make its `bin` directory available on Emacs's `exec-path` and `PATH`.
On each machine, run `M-x minizinc-ts-install-treesit-grammar` once to install
the grammar, then open a `.mzn` model or `.dzn` data file.

The **MiniZinc** menu includes these commands, plus the manual and customization:

| Action | Shortcut |
|---|---|
| Solve the current model | `C-c C-s` (also `C-c C-c`) |
| Choose another solver and solve | `C-u C-c C-s` |
| Save and check the model without solving | `C-c C-t` |
| Stop the current compilation/solver | `C-c C-k` |
| Next/previous error | `M-g n` / `M-g p` |

Results appear in a compilation buffer. For a model with a separate data file,
use `M-x compile` and enter, for example:

```sh
minizinc --solver gecode model.mzn instance.dzn
```

## Isabelle/HOL

Opening a `.thy` file or running `M-x isar-mode` loads the optional pinned
editing/LSP integration. Normal startup does not load it, install it, or warn
about missing dependencies. Missing installations are reported on mode entry;
`M-x my/isar-mode` remains a compatibility alias. Installation is explicit,
not an automatic download of an unpatched reader.

See [`dotfiles/isabelle/README.md`](dotfiles/isabelle/README.md) for bootstrap,
MCP integration, compatibility pins, source fixes, tests, and rollback.

## Rocq and UniMath

Use [Proof General](https://proofgeneral.github.io/) for stepping through proofs
and [Company-Coq](https://github.com/cpitclaudel/company-coq) for completion and
navigation. They work in both GUI and terminal Emacs; no LSP is needed.
After restarting Emacs, run `M-x my/rocq-install-emacs-packages` once to install
them from the configured archives. Use the current MELPA Proof General for
Rocq 9.x, not the old 4.5 release. Proof General associates `.v` with `coq-mode`
once installed; for a Verilog file use `M-x verilog-mode` or a file-local mode
declaration.

For **development in the UniMath source tree**, use a local opam switch and
[Dune, as in UniMath CI](https://github.com/UniMath/UniMath/blob/master/.github/workflows/build-unimath.yml).
Don't install a separate released `coq-unimath` library in this switch.
On macOS, install `opam` with `brew install opam`. On Linux use your distribution
package manager. Then, on the machine where Emacs runs:

```sh
opam init --bare --no-setup  # only if opam is not initialized yet
git clone https://github.com/UniMath/UniMath.git ~/clip/Systems/UniMath
cd ~/clip/Systems/UniMath
opam switch create . ocaml-base-compiler.5.4.1 --no-install
opam install --switch=. rocq-core.9.3.0 coq-core.9.3.0 dune.3.23.1
opam exec --switch=. -- dune build UniMath/Foundations/PartB.vo
```

These are starting versions for UniMath `master` as of November 2026. Use Dune
3.23.1 for this checkout: 3.24.2 and 3.25.0 produced invalid imports in the
generated `All.v` files. `coq-core` provides the legacy commands used by
UniMath's separate `make sanity-checks`. The first build above checks a file
and its dependencies without building all of UniMath; run
`opam exec --switch=. -- dune build` for the full build.

Open `UniMath/Foundations/PartB.v` from the checkout (not from `_build/`).
[`my-rocq.el`](dotfiles/emacs/my-rocq.el) detects UniMath by its Dune files,
runs `dune rocq top` for the active proof, and uses the same switch for builds,
including with daemon-started Emacs. There's no global `opam env`, `COQPATH`,
or `coq-prog-name` override. Dune supplies the flags and compiled load path;
the legacy `_CoqProject` is ignored because it targets the source tree and
contains `-type-in-type`.

For joint development, open files under `~/fun/sympl-padic-workspace/`.
The sibling `UniMath/` and `sympl-padic-rocq/` projects share the workspace's
`_opam` switch and `_build` tree. Both use `dune rocq top`; `./build` at the
workspace root checks the completed SymplPadic development. Company-Coq can
complete imported names after stepping through their `Require Import`.
Other Rocq projects keep Proof General's normal build settings.

Proof General's smart layout gives the Rocq script two thirds of the width,
with goals above responses on the right. `C-c C-l` refreshes the layout.
For wider goals, set `(setq my/rocq-script-width-fraction 0.6)` and refresh.

| Action | Emacs key |
|---|---|
| Step forward / retract | `C-c C-n` / `C-c C-u` |
| Process to point | `C-c C-RET` (or `C-c RET` in a terminal) |
| Exit the current proof process | `C-c C-x` |
| Save and build this UniMath or SymplPadic file with Dune | `C-c m` (`M-x my/unimath-build-file`) |
| Complete a Rocq name at point | `C-RET` (`M-x company-manual-begin`) |
| Jump to a definition with Company-Coq | `M-.` |
| Toggle Unicode input (`TeX`, e.g. `\lambda`) | `C-\` |

Save new files before stepping. After adding imports or rebuilding a dependency,
save and exit the proof process (`C-c C-x`), then step again so Dune can refresh
the dependencies. Use `C-c m`, not Proof General's Make-based Compile command,
for a full check of the current file. Run the editor regression tests with
`emacs --batch -Q -l tests/test_rocq.el`.

If undo previously failed with `edit_at dummy`, load the updated `my-rocq.el`
and restart the proof process. The helper prevents Proof General's EasyCrypt
hook, if loaded, from recording invalid undo states in Rocq scripts.

### OpenCode: interactive Rocq proofs

The local `rocq` MCP uses [rocq-mcp-evolve](https://github.com/LLM4Rocq/rocq-mcp-evolve)
and the [rocq-unimath skill](dotfiles/opencode-v2/skills/rocq-unimath/SKILL.md).
With the project's local switch ready, run once per switch root:

```sh
cd ~/fun/sympl-padic-workspace  # or the standalone UniMath checkout
~/dotfiles/dotfiles/opencode-v2/rocq/rocq-mcp --install "$PWD"
opencode mcp list
```

The [launcher](dotfiles/opencode-v2/rocq/rocq-mcp) uses Python 3, Git and
opam to build the pinned server against that switch's Rocq. It builds private
dependencies in a temporary directory and keeps the executable under
`~/.local/share/rocq-mcp/`. Rerun after changing Rocq, OCaml, the workspace
path or the server pin. If an open client doesn't see `rocq`, use `/reload`.

Ask OpenCode to open `isofhlevelsn` in `PartB.v` and show its goal, or to
search for `nattohz` in the open SymplPadic proof. Each `rocq_open` starts
a fresh prover with the file's `dune rocq top` arguments. Tactics, searches
and rollback share that state until the next open. The
[UniMath patch](dotfiles/opencode-v2/rocq/unimath.patch) leaves the choice of
`Defined.` or `Qed.` explicit, so computational proofs can stay transparent.
The MCP and Proof General share saved files. `rocq_dune_build` checks the
saved `.vo` target, including files outside the default build.

Run the integration check from `~/dotfiles` with
`ROCQ_TEST_WORKSPACE=~/fun/sympl-padic-workspace python3 tests/test_rocq_mcp.py`.

## Knowledge System Integration

The Emacs configuration expects the sibling repositories under `~/knowledge`:

- `episteme` for authored knowledge and its Ciao relation query layer
- `bibliotheca` for the Better BibTeX bibliography and generated catalogue
- `praxis` for practical-note utilities

Domain behavior is versioned with the repository that owns it. The init file
loads `episteme/lisp/episteme-citations.el` and
`praxis/lisp/praxis-utils.el`; dotfiles only owns package configuration and key
choices. This prevents the Emacs parser for relation-query output from drifting
away from the Episteme CLI that produces it.

The citation workflow uses:

- `C-c b` to insert or edit an Org citation through Citar
- `C-c B` on an Episteme citation to open its Bibliotheca item
- `C-c B` in a Bibliotheca item to choose an Episteme citation or
  `informed-by` occurrence. Citation jumps have exact line and column positions;
  relation-drawer assertions have an exact line and a synthetic column of 1.

Reverse navigation requires `python3`, `ciao-shell`, and an executable
`~/knowledge/episteme/bin/query-relations`. The query wrapper rebuilds its
ignored Ciao facts before use, so no generated relation database is tracked in
dotfiles or Git.

### Org PDF previews and study mirror

`dotfiles/emacs/my-org-pdf.el` wraps native Org LaTeX export; it does not replace
the renderer or require scripts/configuration in the notes directories.

- **`C-c n p` / `M-x my/org-pdf-preview`** asks to save the current note, then
  opens or refreshes its cached PDF in another Emacs window. An unchanged preview
  is reused. Preview PDFs are separate from the study library.
- **`C-c n P` / `M-x my/org-pdf-update-directory`** selects a source directory
  and updates missing/stale PDFs recursively. The binding is also available in
  Dired. It does not open a reader or export linked notes outside the selection.
- **`C-u`** before either command forces rebuilding.
- **`M-x my/org-pdf-show-log`** shows progress, warnings, failures, and retained
  compiler-log locations. **`M-x my/org-pdf-cancel`** clears queued work and stops
  after the active note's compiler finishes normally.

By default, sources are under `~/knowledge/episteme/`; the study mirror is its
Git-ignored `.pdfs/` directory. Source-relative paths and filenames are preserved:

```text
math/Cryptography/…/One-time Pad.org
.pdfs/math/Cryptography/…/One-time Pad.pdf
```

Browse that mirror normally with Dired and PDF Tools. All work files, dependency
records, diagnostics, and previews stay under `~/.cache/emacs/org-pdf/`. Inline
LaTeX previews also use this cache instead of creating new `ltximg/` directories.
Customize `my/org-pdf-source-root`, `my/org-pdf-mirror-directory`, or
`my/org-pdf-cache-directory` if needed; work/cache must remain outside the source
tree. No generated Org copies or catalogue are created.

Updates track source contents, transitive local setup/include files,
bibliography, images, TeX recorder inputs, rendering settings, and link mappings.
A shared-setup change invalidates its dependants but only the selected directory
is compiled now. Workers run serially in a clean background Emacs, with Babel
execution and startup previews disabled. Sources and existing buffers are not
modified or killed; known modified dependencies are offered for saving. Internal
temporary file copies are never offered for saving. A failed build never replaces
that note's previous PDF. Ordinary native Org export remains available unchanged.

Each compilation attempt has a fresh private work directory, so an earlier Biber
failure cannot poison a later build. Emacs's native file lock serializes workers
even across separate Emacs instances and handles stale owners after a crash.

Study PDFs link to selected documents' final relative PDF paths; external
headings and out-of-scope notes are labelled **(Org)** and open their source file.
Same-document heading links remain native. A failed directory update is reported
as incomplete; correct PDF navigation requires successful target exports. Preview
links use source files, never overwrite study links, and do not create PDFs for
neighbouring notes. Mirror names follow source filenames rather than titles or
`EXPORT_FILE_NAME` overrides. Remote setup/include/bibliography inputs are not
supported by this local dependency cache.

The mirror and cache are disposable generated output, not annotation storage.
Old scattered `.pdfs/` folders or authored `.tex` files are never deleted by these
commands. The retired move-after-export helpers and their Babel-prefix override
have been removed.

Run the isolated regression tests without loading the workstation init:

```sh
emacs --batch -Q -l tests/test_org_pdf.el
```
