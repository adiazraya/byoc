# 5. Run the script locally

**Use case 2: Address geolocation (external callout)** · [All use cases](../../../README.md#part-2-use-cases)

[← 4. Set up the callout](04-set-up-the-callout.md) · Next: [6. Package and deploy →](06-package-and-deploy.md)

> **Labels:** 🔧 **Technical** = the same for any Code Extension. 🌍 **Use case** = specific to the geolocation example. See [step 3](03-prepare-data.md) for the full legend.

You'll run the script on your laptop. It reads the real policyholders from your org and makes **real calls to Nominatim**. Like any local run, the target DLO isn't written: the result is printed.

**Before you start:**
- Both DLOs pass the [check in step 3](03-prepare-data.md#check-before-you-continue).
- `external_callout_config.json` is in the package folder ([step 4, Step 1](04-set-up-the-callout.md#step-1-create-the-local-callout-config)). The org's Named Credential is optional for a local run.

## Step 1: Know what the script does

The script has a technical skeleton, which you reuse, and use-case logic, which you replace:

| Part of [`entrypoint.py`](../payload/entrypoint.py) | What it does | Label |
|---|---|---|
| `SOURCE_DLO`, `TARGET_DLO` constants | Names the DLOs to read and write. `scan` reads them to build `config.json` | 🔧 pattern, 🌍 names |
| `Client()`, `client.read_dlo(...)`, `df.sparkSession` | Opens the SDK client, reads the source, gets the Spark session from it | 🔧 |
| `df = df.toDF(*[c.lower() for c in df.columns])` | Lowercases the column names right after reading. Locally they're already lowercase; in the deployed run they keep the DLO's case (`PolicyholderId__c`). Without this line the code works locally and fails in Data 360 | 🔧 (keep it in every script) |
| `NAMED_CREDENTIAL = "geo_nominatim"` | The Named Credential the callouts go through | 🔧 pattern, 🌍 name |
| `_build_address()` | Joins the address parts, skipping blanks | 🌍 |
| `HTTPRequestBuilder()…build()` + `client.named_credential_request()` | Builds and sends one callout | 🔧 |
| `try/except` around the callout, `is_success`, `json.loads` | Turns every failure into a status instead of crashing the run | 🔧 pattern |
| Nominatim URL, `format=jsonv2`, `results[0]["lat"]` | Speaks Nominatim's API | 🌍 |
| `time.sleep(1.0)` | Honours Nominatim's limit of one request per second | 🌍 (your API's limit will differ) |
| `logger.info(... policyholder_id, status)` | Logs IDs and statuses only, never addresses | 🔧 rule |
| `StructType([... StringType() ...])` | Output columns and types, matching the target DLO | 🔧 pattern, 🌍 fields |
| `client.write_to_dlo(..., WriteMode.OVERWRITE)` | Writes the result. Overwrite replaces it on each run | 🔧 |

## Step 2: Run the script locally

🔧 **Technical:** the same for any Code Extension.

Enter the environment ([Setup, Part B](../../../docs/01-setup.md#part-b-every-new-terminal)), then run from the **package folder**. That's where the SDK looks for `external_callout_config.json`.

macOS:

```bash
cd byoc && source ./env.sh
cd use-cases/address-geolocation-callout

sf data-code-extension script run \
  --entrypoint ./payload/entrypoint.py \
  --config-file ./payload/config.json \
  --target-org byoc-org
```

Windows:

```powershell
cd byoc; . .\env.ps1
cd use-cases\address-geolocation-callout

sf data-code-extension script run --entrypoint .\payload\entrypoint.py --config-file .\payload\config.json --target-org byoc-org
```

It takes about 15 seconds longer than use case 1, because of the one-second pause between the 12 callouts.

Expected output:

```
INFO:...:[geo] read 12 policyholders from Policyholders__dll
INFO:...:[geo] row 1/12 PH-10001 -> OK
...
INFO:...:[geo] row 12/12 PH-10012 -> OK
INFO:...:[geo] status breakdown: {'OK': 12}
+-----------------+--------------------+-----------+------------+--------------------+----------------+
|policyholderid__c|      fulladdress__c|latitude__c|longitude__c|   matchedaddress__c|geocodestatus__c|
+-----------------+--------------------+-----------+------------+--------------------+----------------+
|         PH-10001|1932 Wynnton Rd, ...| 32.4680084| -84.9642553|Aflac Tower, 1932...|              OK|
|         PH-10002|350 Fifth Avenue,...| 40.9161016| -73.8071811|350, 5th Avenue, ...|              OK|
...
|         PH-10011|    Atlanta, GA, USA| 33.7544657| -84.3898151|Atlanta, Fulton C...|              OK|
|         PH-10012|500 S Buena Vista...| 34.1551262|-118.3265025|500, South Buena ...|              OK|
+-----------------+--------------------+-----------+------------+--------------------+----------------+
Data Code Extension run completed successfully!
```

You should see **12 rows, all `OK`**. Nominatim updates its data, so the exact coordinates and matched addresses can change slightly over time. `PH-10011` has only a city, so it gets the city centre.

> If the org's `geo_nominatim` Named Credential doesn't exist yet, you'll also see `WARNING … Connect API URL resolution failed for geo_nominatim … Falling back to 'target_url'`. That's expected before [step 4, Step 2](04-set-up-the-callout.md#step-2-create-the-named-credential-in-the-org). The run still uses `target_url` and works.

## What a local run does with the callout

🔧 **Technical:** the same for any Code Extension.

- **The URL** comes from the org's Named Credential if it exists. Otherwise it's `target_url` from the local file.
- **The auth** always comes from the local file (`auth_type`, `custom_headers`). The org's External Credential is used **only** in the deployed run.
- **The calls are real.** Your laptop calls Nominatim directly. Mind the API's limits, because every local run makes 11 or 12 calls.
- **Nothing is written** to `Policyholder_Geocoded__dll`, as in any local run. The local writer checks the columns exist, then prints.
- **Column names are lowercase locally only.** The local reader lowercases them (`policyholderid__c`); the Data 360 runtime keeps the DLO's case (`PolicyholderId__c`). The script lowercases them itself right after `read_dlo`, so it behaves the same in both places. Don't remove that line.
- **Types aren't checked** against the target DLO. That's why the original kit's Number-into-Text mistake passed locally (see below).

## Lessons from the original kit

🔧 **Technical:** the same for any Code Extension.

This use case started from a demo kit. Here's what we changed and why:

| What | Original | Fixed | Why it matters |
|---|---|---|---|
| Latitude and longitude types | `DoubleType()` written into **Text** fields | `StringType()`, matching the DLO | Locally this passes, because types aren't checked. Deployed, it fails with `CANNOT_SAFELY_CAST`. Code and DLO types must match |
| What the script logs | Every address, callout URL and coordinate, plus raw API bodies on errors | Policyholder IDs, statuses and HTTP codes only | Logs land in `DataCustomCodeLogs__dll`, which governance doesn't cover. Addresses are personal data |
| Spark session | `SparkSession.builder.getOrCreate()` | `df.sparkSession` from the DataFrame you read | Reuses the session the SDK created, as in use case 1. Don't build your own |
| Lowercasing columns | `df.toDF(*[c.lower() ...])` | **Kept** | Needed in the deployed run. Locally the SDK returns lowercase names, so the line looks redundant, but the Data 360 runtime keeps the DLO's case. An earlier version of this lab removed it, and the deployed run then failed with `PySparkValueError: policyholderid__c` |
| Status for HTTP errors | `CALLOUT_ERR_HTTP_<code>` | `HTTP_<code>` | Matches the status list in the kit's own README |
| `external_callout_config.json` location | Copied into `payload/` | In the package folder, as `.example.json` plus a git-ignored real file | The SDK finds it there, and the official docs place it in the parent of `payload/`. It's never zipped either way |
| The kit's `deployment.zip` | Contained `__pycache__/entrypoint.cpython-311.pyc` | Not committed (`*.zip` is git-ignored) | Compiled bytecode doesn't belong in a deployment |

The geocoding logic and statuses are otherwise the same.

## Known challenges

🔧 **Technical:** the same for any Code Extension.

> **You may face:** `CredentialError: Could not find 'external_callout_config.json'`. The SDK didn't find the file. Run the command **from the package folder** (`use-cases/address-geolocation-callout/`), check the file name is exact (not `.example.json`), or set `DATACUSTOMCODE_EXTERNAL_CALLOUT_CONFIG` to its absolute path.
>
> **You may face:** `CredentialError: … has no auth_type` or `Could not resolve a URL for 'callout:geo_nominatim'`. The key in the file doesn't match `callout:geo_nominatim`, `auth_type` is missing, or there's no `target_url` and no Named Credential in the org. Compare the file with `external_callout_config.example.json`.
>
> **You may face:** every row ends `CALLOUT_EXCEPTION`. The callout raised before a response came back: no network, a proxy or VPN blocking `nominatim.openstreetmap.org`, or a config error. Check that `curl -I https://nominatim.openstreetmap.org` works from your laptop.
>
> **You may face:** rows end `HTTP_403` or `HTTP_429`. Nominatim refused the requests: the `User-Agent` header is missing or generic, or there were too many calls. Keep the descriptive `User-Agent` and the one-second pause, and wait a few minutes before retrying. Don't loop local runs.
>
> **You may face:** `Python worker failed to connect back`, or a long Java stack trace ending in `PythonRunner`. Spark started its workers with a different Python. Run `source ./env.sh` / `. .\env.ps1` in this terminal: it sets `PYSPARK_PYTHON` to the venv's Python.
>
> **You may face:** `table "Policyholders__dll" does not exist` or `table "Policyholder_Geocoded__dll" does not exist`. The DLO isn't in the `default` data space, or you're in another org. See [step 3](03-prepare-data.md#check-before-you-continue).

The use case 1 [local run challenges](../../patient-xml-transform/docs/04-run-locally.md#known-challenges) (Java, Python version, flags) apply here too.

---

[← 4. Set up the callout](04-set-up-the-callout.md) · Next: [6. Package and deploy →](06-package-and-deploy.md)
