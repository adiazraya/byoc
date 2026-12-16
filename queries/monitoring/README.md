# Monitoring queries

🔧 **Technical:** the same for every use case.

Ready-to-run SQL for the Code Extension logs DLO, **`DataCustomCodeLogs__dll`**. Open a file, replace the placeholder named in its first line, and run it in **Data 360 → Query Editor** (see [monitoring.md](../../docs/monitoring.md#2-the-logs-dlo-sql)).

| File | What it shows | Replace | Status |
|---|---|---|---|
| [01-logs-by-transform.sql](01-logs-by-transform.sql) | Latest 100 lines of one batch data transform or search index | `MyTransformName` | Official example |
| [02-logs-by-package.sql](02-logs-by-package.sql) | Latest 100 lines of one Code Extension package | `my_custom_code` | Official example |
| [03-logs-by-execution.sql](03-logs-by-execution.sql) | Every line of one run, oldest first | the zero UUID | Official example, sorted oldest first |
| [04-logs-last-60-minutes.sql](04-logs-last-60-minutes.sql) | Everything logged in the last hour, all extensions | – | Official example; `TIMESTAMPADD` was rejected by the Query API (see the file) |
| [05-find-errors.sql](05-find-errors.sql) | Latest 100 lines mentioning an error or exception | – | **EXPERIMENTAL**: not run yet |
| [06-runs-summary.sql](06-runs-summary.sql) | One row per run: first and last log time, number of lines | – | **EXPERIMENTAL**: not run yet |
| [07-distinct-features.sql](07-distinct-features.sql) | The `UsedInFeature__c` values in your org (run it first, then filter on one) | – | **EXPERIMENTAL**: not run yet |

Files 01–04 are the examples from Salesforce's guide [Query Code Extension Logs by Using Query Editor](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/query-logs-queryeditor.html). They're shortened to the columns you need most, and 03 sorts oldest first so a run reads in order. Files 05–07 are this lab's own variations. They stay marked **EXPERIMENTAL** until they've been run against a real org.

**Shortcuts:**
- **Per use case:** each use case has a `queries/logs.sql` with these filters already set to its package name: [use case 1](../../use-cases/patient-xml-transform/queries/logs.sql), [use case 2](../../use-cases/address-geolocation-callout/queries/logs.sql), [use case 3](../../use-cases/faq-chunking-function/queries/logs.sql).
- **From the terminal:** `./logs.sh <name> byoc-org` (macOS) or `.\logs.ps1 -Name <name> -OrgAlias byoc-org` (Windows) shows the latest run without the filler lines. See [debugging.md](../../docs/debugging.md#option-1-the-helper-script-quickest).

These files use double-quoted identifiers (`"Message__c"`), as Query Editor expects. The `sf data query` CLI command uses SOQL-style unquoted names instead. [monitoring.md](../../docs/monitoring.md#from-the-cli) shows that form.

Never put record contents in your logs: data governance policies don't cover this DLO. See [What to log](../../docs/monitoring.md#what-to-log).
