# Monitoring: Run History, logs and consumption

[← README](../README.md) · [Debugging →](debugging.md) · [Troubleshooting →](troubleshooting.md)

🔧 **Technical:** the same for every use case.

Once a Code Extension is deployed, you watch it in three places. Start at the top and go down only when you need more detail:

| Layer | Where | Answers |
|---|---|---|
| [1. Run History](#1-run-history-ui) | The Code Extension's page in Data Cloud Setup | Did it run? Did it succeed? How many rows did it read and write? |
| [2. The logs DLO](#2-the-logs-dlo-sql) | SQL on `DataCustomCodeLogs__dll` | What happened inside the run, line by line? Why did it fail? |
| [3. Consumption](#3-consumption) | Digital Wallet | What did it cost in compute units? |

When a run **fails**, [debugging.md](debugging.md) shows how to read the logs and lists the usual local-versus-deployed causes. This page covers watching the runs that go well, too.

---

## 1. Run History (UI)

🔧 **Technical:** the same for every use case.

1. Go to **Data Cloud Setup → Developer Tools → Code Extension**.
2. Click your Code Extension, for example `Patient_Data_Transformer`, `geolocation_callout_demo` or `ACME_FAQ_Chunking`.
3. On the **Details** tab, check the deployment itself: **Deployment Name**, **Deployment API Name**, **Deployed On**, **Compute Size**, **Deployed By**, **Deployment Status** (it must be **Deployed**) and **Code Type** (**Script** or **Function**).
4. On the **Run History** tab, check the runs. Each row shows **Submitted Date**, **Called By**, **Run Status** (**Running**, **Success** or **Failure**), **Rows Read** and **Rows Written**.
5. Click a **Submitted Date** to open the **Run Summary**, with details such as the runtime, when it completed (**Completed On**) and where it was deployed (**Deployed To**).

You need the **Data Cloud Architect** permission set to see these pages.

> 💡 **Success with 0 rows written** usually means a logic or schema problem, not a platform one. The run finished, but your code wrote nothing: for example, a filter matched no rows, or every row was skipped. Compare **Rows Read** with what you expected, then look at your own log lines in the logs DLO (layer 2). For the lab's use cases, the expected counts are in each use case's validation step.

Official reference: [Monitor Deployments and Execution History](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/view-deployment-details.html).

## 2. The logs DLO (SQL)

🔧 **Technical:** the same for every use case.

Every deployed Code Extension writes its log lines to one org-wide Data Lake Object: **`DataCustomCodeLogs__dll`**. It lives in the **`default`** data space, whichever data space the Code Extension itself runs in. It holds your own `logger` / `print` output, the runtime's messages and full tracebacks, one row per line.

| Field | What it holds |
|---|---|
| `EventId__c` | Primary key: one value per log line |
| `Timestamp__c` | When the line was written |
| `Message__c` | The log line itself |
| `CorrelationId__c` | Links your lines to Data 360's internal logs. One run can have several |
| `ExecutionId__c` | One value per run. Use it to read a whole run |
| `DataCustomCodeName__c` | The Code Extension **package** name: the `--name` you deployed with |
| `ProcessDefinitionName__c` | The **batch data transform** or **search index** that ran the package |
| `UsedInFeature__c` | The feature that ran it, for example a batch data transform or a search index |
| `OrgId__c` | The org's ID |

Two limits to know:
- **Latency:** lines usually appear within a few minutes of the run, but allow **up to about 10 minutes**. An empty result right after a run doesn't mean nothing was logged.
- **Length:** a message longer than **31,072 characters** is truncated. That's the figure Salesforce's guide gives. Very long tracebacks or payloads get cut.

Anyone who can query this DLO can read it, so be careful what your code logs: see [What to log](#what-to-log).

### In Query Editor

1. In Data 360, open **Query Editor**.
2. Select a workspace, or create one.
3. In the left pane, click **Data Lake Objects**, then search for **DataCustomCodeLogs** and select it.
4. Write or paste a query, then click **Run Query**. Click **Save** to keep it for next time.

Ready-to-run queries, with double-quoted identifiers as Query Editor expects:

| Folder | What's in it |
|---|---|
| [`queries/monitoring/`](../queries/monitoring/) | Generic queries: by transform, by package, by run, the last 60 minutes, plus experimental ones (errors, a runs summary, feature values). Replace the placeholder named in each file's first line |
| `use-cases/<use case>/queries/logs.sql` | The same filters, already set to that use case's package name: [use case 1](../use-cases/patient-xml-transform/queries/logs.sql), [use case 2](../use-cases/address-geolocation-callout/queries/logs.sql), [use case 3](../use-cases/faq-chunking-function/queries/logs.sql) |

Official reference: [Query Code Extension Logs by Using Query Editor](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/query-logs-queryeditor.html).

### From the CLI

Salesforce's guide uses `sf data query`. Note that it takes **SOQL-style** names, **without** the double quotes that Query Editor uses. Replace `geolocation_callout_demo` with your package name.

macOS:

```bash
sf data query --target-org byoc-org \
  --query "SELECT Timestamp__c, ExecutionId__c, Message__c FROM DataCustomCodeLogs__dll WHERE DataCustomCodeName__c = 'geolocation_callout_demo' ORDER BY Timestamp__c DESC LIMIT 100"
```

Windows (PowerShell; the same quoting works, put it on one line or end lines with a backtick):

```powershell
sf data query --target-org byoc-org --query "SELECT Timestamp__c, ExecutionId__c, Message__c FROM DataCustomCodeLogs__dll WHERE DataCustomCodeName__c = 'geolocation_callout_demo' ORDER BY Timestamp__c DESC LIMIT 100"
```

**Stack traces read better as CSV**, because a CSV file keeps multi-line messages together. Add `--result-format csv` and save the output to a file:

```bash
sf data query --target-org byoc-org --result-format csv \
  --query "SELECT Timestamp__c, ExecutionId__c, Message__c FROM DataCustomCodeLogs__dll WHERE DataCustomCodeName__c = 'geolocation_callout_demo' ORDER BY Timestamp__c DESC LIMIT 1000" \
  > custom_code_logs.csv
```

```powershell
sf data query --target-org byoc-org --result-format csv --query "SELECT Timestamp__c, ExecutionId__c, Message__c FROM DataCustomCodeLogs__dll WHERE DataCustomCodeName__c = 'geolocation_callout_demo' ORDER BY Timestamp__c DESC LIMIT 1000" | Out-File -Encoding utf8 custom_code_logs.csv
```

On Windows, use `Out-File -Encoding utf8` rather than `>`. In Windows PowerShell 5.1, `>` writes UTF-16, which many CSV tools misread. `custom_code_logs.csv` is git-ignored in this repo. Treat it like any export of log data.

> We haven't run `sf data query` against the logs DLO in this lab yet. The lab has used the Data 360 Query API instead, and that path is tested: the [`logs.sh` / `logs.ps1` helper](debugging.md#option-1-the-helper-script-quickest) and the commands in [debugging.md, Option 3](debugging.md#option-3-the-cli-without-the-script).

Official reference: [Query Code Extension Logs by Using the CLI](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/query-logs-cli.html).

### The helper script

To read the **latest run** quickly, without the filler lines of a traceback, run from the repository root:

```bash
./logs.sh geolocation_callout_demo byoc-org              # macOS
```
```powershell
.\logs.ps1 -Name geolocation_callout_demo -OrgAlias byoc-org   # Windows
```

All the options, and how to read the output, are in [debugging.md](debugging.md#option-1-the-helper-script-quickest).

## 3. Consumption

🔧 **Technical:** the same for every use case.

Code Extension shows up in your org's **Digital Wallet** as its own usage type, so you can see what your deployments consume separately from the rest of Data 360.

**Compute units (CU) = run time in hours × the CU rate of the compute size:**

| `--cpu-size` (plugin ≥ 2.0.0) | UI label | CU per hour |
|---|---|---|
| `Standard_L` | Standard - Large | 4 |
| `Standard_XL` | Standard - X-Large | 8 |
| `Standard_2XL` (default) | Standard - 2X-Large | 16 |
| `Standard_4XL` | Standard - 4X-Large | 32 |

- **Billed per second, with a 1-minute minimum.** For example, a 6-minute run on `Standard_L` uses 0.1 h × 4 = **0.4 CU**, and a 20-second run is billed as 1 minute.
- **Model and LLM callouts are metered separately**, under their own usage types, not inside the Code Extension compute units.
- **Chunking functions also bill for 1 hour of standby** after they finish (use case 3). A function used once can cost more than its run time suggests.

Pick the smallest size that does the job. All the lab's use cases run on `Standard_L`. The default, `Standard_2XL`, costs 4 times as much per hour.

> The billing rules above come from Salesforce's [Billing Considerations for Code Extension](https://help.salesforce.com/s/articleView?id=data.c360_a_billing_considerations_code_extension.htm&type=5). We couldn't open that article to re-check the per-second, 1-minute and standby rules for this lab, so confirm them there and against your contract. The CU rates match the **Compute Size** labels of the Code Extension deployment page.

## What to log

🔧 **Technical:** the same for every use case.

> The logs DLO **isn't covered by data governance policies**: anyone who can query it reads every line your code wrote. So log only:
> - **step names**, for example `read source`, `geocoding`, `writing target`;
> - **row counts**, for example `read 12 policyholders`, `wrote 12 rows`;
> - **IDs**, such as record or policyholder IDs, never names or addresses;
> - **status and HTTP codes**, for example `OK`, `NO_MATCH`, `HTTP_429`.
>
> **Never log record contents**: no names, addresses, document text, payloads, tokens or keys. Every use case in this lab follows this rule. Use case 2 logs `[geo] row 3/12 PH-10003 -> OK`, and use case 3 logs only how many fragments came in and how many chunks went out.

---

[← README](../README.md) · [Debugging →](debugging.md) · [Troubleshooting →](troubleshooting.md)
