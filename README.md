# Shell profiles

Git-aware PowerShell and Bash prompts with a Berserk-inspired red, gold, and charcoal color palette. Both use the Git CLI; no extra modules are required.

## Repository layout

```text
powershell/Microsoft.PowerShell_profile.ps1  PowerShell 7 profile
powershell/install.ps1                      PowerShell 7 installer
bash/.bashrc                                Git Bash / WSL Bash profile
bash/install.sh                              Git Bash / WSL Bash installer
```

The prompt shows the current path, repository, branch, tracked-file status, and upstream divergence. It keeps prompt checks lightweight; run `gs` (or `gst`) for the full report, including untracked files and recursive submodule branches.

Both profiles start in `C:\workspace` when that directory is available. The Bash profile supports both Git Bash (`/c/workspace`) and WSL (`/mnt/c/workspace`). Edit the startup-directory section in the relevant file if you want a different default.

## PowerShell 7 setup

Open PowerShell 7 (`pwsh`), change to the repository root, and run the installer:

```powershell
pwsh -NoProfile -File .\powershell\install.ps1
```

The installer backs up an existing profile before replacing it and skips the copy if it is already current. It does not change execution policy.

If script execution is disabled for your account, allow local profiles with:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

Restart PowerShell 7 to load the profile. A machine- or organization-enforced execution policy may prevent changing this setting.

PowerShell 7 uses red for directory names and orange for table headers, replacing its default blue/green accents. To make PowerShell 7 the default in Windows Terminal, open **Settings > Startup > Default profile** and select **PowerShell** (not **Windows PowerShell**).

## Git Bash or WSL setup

From Git Bash or WSL, change to the repository root and run:

```bash
bash ./bash/install.sh
```

The installer copies the profile into `~/.config/powershell-profile/`, backs up an existing `~/.bashrc` if it needs to edit it, and adds a source line only once. Run `source ~/.bashrc` to load it now, or open a new shell.
