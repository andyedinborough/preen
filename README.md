# Preen

Preen is an SFTP and Amazon S3 file transfer app. It is inspired by CyberDuck.

It keeps one list of connection history, browses remote folders with native file icons, and runs uploads and downloads through a transfer queue.

## Features

- SFTP and S3 connections from an Open Connection dialog
- Connection type dropdown, primary fields, and More Options tabs
- SFTP private keys, including passphrase-protected keys
- Saved AWS profiles from `~/.aws`
- Expired AWS login sessions ask to confirm, then run `aws login` for the selected profile
- One connection history list, with edit and remove for each saved connection
- Transfer queue with stop, resume, and clear completed
- Native file and folder icons
- Right-click menu to open, edit, download, rename, delete, and inspect files
- Spacebar Quick Look preview for the selected file

## Requirements

- [Blood](https://github.com/anomalyco/blood) 0.0.28
- `sftp` and `curl` on `PATH`
- AWS CLI, if you use a saved profile that has no static keys

On Windows, install the OpenSSH Client optional feature so `sftp` is available.

## Build

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood test
blood build --release -o preen
sh scripts/package-macos.sh
open dist/Preen.app
```

The Mac app bundle uses the Preen icon. On Windows, `blood build` embeds that icon in `preen.exe`.

On Windows:

```powershell
blood test
blood build --release -o preen.exe
.\preen.exe
```

## Releases

Tagged versions publish Mac and Windows builds from GitHub Actions. Download the latest archive from the repository Releases page.

## Data

Connection history and the transfer queue are stored in the app support folder:

- macOS: `~/Library/Application Support/Preen`
- Windows: `%APPDATA%\Preen`

Passwords and secret keys stay in the macOS keychain, or in the Windows app data folder. They are not written to the history file.
