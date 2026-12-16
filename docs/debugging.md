# Debugging: find out why a deployed run failed

[← README](../README.md) · [Troubleshooting →](troubleshooting.md)

🔧 **Technical:** the same for every use case.

When a deployed run fails, the UI only tells you **that** it failed: *"This data transform couldn't run because some of the objects failed"*, or **Run History → Failure**. The reason, the Python traceback, is in the **logs**. This page shows where they are, how to read them, and the differences between local and deployed runs that cause most failures.

---

## Where the logs are

Everything a deployed Code Extension prints lands in a Data Lake Object called **`DataCustomCodeLogs__dll`**, in the **`default`** data space: your own `logger` and `print` output, the runtime's messages, and the full traceback of any error. Each output line is one row:

| Field | What it holds |
|---|---|
| `DataCustomCodeName__c` | The Code Extension's name: the `--name` you deployed with |
| `ProcessDefinitionName__c` | The data transform's name (or the search index's, for a chunking function). For CLI deploys of a script, usually the same as above |
| `ExecutionId__c` | One value per run, so you can separate runs |
| `Timestamp__c` | When the line was written |
| `Message__c` | The line itself |

Logs usually appear a few minutes after the run, but allow **up to about 10 minutes**. Data 360 keeps them for 2 years. For the full field list, ready-to-run queries and Run History, see [monitoring.md](monitoring.md). Data governance policies don't cover this DLO: anyone who can query it reads everything your code printed. That's why the lab's scripts log IDs, counts and statuses only.

Official references: [Query logs in Query Editor](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/query-logs-queryeditor.html) · [Query logs with the CLI](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/query-logs-cli.html).

## Option 1: the helper script (quickest)

From the repository root. It runs the query, keeps only the **latest run**, and hides the filler lines:

macOS:

```bash
./logs.sh geolocation_callout_demo byoc-org             # latest run, every line
./logs.sh geolocation_callout_demo byoc-org --errors    # only error lines
./logs.sh geolocation_callout_demo byoc-org --all-runs  # every run, grouped
```

Windows:

```powershell
.\logs.ps1 -Name geolocation_callout_demo -OrgAlias byoc-org
.\logs.ps1 -Name geolocation_callout_demo -OrgAlias byoc-org -ErrorsOnly
.\logs.ps1 -Name geolocation_callout_demo -OrgAlias byoc-org -AllRuns
```

Replace `geolocation_callout_demo` with your Code Extension's name: `Patient_Data_Transformer` for use case 1, or `ACME_FAQ_Chunking` for use case 3. The script is read-only. We tested `logs.sh` on macOS. `logs.ps1` does the same in PowerShell, but we haven't run it on Windows.

## Option 2: Query Editor (in the browser)

Open **Data 360 → Query Editor**, choose the **`default`** data space, and run:

```sql
SELECT "Timestamp__c", "ExecutionId__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'geolocation_callout_demo'
ORDER BY "Timestamp__c" DESC
LIMIT 200;
```

Useful variations. We tested all three through the Query API. Some official pages show `TIMESTAMPADD(…)` for the time filter, but the Query API rejects it, so use `INTERVAL`:

```sql
-- Only the last hour
... WHERE "DataCustomCodeName__c" = 'geolocation_callout_demo'
      AND "Timestamp__c" >= CURRENT_TIMESTAMP - INTERVAL '1' HOUR ...

-- Only one run: copy an ExecutionId__c value from the first query
... WHERE "ExecutionId__c" = '<execution id>' ORDER BY "Timestamp__c" ASC ...

-- Just the line that names the error
... WHERE "DataCustomCodeName__c" = 'geolocation_callout_demo'
      AND "Message__c" LIKE 'Failed to startup%' ...
```

## Option 3: the CLI, without the script

The same query through the Data 360 Query API. Put the SQL in a JSON file, then post it:

macOS:

```bash
cat > /tmp/logs.json <<'EOF'
{"sql": "SELECT \"Timestamp__c\", \"Message__c\" FROM \"DataCustomCodeLogs__dll\" WHERE \"DataCustomCodeName__c\" = 'geolocation_callout_demo' ORDER BY \"Timestamp__c\" DESC LIMIT 200"}
EOF
sf api request rest "/services/data/v63.0/ssot/query-sql?dataspace=default" --method POST --body @/tmp/logs.json --target-org byoc-org
```

Windows:

```powershell
@{ sql = 'SELECT "Timestamp__c", "Message__c" FROM "DataCustomCodeLogs__dll" WHERE "DataCustomCodeName__c" = ''geolocation_callout_demo'' ORDER BY "Timestamp__c" DESC LIMIT 200' } | ConvertTo-Json -Compress | Set-Content logs.json -Encoding ascii
sf api request rest "/services/data/v63.0/ssot/query-sql?dataspace=default" --method POST --body "@logs.json" --target-org byoc-org
```

The answer is JSON: `metadata` lists the columns, and `data` holds one array per log line.

---

## How to read the logs

A failed run looks like this. This is real output from use case 2, shortened:

```
12:50:54  Running code package version 1.0.0                                  ← run started (harmless)
12:50:55  … DEBUG … SDK config file not found at /mnt/customer-code/…         ← always there (harmless)
12:56:49  INFO:__main__:[geo] read 12 policyholders from Policyholders__dll   ← your own log line: reading worked
12:56:50  Failed to startup: policyholderid__c                                ← THE ERROR, in one line
12:56:57  Traceback (most recent call last):
12:57:04  File "entrypoint.py", line 135, in main                             ← WHERE: your file and line
12:57:05  policyholder_id = row["policyholderid__c"]                          ← the failing statement
12:57:08  PySparkValueError: policyholderid__c                                ← the exception type
```

1. **Find `Failed to startup:`.** It summarizes the error in one line.
2. **Find `File "entrypoint.py", line N`.** That's the line of your code that failed. The lines above it are the runtime, and the lines below it are PySpark.
3. **Look at your own log lines before the error** (`[geo] …`). They show how far the run got.
4. **Ignore the filler.** A traceback is split over many rows, and some hold only `^`, `~`, `.` or `:`. The helper script hides them.

## Local passes, deployed fails: the usual causes

The local run (`script run`) isn't the same as Data 360. These differences cause most "works on my laptop" failures:

| Difference | Local run | Deployed run | Symptom when it bites | Fix |
|---|---|---|---|---|
| **Column name case** | Columns come back lowercase (`policyholderid__c`) | Columns keep the DLO's case (`PolicyholderId__c`) | `Failed to startup: <column>`, `PySparkValueError: <column>` at `row["…"]` | Right after `read_dlo`: `df = df.toDF(*[c.lower() for c in df.columns])` |
| **Field types** | Only checks that the columns **exist** | Must match the DLO's types exactly | `INCOMPATIBLE_DATA_FOR_TABLE.CANNOT_SAFELY_CAST` | Make code types and DLO field types agree |
| **Writing** | Prints the result; nothing is written | Writes the target DLO | — | Always validate in Data Explorer after a deployed run |
| **Callout auth** | From your local `external_callout_config.json` | From the org's External Credential, as the Platform Integration User | Every row `CALLOUT_EXCEPTION` only when deployed | Check the Named Credential, principal and permission set ([use case 2, step 4](../use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md)) |
| **Rows read** | At most 1,000 by default | All rows | Wrong counts | Don't rely on the local count for big DLOs |
| **Objects in the org** | Reads your org's DLOs | Reads the DLOs named in `config.json` | `table … does not exist` | Rerun `scan`; check both DLOs are in the `default` data space |

## Other places to look

For watching runs that go well, and what they consume, see [monitoring.md](monitoring.md).

- **Run History:** in **Data Cloud Setup → Developer Tools → Code Extension → (your extension) → Run History**, each run shows its status, rows read and rows written. Click **Submitted Date** for a summary. You'll see *that* a run failed, but not *why*.
- **Deployment status:** the same page's **Details** tab. If the status is **Error** with *Error Code 1004*, the code was never uploaded, so there are no run logs. See the `UploadFailed … SignatureDoesNotMatch` entry in [troubleshooting](troubleshooting.md).
- **The data transform:** **Data Transforms → (transform)** shows **Last Run Status**. Its error message is usually *"Couldn't retrieve the last run error message"*, which is why you need the logs.

---

[← README](../README.md) · [Troubleshooting →](troubleshooting.md)
