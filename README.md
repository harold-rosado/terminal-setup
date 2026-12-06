# terminal-setup

A nicer terminal for coding, set up in one step and undone in one step.

![terminal-setup: Minimal and Colorful themes](assets/preview.png)

Your prompt shows the folder, the git branch, the last commit and whether you have changes. The arrow turns red when a command fails.

Works on **Windows** (PowerShell, Git Bash, Windows Terminal) and **macOS** (zsh, bash, Terminal).

## Install

Download this project: **Code → Download ZIP**, then unzip it.

**Windows**

1. Double-click **`install.cmd`**.
2. Choose a theme and confirm with **Y**.
3. Close and reopen your terminal.

**macOS**

1. Open **Terminal**, type `bash ` (with a space), drag **`install.sh`** into the window and press **Enter**.
2. Choose a theme and confirm with **Y**. If you don't have [Homebrew](https://brew.sh), it offers to install it and asks for your Mac password.
3. Open a new Terminal window.

## Commands

| Command | What it does |
|---|---|
| `terminal-setup theme` | Switch between Minimal and Colorful |
| `terminal-setup config` | Open the theme file to change colors and extras |
| `terminal-setup uninstall` | Put your terminal back the way it was |

## Change the colors

Run `terminal-setup config` and edit the colors at the top of the file:

```toml
[palettes.colors]
user    = "#94a3b8"   # your user name
folder  = "#7dd3fc"   # the current folder
branch  = "#c4b5fd"   # the git branch
commit  = "#fde68a"   # the commit
changes = "#fda4af"   # modified files
ok      = "#34d399"   # arrow when the last command worked
error   = "#fb7185"   # arrow when the last command failed
```

Save the file and you'll see the change on the next command. Need ideas? The default colors come from the [Tailwind palette](https://tailwindcss.com/docs/colors).

To go back to the original colors, run `terminal-setup theme`, choose the same theme and answer **Y**.

## Extras

At the end of the same file there are extras, all off. To turn one on, change `disabled = true` to `disabled = false`.

| Extra | Shows |
|---|---|
| `nodejs` | Node.js version, in Node projects |
| `python` | Python version and virtual environment, in Python projects |
| `package` | Your project's version |
| `cmd_duration` | How long a command took, when it took 2 seconds or more |
| `time` | The current time |
| `line_break` | The arrow on its own line |

## Uninstall

Run `terminal-setup uninstall`, or double-click **`uninstall.cmd`** (Windows) / run `bash uninstall.sh` (macOS).

It removes only what terminal-setup added and asks whether to remove the installed programs too. Your own settings stay as they were, and any colors you changed are saved in `~/.terminal-setup/backups`.

## What it changes

- **Installs** [Starship](https://starship.rs) (the prompt) and the JetBrainsMono Nerd Font. On macOS, also zsh-autosuggestions.
- **Adds** a few marked lines to your PowerShell profile, `.bashrc` / `.bash_profile` or `.zshrc`. Nothing else in those files is touched.
- **Sets** the font and a dark color scheme in Windows Terminal or Terminal on macOS.

Every file is backed up before any change, in `~/.terminal-setup/backups`.

## Tips

- **VS Code:** to see the icons of the Colorful theme, add `"terminal.integrated.fontFamily": "JetBrainsMono Nerd Font"` to your VS Code settings. Do the same in iTerm2 or any other terminal app.
- **No branch in the prompt?** It only shows inside a folder that is a git repository.
- **Node.js extra:** some version managers (like nvm for Windows 2.x) download the Node version a project asks for the first time you enter it, and the terminal waits for it. That's your version manager, not terminal-setup.

<details>
<summary>Options for advanced users</summary>

```powershell
.\install.cmd -DryRun                  # show what it would do, change nothing
.\install.cmd -Theme colorful -Yes     # no questions
.\uninstall.cmd -RemovePrograms -Yes   # also remove the programs, no questions
```

```bash
bash install.sh --dry-run
bash install.sh --theme colorful --yes
bash uninstall.sh --remove-programs --yes
```

</details>
