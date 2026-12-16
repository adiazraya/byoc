# 6. Package, deploy, run and monitor

**Use case 2: Address geolocation (external callout)** · [All use cases](../../../README.md#part-2-use-cases)

[← 5. Run locally](05-run-locally.md) · Next: [Troubleshooting →](../../../docs/troubleshooting.md)

> **Labels:** 🔧 **Technical** = the same for any Code Extension. 🌍 **Use case** = specific to the geolocation example. See [step 3](03-prepare-data.md) for the full legend.

The packaging and deploy steps are the **same as in use case 1**, so this page is short. For each step it gives the commands and what's different here. Use case 1's [step 5](../../patient-xml-transform/docs/05-package-and-deploy.md) has the full explanation of every flag, error and screen.

**Before you deploy:** the org part of [step 4](04-set-up-the-callout.md#step-2-create-the-named-credential-in-the-org) is done: the Named Credential, the External Credential with its principal, and the permission set assigned to the Platform Integration User. Without it the code deploys fine, but every row fails at run time.

Run everything from the package folder, with the environment active:

```bash
cd byoc && source ./env.sh && cd use-cases/address-geolocation-callout          # macOS
```
```powershell
cd byoc; . .\env.ps1; cd use-cases\address-geolocation-callout                   # Windows
```

## Step 1: Scan

🔧 **Technical:** the same for any Code Extension.

```bash
sf data-code-extension script scan --entrypoint ./payload/entrypoint.py
```

Expected `payload/config.json`:

```json
{
  "sdkVersion": "7.0.0",
  "entryPoint": "entrypoint.py",
  "dataspace": "default",
  "permissions": {
    "read":  { "dlo": ["Policyholders__dll"] },
    "write": { "dlo": ["Policyholder_Geocoded__dll"] }
  }
}
```

Named Credentials **aren't listed** in `config.json`. Access to the API is controlled in the org, by the permission set on the Platform Integration User. `requirements.txt` stays empty: `json`, `time`, `urllib` and `logging` are part of Python, and the SDK and PySpark come with the runtime.

**Check after every scan:** `requirements.txt` must still contain only its comment line. If scan added `salesforce-data-customcode` or `pyspark`, delete those lines: the runtime provides both. See the `DependencyBuildFileMissing` entry in Step 2.

## Step 2: Zip (optional)

🔧 **Technical:** the same for any Code Extension.

```bash
sf data-code-extension script zip --package-dir ./payload
tar -tf deployment.zip
```

The archive must list **exactly two files**: `config.json` and `entrypoint.py`. `external_callout_config.json` is never included, even if you put it inside `payload/`. If you see `__pycache__/…`, delete `payload/__pycache__` and zip again.

> **You may face:** `zip` (or `deploy`) stops with `Error (DependencyBuildFileMissing): Cannot build the dependency archive: required file 'build_native_dependencies.sh' was not found`. `requirements.txt` isn't empty any more: `scan` added `salesforce-data-customcode`. This happens with **pipreqs 0.6.0 or later and a plugin older than 2.0.1**: the new pipreqs reports the SDK by its package name, and older plugins don't filter it out. The SDK comes with the Data 360 runtime, so it must not be listed. To fix it:
>
> 1. Delete the `salesforce-data-customcode` line (and any `pyspark` line) from `requirements.txt`, leaving only the comment line. Or, if you cloned the repo, run `git checkout -- requirements.txt` in the package folder.
> 2. Stop it from coming back. Either upgrade the plugin (`sf plugins install @salesforce/plugin-data-code-extension`, 2.0.1 or later), or reinstall the lab tools from the repository root with `uv pip install -r requirements-dev.txt`, which pins pipreqs below 0.6.
> 3. Run `scan` and `zip` again. Zip must print `Skipping dependency archive: requirements.txt is missing or empty`.

## Step 3: Deploy

🔧 **Technical:** the same for any Code Extension. 🌍 The name and description are yours to choose.

macOS:

```bash
sf data-code-extension script deploy \
  --name geolocation_callout_demo \
  --package-version 1.0.0 \
  --description "Geocode policyholder addresses to lat/lon via Nominatim Named Credential" \
  --package-dir ./payload \
  --target-org byoc-org \
  --cpu-size Standard_L
```

Windows:

```powershell
sf data-code-extension script deploy --name geolocation_callout_demo --package-version 1.0.0 --description "Geocode policyholder addresses to lat/lon via Nominatim Named Credential" --package-dir .\payload --target-org byoc-org --cpu-size Standard_L
```

As in use case 1, deploy also creates the **batch data transform** with the same name. `Standard_L` is enough: most of the run time is waiting for the API, not computing. Larger sizes cost more credits and won't make this faster.

![The geolocation_callout_demo Code Extension: Deployment Status Deployed, Code Type Script](images/06-code-extension-details.png)

Our screenshot was taken with the default size (**Standard - 2X-Large**). With `Standard_L` it shows **Standard - Large**. We blurred the user name in the image.

The deploy errors are the same as in use case 1: `DeploymentExists`, `CdpCustomCodeDeployment` not enabled, and so on. See its [deploy section](../../patient-xml-transform/docs/05-package-and-deploy.md#step-3-deploy).

## Step 4: Run it

🔧 **Technical:** the same for any Code Extension.

In **Data Transforms**, open `geolocation_callout_demo` and click **Run Now**.

![The Run Now dialog of the geolocation_callout_demo transform, showing source Policyholders__dll and target Policyholder_Geocoded__dll](images/06-run-now.png)

The transform's details show **Code Extension Source Objects** `Policyholders__dll` and **Code Extension Target Objects** `Policyholder_Geocoded__dll`, taken from `config.json`. Our screenshot has **Run with all data** ticked. The script reads the whole source and overwrites the target, so either option gives the same result. The run takes a few minutes: startup, plus 12 callouts at one per second.

Monitor it as in use case 1, under **Data Cloud Setup → Developer Tools → Code Extension → geolocation_callout_demo → Run History**.

## Step 5: Validate the results

🌍 **Use case:** specific to the geolocation example. Replace it in your own.

Run [`queries/validate-results.sql`](../queries/validate-results.sql) in **Query Editor** (data space `default`). It returns counts and statuses, not addresses.

| Query | Expected |
|---|---|
| Rows in `Policyholder_Geocoded__dll` | **12** |
| Rows by `GeocodeStatus__c` | **OK = 12** |
| Rows with `OK` but no latitude | **0** |

Or look at the rows in **Data Explorer** → data space `default` → **Data Lake Object** → `Policyholder_Geocoded`:

![Data Explorer showing Policyholder_Geocoded: one row per policyholder with full address, OK status, latitude, longitude and matched address](images/06-output.png)

**If every row shows `CALLOUT_EXCEPTION`** while the local run gave `OK`, the code is fine and the problem is the **org callout setup**. Read the next step.

## Step 6: Read the logs

🔧 **Technical:** the same for any Code Extension.

The script logs one line per row: `[geo] row 3/12 PH-10003 -> OK`. When a row fails, it adds one warning line with the policyholder ID and the reason (the HTTP code, or the exception type). It never logs addresses. In **Query Editor**:

```sql
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'geolocation_callout_demo'
ORDER BY "Timestamp__c" DESC
LIMIT 100;
```

**Shortcut:** from the repository root, `./logs.sh <name> byoc-org` (macOS) or `.\logs.ps1 -Name <name> -OrgAlias byoc-org` (Windows) shows the latest run's log without the filler lines. Add `--errors` / `-ErrorsOnly` to see only errors. More options, and how to read a traceback, are in [debugging.md](../../../docs/debugging.md).

**Ready-made queries:** this use case's [`queries/logs.sql`](../queries/logs.sql) has the log queries set to its package name. For Run History, all the log fields and consumption, see [monitoring.md](../../../docs/monitoring.md).

## Errors you may hit in the deployed run

🔧 **Technical:** the same for any Code Extension with a callout.

> **You may face:** Run Status **Failure**, *"This data transform couldn't run because some of the objects failed"*, and in the logs `read 12 policyholders` followed by `Failed to startup: policyholderid__c` and `PySparkValueError: policyholderid__c` at `row["policyholderid__c"]`. The local run passed because locally the column names come back lowercase; in Data 360 they keep the DLO's case (`PolicyholderId__c`). Make sure `entrypoint.py` has `df = df.toDF(*[c.lower() for c in df.columns])` right after `client.read_dlo(...)`, then **redeploy**. The name is taken, so delete the data transform and then the Code Extension first, or deploy as `geolocation_callout_demo_v2`.
>
> **You may face:** every row is `CALLOUT_EXCEPTION`, and the logs show `callout raised NamedCredentialCallError`, or an exception about the Named Credential or permissions. The deployed run can't use `geo_nominatim`. Production runs fail when **the Named Credential is missing or not enabled for callouts**, **the External Credential has no principal**, or **the Platform Integration User can't access the principal**. Check, in order: the Named Credential's **Name** is exactly `geo_nominatim`, with **Enabled for Callouts** on; the External Credential has a principal; the permission set has that principal under **External Credential Principal Access** and **User External Credentials** access; and the permission set is assigned to the Platform Integration User. Rerun the Apex snippet from [step 4, 2d](04-set-up-the-callout.md#2d-assign-the-permission-set-to-the-platform-integration-user) and read the debug log. Then run the transform again. You don't need to redeploy.
>
> **You may face:** rows are `HTTP_403` or `HTTP_429` in the deployed run but `OK` locally. Nominatim refused the requests. Its public endpoint enforces a usage policy (a descriptive `User-Agent`, at most one request per second) and can block shared or busy addresses. The script sends the `User-Agent` and waits one second between calls. If it still happens, wait and run again later. For anything beyond a demo, use a geocoding service with a key and a service agreement. The public endpoint is meant for light use only.
>
> **You may face:** `CANNOT_SAFELY_CAST … 'latitude__c'`. The target fields and the code disagree on the type, for example Latitude created as **Number** while the script writes text. See the warning in [step 3, Step 2](03-prepare-data.md#step-2-create-the-target-dlo).

## Cleanup

🔧 **Technical:** the same for any Code Extension.

1. Delete the data transform `geolocation_callout_demo`, then the Code Extension of the same name, as in use case 1's [cleanup](../../patient-xml-transform/docs/05-package-and-deploy.md#cleanup).
2. Optionally, delete the two DLOs and the data stream.
3. Optionally, remove the callout setup: unassign and delete the permission set `Geo_Nominatim_Callout`, then delete the Named Credential `geo_nominatim` and the External Credential `Nominatim_Geocoder`.

---

[← 5. Run locally](05-run-locally.md) · Next: [Troubleshooting →](../../../docs/troubleshooting.md)
