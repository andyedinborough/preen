# Preen

<img src="assets/preen-readme.png" width="96" alt="Preen app icon">

Preen is an SFTP and Amazon S3 file transfer app. It is inspired by CyberDuck.

It keeps one list of connection history, browses remote folders with native file icons, and runs uploads and downloads through a transfer queue.

## Screenshots

Connection history:

![Connection history](assets/screenshots/history.png)

Open Connection:

![Open Connection dialog](assets/screenshots/connect.png)

Remote folder:

![Remote folder browser](assets/screenshots/browser.png)

## Features

- SFTP and S3 connections from an Open Connection dialog
- Connection type dropdown, primary fields, and More Options tabs
- SFTP private keys, including passphrase-protected keys
- Saved AWS profiles from `~/.aws`
- Expired AWS login sessions ask to confirm, then run `aws login` for the selected profile
- One connection history list, sorted by name, with edit and remove for each saved connection
- Click a connection column header to sort by that column
- Import Hosts from Cyberduck, in the Preen menu, adds SFTP and S3 bookmarks and leaves passwords in the Cyberduck keychain
- Transfer queue in its own Transfers window, with stop, resume, and clear completed
- Folder tree with Filename, Size, Modified, and Extension columns
- Click a file column header to sort by that column
- File list scrollbar, and Load more when an S3 folder has another page
- Dotfiles stay hidden until Hidden Files is turned on
- Native file and folder icons
- Right-click menu to open, open with or edit with a listed app or Other..., download, rename, delete, and inspect files
- Click, Command-click, Shift-click, and Shift-Up or Shift-Down select one or more files and folders
- Type a file name in the list to jump to that item
- Spacebar Quick Look preview for the selected file
- Command-Down opens the selected folder or file
- Command-Delete deletes the selected files and folders
- Dark theme follows the system appearance

## Requirements

- [Blood](https://github.com/anomalyco/blood) 0.0.28
- `sftp` and `curl` on `PATH`
- AWS CLI, if you use a saved profile that has no static keys

On Windows, install the OpenSSH Client optional feature so `sftp` is available.

## Build

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood test
sh scripts/package.sh
open dist/Preen.app
```

`scripts/package.sh` builds a release binary, writes `dist/Preen.app`, and zips it to `dist/preen-macos-arm64.zip`.

Install that bundle for the current user:

```sh
sh scripts/install.sh
open ~/Applications/Preen.app
```

`scripts/install.sh` always builds a fresh release package, quits a running Preen, and copies the bundle to `~/Applications/Preen.app`. Pass another folder to install somewhere else, such as `/Applications`.

The Mac app bundle uses the Preen icon. On Windows, `blood build` embeds that icon in `preen.exe`.

On Windows:

```powershell
blood test
blood build --release -o preen.exe
.\preen.exe
```

## Releases

Tagged versions publish Mac and Windows builds from GitHub Actions. Download the latest archive from the repository Releases page. Preen checks that page for a newer release, and About shows the version of the running app.

The Mac app is signed so its bundle matches the executable, and it is not notarized by Apple. After a download, macOS may say it could not verify Preen. Open System Settings, go to Privacy & Security, and choose Open Anyway.

## Data

Connection history and the transfer queue are stored in the app support folder:

- macOS: `~/Library/Application Support/Preen`
- Windows: `%APPDATA%\Preen`

Passwords and secret keys stay in the macOS keychain, or in the Windows app data folder. They are not written to the history file.
