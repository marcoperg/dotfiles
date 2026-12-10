# UCM mail in mu4e

UCM uses [Gmail IMAP and SMTP](https://www.ucm.es/faq/clientes-por-imap/datos-de-configuracion-genericos-por-imap).
Use Google OAuth2 for `marcop20@ucm.es`. Both `mbsync` and `msmtp` get their
access token from `pizauth`; no UCM password goes in `~/.authinfo.gpg`.

### 1. Authorize this computer

1. Sign in **as the UCM account** on Google's [personal OAuth client setup page](https://console.cloud.google.com/auth/overview/personal).
   Choose **Desktop app** and keep the client ID and secret locally. A desktop
   client supplied by UCM for this purpose also works. If project creation or
   consent is blocked, ask UCM IT: *¿Está habilitado IMAP para mi cuenta?
   ¿Puedo autorizar un cliente OAuth de escritorio para IMAP y SMTP con el
   permiso `https://mail.google.com/`?*
2. Install `pizauth` on the machine running `mbsync`. Use the
   [upstream release archive](https://tratt.net/laurie/src/pizauth/releases/)
   over HTTPS: GitHub SSH access isn't needed. Version 1.1.1 needs Rust 1.91
   or newer. With a current `rustup`, this installs a compiler just for the build:

   ```sh
   (
     set -eu
     work=$(mktemp -d)
     trap 'rm -rf "$work"' EXIT
     cd "$work"
     curl -fsSLO --retry 2 https://tratt.net/laurie/src/pizauth/releases/pizauth-1.1.1.tgz
     printf '%s  %s\n' 35cdb8242a82b3dcb0b362256a35494318a905a68c1e67361d994f2620cb93b1 \
       pizauth-1.1.1.tgz | shasum -a 256 -c -
     tar -xzf pizauth-1.1.1.tgz
     export RUSTUP_HOME="$work/rustup" CARGO_HOME="$work/cargo"
     rustup toolchain install 1.91.1 --profile minimal --no-self-update
     export PATH="$(dirname "$(rustup which --toolchain 1.91.1 cargo)"):$PATH"
     cargo install --locked --path ./pizauth-1.1.1 --root "$HOME/.local"
   )
   ```

3. Add this account to `~/.config/pizauth.conf` (a private file outside this
   checkout, mode `0600`). Substitute the two values from Google:

   ```
   account "ucm" {
       auth_uri = "https://accounts.google.com/o/oauth2/v2/auth";
       token_uri = "https://oauth2.googleapis.com/token";
       client_id = "YOUR_DESKTOP_CLIENT_ID";
       client_secret = "YOUR_DESKTOP_CLIENT_SECRET";
       scopes = ["https://mail.google.com/"];
       auth_uri_fields = {"login_hint": "marcop20@ucm.es", "prompt": "consent"};
   }
   ```

4. Run `pizauth server` (or `pizauth reload` if already running), then
   `pizauth show ucm >/dev/null`. The first call prints a sign-in URL to stderr.
   Open it locally, complete UCM sign-in, and use `pizauth status` to confirm
   an active token. By default tokens live in memory: repeat this step after
   a restart of the helper.

### 2. Check the folders and run the first sync

UCM is part of the shared [`~/.mbsyncrc`](../dotfiles/.mbsyncrc). On a new
machine, authorize UCM before starting mu4e's automatic sync. To check the
remote folder names without downloading messages:

```sh
mbsync --list-stores ucm-remote
```

On macOS, `mbsync` needs a compatible XOAUTH2 plugin. If the shell works but
mu4e reports `Unable to find a callback: 18948`, compare `SASL_PATH` in the
shell and Emacs. When it is unset, the Emacs config looks for `libxoauth2.so`
in the Homebrew `opt/cyrus-sasl/lib/sasl2/` directory.

The UCM channels map
`[Gmail]/Enviados`, `[Gmail]/Borradores` and `[Gmail]/Papelera` to local
`Sent`, `Drafts` and `Trash`. If Gmail's language changes, update only those
`Far` names in `~/.mbsyncrc`. Refiling uses an `Archive` label.
The profile skips Gmail's overlapping **All Mail** (`[Gmail]/Todos`)
folder, so old messages archived without another synced label remain web-only.

For the first download, select just the `ucm` group and pull new messages:

```sh
mkdir -p ~/Mail/UCM
mbsync --pull-new --create-near ucm
```

After that, `mbsync ucm` syncs UCM alone; mu4e runs `mbsync -a` for all three
accounts every ten minutes. Choose
**UCM** (`C`) when composing; replies in `/UCM/` use it
automatically. Gmail saves the sent copy. See the [mu index setup](../README.md#mu4e-mail-index)
to register the address with an existing index.
