# Troubleshooting

[← README](../README.md)

Every error we hit while building this lab, grouped by stage. If a **deployed** run fails, start with [debugging.md](debugging.md): the logs tell you the cause. To watch runs, logs and consumption in general, see [monitoring.md](monitoring.md). Before anything else, run the preflight from the repository root: `./verify.sh byoc-org` (macOS) or `.\verify.ps1 -OrgAlias byoc-org` (Windows). It checks most of the setup rows below automatically.

## Setup ([01-setup.md](01-setup.md))

| Symptom | Cause | Fix |
|---|---|---|
| `git: command not found` / `git` not recognized | Git not installed, or the terminal predates the install | Install Git ([Step 1](01-setup.md#step-1-git)), then open a new terminal |
| `xcrun: error: invalid active developer path` (macOS) | Command Line Tools missing after a macOS update | `xcode-select --install` |
| `@salesforce/cli update available from X to Y` | Informational | Ignore. Any CLI version from 2.130.9 works |
| `sf` not recognized right after installing (Windows) | `PATH` only updates in new terminals | Open a new terminal |
| `data-code-extension … is not a sf command` | Plugin not installed | `sf plugins install @salesforce/plugin-data-code-extension` ([Step 4](01-setup.md#step-4-code-extension-plugin)) |
| `ETARGET … No matching version found … with a date before …` | npm minimum-release-age policy | Pin an older plugin version ([Step 4](01-setup.md#step-4-code-extension-plugin)) |
| `sf plugins install` hangs on `Polling for new version(s) to become available on npm… attempt: N of 300` | Same policy: the newest version is too recent (`npm config get min-release-age`); the CLI retries `npm pack` for 5 minutes before failing | Ctrl+C, then `sf plugins install @salesforce/plugin-data-code-extension@<older version>`, e.g. `@2.0.0` |
| `npm: command not found` (macOS) | Partial Node install | Ignore. `sf` bundles its own npm |
| `PythonVersionMismatch … exactly version 3.11 is required` | venv not active; the system `python3` is a different version | `source ./env.sh` / `. .\env.ps1` |
| `PackageNotInstalled: … 'salesforce-data-customcode'` although `uv pip show` finds it | venv created without pip; the plugin checks with `pip` | `uv pip install pip`, or recreate it with `uv venv --python 3.11 --seed .venv` |
| `Activate.ps1 cannot be loaded because running scripts is disabled` | PowerShell execution policy | `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` |
| `python3` opens the Microsoft Store (Windows) | App execution aliases | Disable the `python.exe`/`python3.exe` aliases in Settings |
| `CMD: bad array subscript` / `JAVA_GATEWAY_EXITED` | No Java 17, or `JAVA_HOME` not set | Install Zulu 17, then `source ./env.sh` ([Step 8](01-setup.md#step-8-java-17-azul-zulu)) |
| `Did not find winutils.exe` / `HADOOP_HOME … unset` (Windows) | Local Spark looks for Hadoop helpers | Usually harmless ([Step 8](01-setup.md#step-8-java-17-azul-zulu)) |
| `Python worker failed to connect back` (Windows) | Spark started the wrong Python | Set `PYSPARK_PYTHON` (`. .\env.ps1` does it) |
| `Run this with 'source ./env.sh'` / `Dot-source this script` | Env script executed instead of sourced | `source ./env.sh` / `. .\env.ps1` |
| `No venv at …/byoc/.venv` | The shared venv isn't created yet, or you set up an older version of the lab (venv in `patient-xml-transform/.venv`) | Create it at the repository root: `uv venv --python 3.11 --seed .venv` then `uv pip install -r requirements-dev.txt` ([Steps 6–7](01-setup.md#step-6-clone-the-lab-and-create-the-python-311-environment)) |
| `verify.sh`: `A different venv is active` | An old or other venv is active in this terminal | `deactivate`, then `source ./env.sh` |
| `verify.sh`: plugin `need >= 2.0.0` | Plugin older than 2.0.0 (old compute size names) | `sf plugins install @salesforce/plugin-data-code-extension` |

## Org authorization ([02-authorize-org.md](02-authorize-org.md))

| Symptom | Cause | Fix |
|---|---|---|
| The browser authorizes the wrong org | Existing browser session | Log out first, or use `--browser chrome` with a private window |
| Login page loops / invalid domain | Org enforces My Domain login | `--instance-url https://<yourdomain>.my.salesforce.com` |
| `localhost refused to connect` after **Allow** | Callback port 1717 blocked (VPN, firewall, another process) | Disconnect the VPN or free the port. Without a browser, use `sf org login sfdx-url` |
| `No authorization information found for byoc-org` | Alias never created, or session expired | `sf org login web --alias byoc-org` |
| `InvalidProjectWorkspaceError` on `sf config set target-org` | The lab folder isn't an SFDX project | Don't use `--global`. Pass `-o byoc-org` on every command |
| `401` / `403` / `INSUFFICIENT_ACCESS` on run | Missing permission set, or Data 360 not available to the user | Assign Data Cloud Architect; check Feature Manager |

## Lab package ([install-lab-package.md](install-lab-package.md))

| Symptom | Cause | Fix |
|---|---|---|
| Package install refused, or a message that beta packages can't be installed | The package version is a beta, and some orgs refuse beta installs | Create the components by hand (links in [install-lab-package.md](install-lab-package.md)), or ask for a released version |
| Package installed, but no new DLOs | Installing only makes the data kit available | **Data Cloud Setup → Data Kits → (kit) → Data Kit Deploy**, choosing the `default` data space |
| DLO exists but queries say `table … does not exist` | The DLO isn't attached to the data space the lab uses | **Data Spaces → default → Add Data Lake Objects** |

## Data preparation and local run (use case 1: [03](../use-cases/patient-xml-transform/docs/03-prepare-data.md), [04](../use-cases/patient-xml-transform/docs/04-run-locally.md))

| Symptom | Cause | Fix |
|---|---|---|
| `Nonexistent flag: --config` | Wrong flag name | `--config-file` (optional; defaults to `payload/config.json`) |
| `Missing required flag target-org` | `--target-org` is required | Add `-o byoc-org` |
| `Column 'RawXml__c' not found. Did you mean 'rawxml__c'?` | Code uses mixed-case column names | Use lowercase in code: `rawxml__c` |
| `table "Patients_Enriched__dll" does not exist` (DLO visible in the UI) | DLO not in the `default` data space, or the command targets a different org | Add the DLO to `default`; check `sf org display -o byoc-org` against the browser |
| `columns are not present in the DLO … ['age__c']` | Target DLO missing a field | Add the field, or recreate the DLO with all six fields |
| `ModuleNotFoundError` | Package not installed in the venv. `--dependencies` installs nothing | `uv pip install <pkg>`; add it to `requirements.txt` |
| `zsh: no such file or directory: type` | Ran the hint `sf data-code-extension <type> scan` literally | `sf data-code-extension script scan --entrypoint ./payload/entrypoint.py` |
| `WARN NativeCodeLoader: Unable to load native-hadoop library` | Local Spark has no native Hadoop | Harmless |
| Target DLO still empty after a successful local run | Expected: the local writer only validates columns and prints | Deploy and run the transform ([05](../use-cases/patient-xml-transform/docs/05-package-and-deploy.md)) |

## Scan, zip and deploy (use case 1: [05](../use-cases/patient-xml-transform/docs/05-package-and-deploy.md))

| Symptom | Cause | Fix |
|---|---|---|
| `PipreqsScanError: Failed to scan imports using pipreqs` | `pipreqs` not in the venv | `uv pip install pipreqs`, or `scan --no-requirements` |
| `dataspace must be defined` | `dataspace` key missing from `config.json` | Add `"dataspace": "default"` |
| `DependencyBuildFileMissing … 'build_native_dependencies.sh' was not found` on `zip` or `deploy` | `scan` wrote `salesforce-data-customcode` into `requirements.txt` (pipreqs ≥ 0.6 with a plugin older than 2.0.1), so zip tries to build dependencies | Delete that line from `requirements.txt`; then upgrade the plugin to ≥ 2.0.1 or run `uv pip install -r requirements-dev.txt` (pins pipreqs < 0.6); scan and zip again |
| `[CdpCustomCodeDeployment]` feature not enabled | Code Extension off in Feature Manager | Enable it and deploy again |
| `DeploymentExists … Please use a different name` | Name already used. `--package-version` doesn't update a deployment | Deploy as `…_v2`, or delete the old transform and deployment first |
| `DeploymentExists` after a deploy failed halfway | The deployment record is created before zip and upload | Fix the cause, then delete the record or use a new name |
| `returned no file upload URL` | User or org can't create deployments | Check the permission set and Feature Manager |
| `UploadFailed (HTTP 403) … SignatureDoesNotMatch` | The org's upload URL requires server-side encryption headers (KMS key) that the CLI doesn't send; possibly a customer-managed key (BYOK), which Code Extension doesn't support | The UI fails too (*Code Extension Upload Failed*, Error Code 1004), so the problem is the org's storage setup. Use another org and open a Salesforce Support case. Delete the failed deployment first |
| Many `Deployment status: Initializing` lines | Normal. The CLI polls every second | Wait. A few minutes is typical |
| `Expected --cpu-size=CPU_L to be one of: Standard_L, Standard_XL, Standard_2XL, Standard_4XL` | Plugin 2.0.0 renamed the compute sizes; `CPU_*` names are rejected | Use `Standard_L` (or `Standard_XL`, `Standard_2XL`, `Standard_4XL`) |
| `Expected --cpu-size=Standard_L to be one of: CPU_L, CPU_XL, CPU_2XL, CPU_4XL` | Plugin older than 2.0.0 | `sf plugins install @salesforce/plugin-data-code-extension` to upgrade |
| Deployment shows `computeType: CPU_XS` in the API (plugins before 2.0.0) | Internal naming used by older plugins | Expected |

## Deployed run (Run History / logs)

How to read Run History and query the logs: [monitoring.md](monitoring.md).

| Symptom | Cause | Fix |
|---|---|---|
| `CANNOT_SAFELY_CAST … 'name__c' "STRING" to "DECIMAL(38,18)"` | Target field created with the wrong type (Number instead of Text). Local runs don't check types | Delete the transform, recreate the DLO with the right types, recreate the transform ([05](../use-cases/patient-xml-transform/docs/05-package-and-deploy.md#errors-you-may-hit-in-the-deployed-run)) |
| Deployed run fails with `Failed to startup: <column>` / `PySparkValueError: <column>` although the local run worked | Locally columns come back lowercase; in Data 360 they keep the DLO's case, so `row["policyholderid__c"]` isn't found | Add `df = df.toDF(*[c.lower() for c in df.columns])` right after `read_dlo`, then redeploy (new name, or delete the transform and Code Extension first) |
| Traceback spread over many rows of `^` | One log row per output line | Look at the `Failed to startup:` row (`queries/errors-only.json`) |
| `SDK config file not found at /mnt/customer-code/…` (DEBUG) | Informational | Harmless |
| Run succeeded, target looks empty | Wrong data space in Query Editor, or queried too early | Select `default`; query after `Success` |
| Code Extension won't delete | A data transform still references it | Delete the transform first |

## DMO → DMO (sub use case 1b: [06](../use-cases/patient-xml-transform/docs/06-dmo-to-dmo.md))

| Symptom | Cause | Fix |
|---|---|---|
| `permissions.read and permissions.write must both reference DLOs or both reference DMOs` on deploy, although the local run worked | Read and write on different layers (for example `read_dlo` on a `__dlm` name plus `write_to_dlo`) | `read_dmo` + `write_to_dmo`, and `dmo` on both sides of `permissions` |
| `DMO transforms require 'dataObjects' in config.json` | The output DMO's schema is missing | Add `dataObjects` by hand; `scan` never generates it |
| `keyQualifierName cannot be null` at `Creating data transform...` | The primary key's key qualifier doesn't point to a real output column | Add a column (e.g. `kq_patient_id__c`) and set `"keyQualifierFieldName": "kq_patient_id__c"` on the primary key |
| `DeploymentExists` right after a failed DMO deploy | The Code Extension was deployed before the transform step failed | Delete the Code Extension, then deploy again |

## External callouts (use case 2: [04](../use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md), [05](../use-cases/address-geolocation-callout/docs/05-run-locally.md), [06](../use-cases/address-geolocation-callout/docs/06-package-and-deploy.md))

| Symptom | Cause | Fix |
|---|---|---|
| `CredentialError: Could not find 'external_callout_config.json'` | Local run started outside the package folder, or the file is missing | Run from the package folder, or set `DATACUSTOMCODE_EXTERNAL_CALLOUT_CONFIG` to the file's absolute path |
| `No credential configuration found for 'callout:…'` / `missing the mandatory 'auth_type'` | The key in the local file doesn't match the code, or `auth_type` is missing | Match `callout:<NAME>` exactly; copy the structure from `external_callout_config.example.json` |
| `Could not resolve a URL for 'callout:…'` | No Named Credential in the org **and** no `target_url` in the local file | Add `target_url`, or create the Named Credential |
| `WARNING … Connect API URL resolution failed … Falling back to 'target_url'` (local) | The org has no Named Credential of that name yet | Expected before the org setup; the local run still works |
| Every row `CALLOUT_EXCEPTION` locally | No network, or VPN/proxy blocks the API host | Test the host with `curl -I`; disconnect the VPN |
| Every row `CALLOUT_EXCEPTION` **only when deployed** | Org setup: Named Credential missing or not enabled for callouts, no principal, or the Platform Integration User lacks the permission set | Recheck step 4 of use case 2; rerun the Apex assignment snippet; run the transform again (no redeploy needed) |
| `HTTP_403` / `HTTP_429` from the API | The API refused or rate-limited the calls | Respect its usage policy (Nominatim: descriptive `User-Agent`, max 1 request/second); retry later |
| **Developer Console** isn't in the Setup gear menu | Not offered in some orgs | Open `https://<your-domain>.lightning.force.com/_ui/common/apex/debug/ApexCSIPage`, or, from `use-cases/address-geolocation-callout`, run `sf apex run --file scripts/assign-permset-to-piu.apex --target-org byoc-org` |
| `Stopped: found 0 Platform Integration User(s)` in the Apex debug log | The integration user has a different name in this org | Look it up with a `User` query, then fix the name in the snippet |
| Real API key showing in `git status` | `external_callout_config.json` with secrets about to be committed | It's git-ignored in this repo; never rename it or force-add it. Commit only the `.example.json` |

## Functions and search indexes (use case 3: [04](../use-cases/faq-chunking-function/docs/04-run-locally.md), [05](../use-cases/faq-chunking-function/docs/05-package-and-deploy.md), [06](../use-cases/faq-chunking-function/docs/06-use-in-search-index.md))

| Symptom | Cause | Fix |
|---|---|---|
| `Missing required flag test-with` | `function run` needs a test request | Add `--test-with ./payload/tests/test.json` |
| `Generated 0 chunks` | The text has no `FAQ <number>.` markers | The split rules are specific to this format; adapt `_FAQ_SPLIT` to your document |
| `Function signature does not match a supported type…` | The `function(...)` types were changed | Use exactly `SearchIndexChunkingV1Request` and `SearchIndexChunkingV1Response` |
| **Code Extension** missing as a chunking strategy, or the function not in the list | Deployment not **Deployed** yet, or not deployed as Search Index - Chunking | Wait for **Deployed**; redeploy with `function deploy` |
| Search index **Ready** but no chunks | The PDF didn't upload or ingest | Check the data library's files and status, then rebuild the index |
| Still a few large chunks | You're looking at the default index, or the pdf row still uses a built-in strategy | Open the new index's own **Chunk Data Model Object**; check its chunking settings |
| Index run fails with a timeout | Function runs are cancelled after 5 minutes | Simplify the logic |
| Code Extension won't delete | A search index still uses it | Delete the search index first |

## Still stuck?

- Rerun the failing command with a clean environment: open a new terminal, `source ./env.sh`, then `./verify.sh byoc-org`.
- Read the full error. The plugin's `Try this:` hints are generic, and the real cause is usually in the lines above them.
- Official docs: [Code Extension in Data 360](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-custom-code.html) · [CLI plugin issues](https://github.com/salesforcecli/plugin-data-code-extension) · [SDK issues](https://github.com/forcedotcom/datacloud-customcode-python-sdk)
