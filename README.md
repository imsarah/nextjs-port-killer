# Next.js Port Killer

A tiny, zero-install Windows GUI that finds and kills whatever process is holding
a dev port (3000, 5173, 8080, …) — so `npm run dev` stops complaining that the
port is already in use.

Built with PowerShell + .NET WinForms, both of which ship with Windows. Nothing
to install, compile, or `npm i`.

## Requirements

- Windows 10 / 11 (Windows PowerShell 5.1, included by default)

## Install

```sh
git clone https://github.com/<your-username>/nextjs-port-killer.git
cd nextjs-port-killer
```

Windows opens `.ps1` files in an editor when you double-click them, so create a
launcher shortcut once:

```powershell
powershell -ExecutionPolicy Bypass -File .\New-Shortcut.ps1
```

This creates **`Port Killer.lnk`** in the folder (add `-Desktop` to also drop one
on your Desktop). Double-click it to launch the GUI — no console window, no
execution-policy prompt.

> Prefer not to make a shortcut? Right-click `PortKiller.ps1` → **Run with
> PowerShell**, or run `powershell -ExecutionPolicy Bypass -File .\PortKiller.ps1`.

## Usage

- **Check Port** — type a port (default `3000`) and see the process listening on it.
- **Kill This Port** — kill whatever is holding the port you typed.
- **Ports to scan** — tick the port groups you care about (Next.js, Vite, Angular,
  Storybook, Django/Flask, webpack, etc.), then **Scan Selected**. **All** / **None**
  toggle every group at once.
- **Kill Checked** — tick rows in the results list, then kill those processes.
- **Refresh** — rescan. `node` processes are highlighted in blue.

On launch it auto-scans the default-checked groups. Killing a process you don't
own may need an elevated PowerShell (right-click → **Run as administrator**), but
your own `npm run dev` processes kill fine without it.

## Configure the port groups

Each checkbox maps to one entry in the `$PortGroups` list near the top of
[`PortKiller.ps1`](PortKiller.ps1). Add, remove, or retitle groups freely — the
scan cost is the same regardless of how many ports are listed:

```powershell
[pscustomobject]@{ Name = 'My stack (1234-1236)'; Ports = @(1234,1235,1236); Default = $true }
```

Set `Default = $false` to leave a group unticked when the app opens.

## How it works

A single `netstat -ano` call lists every TCP listener; the script filters it to
the selected ports in memory and resolves process names with `Get-Process`. This
is roughly 10x faster than `Get-NetTCPConnection`, so scans complete in a few
hundred milliseconds. Listeners are detected by their foreign-address port being
`0` (e.g. `0.0.0.0:0`), which is locale-independent.

## Files

| File | Purpose |
| --- | --- |
| `PortKiller.ps1` | The GUI. |
| `New-Shortcut.ps1` | Generates a double-clickable launcher shortcut. |
| `LICENSE` | MIT. |

## License

[MIT](LICENSE) © imsarah
