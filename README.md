# dotfiles

Personal macOS and Ubuntu configuration managed with [chezmoi](https://www.chezmoi.io/).
Both platforms use Homebrew for command-line tools and age to restore encrypted
files. Mac setup also installs desktop apps, applies macOS defaults, and
configures the Dock and login items.

On both platforms, `chezmoi init` asks for a hostname once per machine. Press
Enter to keep the current name. If you choose a new name, the next apply sets
the Mac's Bonjour name (`LocalHostName`) or the Ubuntu system hostname. The
Mac's display name stays unchanged. On Ubuntu, a matching `127.0.1.1` entry in
`/etc/hosts` follows the rename.

To revisit the setup prompts, run `chezmoi init --prompt --apply`.

## Set up a new Mac

Before starting:

- Sign in to iCloud and the Mac App Store.
- Enable **Sync Desktop & Documents Folders** in **Finder Settings → General**.
- Give the terminal **Full Disk Access** in **System Settings → Privacy & Security**.
- Have the age recovery passphrase available.

Run the bootstrap:
```bash
setup_script="$(curl -fsSL https://raw.githubusercontent.com/qrivi/dotfiles/main/assets/scripts/setup.sh)" && bash -c "$setup_script"
```

Available profiles:
- `macos-base`: shared shell tools and desktop applications.
- `macos-work`: everything in `macos-base`, plus development and work tools.

After setup finishes, best to reboot the Mac so all macOS settings take effect.

In **System Settings → Accessibility → Read & Speak**, download **Ava (Premium)**
for English (US) and **Claire (Enhanced)** for Dutch (Netherlands). The scripts
save these voice selections, but the voice downloads remain manual.


## Set up an Ubuntu Server

Use an interactive SSH session or console as your regular user with sudo access.
Have the age recovery passphrase ready. The bootstrap selects the `ubuntu`
profile automatically, installs system prerequisites with APT, then installs
the CLI packages with Homebrew at `/home/linuxbrew/.linuxbrew`.

Run the bootstrap:
```bash
setup_script="$(curl -fsSL https://raw.githubusercontent.com/qrivi/dotfiles/main/assets/scripts/setup.sh)" && bash -c "$setup_script"
```

The bootstrap installs Zsh and sets it as your login shell after applying your
dotfiles. Once Zsh is your login shell, setup removes `~/.bashrc`,
`~/.bash_logout`, and `~/.bash_history`. Existing Ubuntu installs with Zsh as
the login shell get the same cleanup on their next apply. Reconnect to use Zsh
on your next SSH login, or run `zsh -l` in your current session.

### Short hostnames

The `mbp21` and `mbn26` SSH aliases use the names registered with the home
router. On Ubuntu, the hook sets `ResolveUnicastSingleLabel=yes` when
`systemd-resolved` is active. This lets all applications send short names
to the configured DNS servers, including any public or VPN resolvers.

On macOS, if a VPN takes over DNS, use `ssh qrivi@mbn26.local` on the same LAN.

### Key-only SSH

Chezmoi manages the entire `~/.ssh/authorized_keys` file on macOS and Ubuntu.

After chezmoi restores the keys, the Ubuntu hook verifies a login with the
restored key before disabling password and keyboard-interactive authentication.
It validates the effective SSH settings before reloading the service.

## Encryption

This checkout uses age's hybrid ML-KEM-768 and X25519 recipient. It requires
age 1.3.0 or later and chezmoi 2.72.1 or later.

On a fresh install, setup prompts for the recovery passphrase and restores the
identity from `key.txt.age` to `~/.config/chezmoi/key.txt` with mode `0600`.
On an existing Mac or Ubuntu install, run `chezmoi update --init` once to load
the new recipient. Enter the same recovery passphrase when prompted. Chezmoi
adds the new identity to the local key file and keeps the previous identity so
you can still decrypt older revisions. Subsequent applies reuse the local key
file. If it is lost, the next full apply prompts for recovery again.

Files with the `encrypted_` source attribute are ciphertext in Git and are
decrypted only when chezmoi builds the target state. The additional `private_`
attribute restricts the target file to the current user.


## GnuPG key maintenance

Chezmoi restores the encrypted SSH keys, shell secrets, and Maven settings on
both platforms. It also imports the GnuPG secret-key and ownertrust exports and
restores the age-encrypted revocation certificates. The
`run_onchange_after_20-import-gnupg-keys.zsh.tmpl` script runs after package
installation. macOS uses GPG Suite and Ubuntu uses APT's GnuPG and terminal
pinentry.

After creating a new GPG key, first find its full primary-key fingerprint:

```zsh
gpg --list-secret-keys --with-subkey-fingerprints
```

GPG normally creates a certificate in `~/.gnupg/openpgp-revocs.d` at the same
time as the key. If it is missing, create one using the full fingerprint:

```zsh
gpg --output ~/.gnupg/openpgp-revocs.d/FINGERPRINT.rev \
  --generate-revocation FINGERPRINT
chmod 600 ~/.gnupg/openpgp-revocs.d/FINGERPRINT.rev
```

Choose reason `0` (no reason specified) and leave the optional description
blank. Creating this certificate does not revoke the key; it is an emergency
recovery artifact that must remain private.

Add the certificate to chezmoi with age encryption:

```zsh
chezmoi add --encrypt ~/.gnupg/openpgp-revocs.d/FINGERPRINT.rev
```

Then open the source repository and refresh both encrypted exports directly,
without writing plaintext exports to disk:

```zsh
chezmoi cd
gpg --batch --armor --export-secret-keys \
  | chezmoi encrypt --output=assets/gnupg/secret-keys.asc.age
gpg --batch --export-ownertrust \
  | chezmoi encrypt --output=assets/gnupg/ownertrust.txt.age
exit
```

Refresh the secret-key export in the same way after changing a key passphrase
or revoking a key. A passphrase change does not alter the fingerprint or public
key, but the encrypted export otherwise retains the old passphrase. A revoked
key is deliberately kept in the export because it may still be required to
decrypt historical data or verify old signatures.
