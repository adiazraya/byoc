# 1. Environment setup

[← README](../README.md) · Next: [2. Authorize your org →](02-authorize-org.md)

## How this page is organized

| Part | When | What |
|---|---|---|
| [**Part A: One-time installation**](#part-a-one-time-installation) | Once per laptop | Steps 1–8 install the tools, clone the lab and create its Python environment |
| [**Part B: Every new terminal**](#part-b-every-new-terminal) | Every time you open a terminal for this lab | One command re-enters the environment, plus a preflight check |

Part B comes after Part A because it needs what Part A creates (the `.venv` and Java 17). In Steps 6 and 7 you activate the venv by hand. From then on, Part B does it for you.

## Goal and guiding principle

Code Extension needs **exactly Python 3.11** and **Java 17**. You'll get both **without changing your laptop's defaults**:

- `uv` installs Python 3.11 into **one shared `.venv` at the root of the lab**. All use cases use it, and it doesn't touch your system Python.
- Java 17 is installed next to any JDK you already have and is selected **only** in the lab terminal.
- The CLI plugin is added to `sf` without affecting your other plugins.

Official reference: [Set Up Salesforce CLI for Code Extension](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/set-up-sdk.html).

## What you'll install

| Component | Version | Why | Scope |
|---|---|---|---|
| Git | Any recent | Clones the lab repository | Global |
| Salesforce CLI (`sf`) | ≥ 2.130.9 | Runs every Code Extension command | Global |
| Node.js LTS + npm | LTS | Required **on Windows** by the official guide | Global |
| Code Extension plugin | **≥ 2.0.0** (2.0.1 recommended) | Adds `sf data-code-extension …`. The lab uses the compute sizes introduced in 2.0.0 | Added to `sf` |
| uv | Latest | Installs Python 3.11 and creates the venv | User-level tool |
| Python | **Exactly 3.11** | Code Extension runtime. The plugin rejects every other version | Lab `.venv` only |
| `salesforce-data-customcode` SDK | Latest | Python library and local Spark runner | Lab `.venv` only |
| `pipreqs` | **Below 0.6** | Used by `scan` to detect your imports. See Step 7 for why it's pinned | Lab `.venv` only |
| Azul Zulu OpenJDK | **17.x** | PySpark needs a JVM for local runs | Side by side, per terminal |

The SDK and `pipreqs` are listed in [`requirements-dev.txt`](../requirements-dev.txt), so one command installs both.

## Org prerequisites

- Edition: Developer, Enterprise, Performance or Unlimited ([availability](https://help.salesforce.com/s/articleView?id=sf.c360_a_dc_editions.htm&type=5)).
- **Code Extension** enabled in **Feature Manager** ([how to](https://help.salesforce.com/s/articleView?id=data.c360_a_feature_manager.htm&language=en_US&type=5)).
- Permission set **Data Cloud Architect** assigned to your user.
- The org must **not** have BYOK (Bring Your Own Key) enabled. Code Extension isn't supported there.

---

## Part A: One-time installation

Do Steps 1–8 once. If a step is already done on your machine, skip it.

### Step 1: Git

Check whether Git is already there:

```bash
git --version
```

If it prints a version, go to Step 2. Otherwise, install it:

macOS. Use either option:

```bash
xcode-select --install       # Apple's Command Line Tools, which include git
# or, if you use Homebrew:
brew install git
```

Windows:

```powershell
winget install --id Git.Git -e --source winget
```

You can also use the **Git for Windows** installer from [git-scm.com](https://git-scm.com/install/windows). Keep the default options.

Open a **new** terminal and run `git --version` again.

Official reference: [git-scm.com/install](https://git-scm.com/install/mac) (macOS) · [git-scm.com/install/windows](https://git-scm.com/install/windows).

> **You may face (macOS):** `xcrun: error: invalid active developer path` when you run `git`. macOS was updated and the Command Line Tools need reinstalling. Run `xcode-select --install` and accept the prompt.
>
> **You may face (Windows):** `git` isn't recognized right after installing. Only new terminals see the updated `PATH`. Open a new terminal.
>
> **No Git at all?** On the [repository page](https://github.com/adiazraya/byoc), click **Code → Download ZIP** and unzip it into a folder named `byoc`. You can do the whole lab like that, but you won't be able to `git pull` later updates.

### Step 2: Salesforce CLI

```bash
sf version
```

If `sf` isn't found or the version is below 2.130.9, install it from [Install Salesforce CLI](https://developer.salesforce.com/docs/atlas.en-us.sfdx_setup.meta/sfdx_setup/sfdx_setup_install_cli.htm). Use the `.pkg` on macOS and the `.exe` on Windows. To update an existing install, run `sf update`.

> **You may face:** `@salesforce/cli update available from X to Y` on every command. This is informational only. Any version from 2.130.9 works, and the lab was built on 2.150.6.
>
> **You may face (Windows):** `sf` isn't recognized right after installing. The installer updated `PATH`, but only new terminals see it. Open a new terminal.

### Step 3: Node.js (Windows only)

Install [Node.js LTS](https://nodejs.org/en/download), then check it:

```powershell
node --version
npm --version
```

> **You may face (macOS):** `node` works but you get `npm: command not found`. This means a partial Node install. You can ignore it, because `sf` bundles its own Node and npm.

### Step 4: Code Extension plugin

```bash
sf plugins install @salesforce/plugin-data-code-extension
sf plugins
```

The output must list `data-code-extension` at version **2.0.0 or later**, preferably **2.0.1 or later**. If you already had an older version, the same `install` command upgrades it.

> **Why 2.0.0?** Plugin 2.0.0 renamed the compute sizes. `--cpu-size` now accepts `Standard_L`, `Standard_XL`, `Standard_2XL` and `Standard_4XL`, and **rejects** the old `CPU_L`, `CPU_XL`, `CPU_2XL` and `CPU_4XL`. The lab's commands use the new names. Official pages that still show `CPU_L` predate the change.
>
> **You may face:** `data-code-extension script init is not a sf command`. Code Extension isn't part of the base CLI, so the plugin isn't installed yet. Run the install above.
>
> **You may face:** `npm error code ETARGET … No matching version found for …@X.Y.Z with a date before <date>`. Your npm setup only accepts packages older than a minimum age. This is often a corporate policy, and the newest plugin release is too recent. List the versions with their publish dates, then pin the newest one that's older than the date in the error.
>
> macOS:
> ```bash
> curl -s https://registry.npmjs.org/@salesforce/plugin-data-code-extension \
>   | python3 -c "import sys,json; t=json.load(sys.stdin)['time']; [print(k,v) for k,v in t.items() if k[0].isdigit()]" | tail -10
> ```
> Windows:
> ```powershell
> (Invoke-RestMethod https://registry.npmjs.org/@salesforce/plugin-data-code-extension).time
> ```
> Then install that version:
> ```bash
> sf plugins install @salesforce/plugin-data-code-extension@<version>
> ```
> **You may face:** the install hangs on `Polling for new version(s) to become available on npm… attempt: N of 300`. This is the same minimum-age policy, as seen by the CLI. Before installing, `sf` verifies the plugin by downloading the newest version with `npm pack`, and retries once a second for 5 minutes. If the newest version is too recent for your policy, every attempt fails silently, and you only see `ETARGET` at the end. Press **Ctrl+C** and install a pinned version that's old enough, for example `sf plugins install @salesforce/plugin-data-code-extension@2.0.0`. To see your policy, run `npm config get min-release-age` (in days) or `npm config get before`.
>
> If the policy forces you onto a version **below 2.0.0**, use the old names (`CPU_L` instead of `Standard_L`) wherever the lab says `--cpu-size`, and expect `verify.sh` to flag the plugin version.

### Step 5: Install uv

macOS:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh      # or: brew install uv
```

Windows:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"   # or: winget install --id=astral-sh.uv -e
```

Open a new terminal and run `uv --version`.

> **Why uv?** To get Python 3.11, the official guide suggests pyenv on macOS, or python.org, the Microsoft Store or pyenv-win on Windows. uv does the same job with one tool on both platforms. It downloads the interpreter itself, keeps it out of your system Python and installs heavy dependencies (pyspark, pandas) much faster.

### Step 6: Clone the lab and create the Python 3.11 environment

The commands are the same on both platforms. The venv goes at the **repository root**, because it's shared by every use case:

```bash
git clone https://github.com/adiazraya/byoc.git
cd byoc
uv python install 3.11
uv venv --python 3.11 --seed .venv
```

Activate the venv and check the version:

macOS:

```bash
source .venv/bin/activate
python3 --version          # Python 3.11.x
```

Windows:

```powershell
.venv\Scripts\Activate.ps1
python --version           # Python 3.11.x
python3 --version          # must ALSO print 3.11.x
```

> **You may face:** `Error (PythonVersionMismatch): Python version 3.15.0 is installed, but exactly version 3.11 is required`. The plugin checks `python3` first, then `python`, on your `PATH`. It accepts **only** 3.11, so newer versions fail too, because Data 360 runs your code on 3.11. Don't downgrade your system Python. Activate the venv in every lab terminal instead ([Part B](#part-b-every-new-terminal) makes this one command).
>
> **You may face:** `Error (PackageNotInstalled): Required package 'salesforce-data-customcode' is not installed`, even though `uv pip show` finds it. By default, `uv venv` creates environments **without pip**, and the plugin checks the SDK with `pip`/`python3 -m pip show`. The `--seed` flag above adds pip. If you already created the venv without it, run `uv pip install pip`.
>
> **You may face (Windows):** `Activate.ps1 cannot be loaded because running scripts is disabled on this system`. PowerShell's execution policy blocks scripts. Allow them **for this session only**: `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`.
>
> **You may face (Windows):** `python3` opens the Microsoft Store, or `python3 --version` prints nothing. Windows ships "App execution aliases" that shadow the venv's `python3`. Turn off the `python.exe` and `python3.exe` entries in **Settings → Apps → Advanced app settings → App execution aliases**, then open a new terminal.
>
> **Upgrading from an earlier version of this lab?** Earlier versions kept the venv in `patient-xml-transform/.venv`. Create the new one at the root with the commands above. You can delete the old folder: it's ignored by git, and nothing uses it any more.

### Step 7: Install the SDK inside the venv

With the venv active, at the repository root:

```bash
uv pip install -r requirements-dev.txt
python -m pip show salesforce-data-customcode
```

[`requirements-dev.txt`](../requirements-dev.txt) installs `salesforce-data-customcode` (the SDK) and `pipreqs`. The official guide uses `python3.11 -m pip install …` on macOS or `py -3.11 -m pip install …` on Windows. Inside the active venv, `uv pip install` does the same and keeps the SDK out of your global Python. The first install pulls in pyspark, pandas and numpy, so it can take a few minutes.

`pipreqs` isn't in the official list. `scan` calls it to work out which packages your code imports, and without it scan fails. The file pins it **below 0.6**: pipreqs 0.6.0 reports the SDK import as `salesforce-data-customcode`, and plugins older than 2.0.1 then write the SDK into `requirements.txt`. With the SDK listed there, `zip` stops with `DependencyBuildFileMissing` (see [troubleshooting](troubleshooting.md)). With the pin, `scan` behaves the same whatever plugin version you have. If pipreqs is missing, see [Step 1 of the deploy doc, use case 1](../use-cases/patient-xml-transform/docs/05-package-and-deploy.md#step-1-scan).

> Don't confuse this file with each use case's own `requirements.txt`. That one lists the packages the **deployed** code needs in Data 360, and it's empty for all the lab's use cases.

### Step 8: Java 17 (Azul Zulu)

macOS:

```bash
brew install --cask zulu@17
/usr/libexec/java_home -V          # lists every installed JDK; 17.x must be there
```

Windows:

```powershell
winget install -e --id Azul.Zulu.17.JDK
dir "C:\Program Files\Zulu"        # a zulu-17… folder must be there
```

Installers are also available at [azul.com/downloads](https://www.azul.com/downloads/?version=java-17-lts&package=jdk). See also [Installing Azul Zulu on Windows](https://docs.azul.com/core/install/windows).

> **You may face:** `spark-class: line 97: CMD: bad array subscript`, `head: illegal line count -- -1` and `[JAVA_GATEWAY_EXITED] Java gateway process exited before sending its port number` on the first local run. PySpark can't find a usable JDK. Install Zulu 17 and set `JAVA_HOME` in the same terminal, which [Part B](#part-b-every-new-terminal) does for you.
>
> **You may face (Windows):** `WARN Shell: Did not find winutils.exe` / `HADOOP_HOME and hadoop.home.dir are unset`. Local Spark looks for Hadoop helpers. This is usually harmless, because the lab reads and writes Data 360, not your local disk. Only if a local file write fails, put `winutils.exe` in `C:\hadoop\bin` and set `$env:HADOOP_HOME="C:\hadoop"`.
>
> **You may face:** `Python worker failed to connect back`, or a long Java stack trace ending in `PythonRunner`. Spark started its workers with a different Python. Set `PYSPARK_PYTHON` to the venv's Python, which [Part B](#part-b-every-new-terminal) also does.

---

## Part B: Every new terminal

Part A installed everything. Now you only need to **enter the environment**: do this **every time you open a new terminal** for the lab, from the repository root (`byoc/`). You don't repeat any install. The scripts change nothing globally, and closing the terminal undoes them.

Try it now, right after Step 8.

macOS: [`env.sh`](../env.sh)

```bash
cd byoc
source ./env.sh
```

Windows: [`env.ps1`](../env.ps1)

```powershell
cd byoc
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
. .\env.ps1
```

Each script:

1. Activates the shared venv at `byoc/.venv`.
2. Sets `JAVA_HOME` to Java 17 and puts it first on `PATH`.
3. Sets `PYSPARK_PYTHON` to the venv's Python.
4. Prints the Python and Java versions.

Then go into the use case you're working on, for example `cd use-cases/patient-xml-transform`. The environment stays active when you change folder.

> **You may face:** `Run this with 'source ./env.sh'` or `Dot-source this script`. You ran the script as a program, so its settings died with it. Use `source ./env.sh` on macOS, or `. .\env.ps1` on Windows (dot, space, path).
>
> **You may face:** `No venv at …/byoc/.venv`. The shared venv doesn't exist yet. If you set up an earlier version of the lab, your venv is in the old place. Redo Steps 6 and 7 at the repository root.
>
> **Note:** `uv run sf data-code-extension …` also runs inside the venv without activating it, but you still need Java 17 on `JAVA_HOME`. The env scripts handle both, so the rest of the lab assumes you used them.

### Preflight check

Whenever something looks wrong, and once after Part A, run this from the repository root:

macOS:

```bash
./verify.sh byoc-org
```

Windows:

```powershell
.\verify.ps1 -OrgAlias byoc-org
```

The check is read-only. It covers Git, the CLI and plugin versions, Python 3.11 on the `PATH`, the shared venv, pip and the SDK inside it, `pipreqs`, Java 17 on `JAVA_HOME` and the org connection. Every failed check prints the command that fixes it.

The **org** check fails until you finish [2. Authorize your org](02-authorize-org.md). That's expected at this point.

---

[← README](../README.md) · Next: [2. Authorize your org →](02-authorize-org.md)
