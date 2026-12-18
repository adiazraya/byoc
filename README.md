# Bring Your Own Code: Data 360 Code Extension hands-on lab

Run your own Python code **inside Data 360**: transform data between Data Lake Objects with a **script**, or control how documents are chunked for search and AI with a **function**.

This repository has two parts:

1. **General introduction (common to every use case).** What Code Extension is, how it works, and the one-time setup of your laptop and org. Everything shared lives at the **root** of the repository.
2. **Use cases.** Each use case is a complete, hands-on example with its own business problem, sample data, architecture, code and steps, in its own folder under [`use-cases/`](use-cases/). **Use case 1** transforms patient vaccination XML. **Use case 2** geocodes addresses through an external API. **Use case 3** is a **function** that chunks an FAQ document for a search index.

```
                    ┌──────────────────────────────────────────────┐
                    │  Part 1: General introduction (do it once)   │
                    │  What Code Extension is · setup · org login  │
                    │  repository root: docs/, env, verify, .venv  │
                    └──────────────────────┬───────────────────────┘
                                           │
               ┌───────────────────────────┼───────────────────────────┐
               ▼                           ▼                           ▼
   ┌───────────────────────┐   ┌───────────────────────┐   ┌───────────────────────┐
   │ Use case 1: Patient   │   │ Use case 2: Address   │   │ Use case 3: FAQ       │
   │ vaccination XML       │   │ geolocation (callout) │   │ chunking (function)   │
   │ script · data         │   │ script · data         │   │ function · search     │
   │ transform             │   │ transform + API       │   │ index                 │
   └───────────────────────┘   └───────────────────────┘   └───────────────────────┘
          use-cases/patient-…          use-cases/address-…          use-cases/faq-…
```

---

# Part 1: General introduction

This part applies to **every** use case. Read it first, and do the setup once.

## What is Code Extension?

Code Extension (also called *Bring Your Own Code*) lets you package Python 3.11 code and run it **inside Data 360**. You use it when the built-in features can't express your logic: parsing nested formats, custom cleansing, calling an external service, or chunking documents your own way. It comes in two **code types**:

| | **Script** (use cases 1 and 2) | **Function** (use case 3) |
|---|---|---|
| Runs as | A **batch data transform** you run on demand or schedule | Part of a **search index** pipeline, when it indexes content |
| Reads / writes | `client.read_dlo(...)` → your logic → `client.write_to_dlo(...)` | Receives a document's text fragments → returns its **chunks** |
| CLI | `sf data-code-extension script …` | `sf data-code-extension function …` |

Every **script** follows the same pattern, whatever the use case:

```
                 ┌──────────────────────────────────────────┐
  Source DLO ───▶│  payload/entrypoint.py                   │───▶ Target DLO
  client.read_dlo│  Python 3.11 + PySpark + YOUR logic       │     client.write_to_dlo
                 └──────────────────────────────────────────┘
                     config.json declares the data space and
                     which DLOs the script may read and write
```

You work with your code in two modes:

| Mode | Command | Where it runs | Result |
|---|---|---|---|
| **Develop locally** | `script run` (scripts) / `function run --test-with` (functions) | On your laptop. Scripts read **real data** from your org; functions read a local `test.json` | Printed on screen. Nothing is written in the org |
| **Run in Data 360** | `scan` → `zip` → `deploy`, then run the data transform or build the search index | Inside Data 360, on the compute size you choose | Target DLO written, or chunks indexed. Logs go to `DataCustomCodeLogs__dll` |

## The general workflow

These steps are the same for every use case. Only the data, the objects and the logic change.

```
 Once:          1. Set up your laptop  ──▶  2. Authorize your org
                                                     │
 Per use case:  3. Prepare the data
                4. Run locally
                5. Package and deploy, then run it in Data 360 and validate
                   (some use cases add a step: use case 2 sets up a callout,
                    use case 3 plugs the function into a search index)
```

| Step | Doc | What you do | Time |
|---|---|---|---|
| 1 | [docs/01-setup.md](docs/01-setup.md) | **Part A (once):** install Git, the CLI, the plugin, uv, Python 3.11 and Java 17 without touching your system defaults. **Part B (every new terminal):** one command to re-enter the environment | 20–30 min |
| 2 | [docs/02-authorize-org.md](docs/02-authorize-org.md) | Connect your Data 360 org to the CLI as `byoc-org` | 5 min |
| – | [docs/install-lab-package.md](docs/install-lab-package.md) | **Optional:** install the lab package and deploy its data kit. It creates the target DLOs of use cases 1 and 2, and use case 2's Named Credential, External Credential and permission set | 10 min |
| – | [docs/monitoring.md](docs/monitoring.md) | Watch deployed runs: Run History, the logs DLO with ready-to-run SQL in [`queries/monitoring/`](queries/monitoring/), and consumption in Digital Wallet | – |
| – | [docs/debugging.md](docs/debugging.md) | How to find out why a deployed run failed: the logs DLO, the `logs.sh` / `logs.ps1` helper, and local-vs-deployed differences | – |
| – | [docs/troubleshooting.md](docs/troubleshooting.md) | Every error we hit while building this lab, with the fix | – |

**One environment for every use case.** The Python venv lives at the repository root (`byoc/.venv`), and `env.sh` / `env.ps1` activate it for all use cases. You create it once in [setup Steps 6–7](docs/01-setup.md#step-6-clone-the-lab-and-create-the-python-311-environment).

**Opening a new terminal later?** Don't reinstall anything. From the repository root, run `source ./env.sh` (macOS) or `. .\env.ps1` (Windows), then `cd` into your use case. That's [Part B of the setup](docs/01-setup.md#part-b-every-new-terminal). Run `./verify.sh` (macOS) or `.\verify.ps1` (Windows) at any point to check your environment.

## Technical steps vs use-case steps

Inside the use-case docs, every section carries one of two labels:

- 🔧 **Technical:** how Code Extension works. It's identical in every use case: running locally, scan, zip, deploy, data transform or search index, logs.
- 🩺 / 🌍 / 📄 **Use case:** specific to that use case: its sample data, object names and fields, the logic in `entrypoint.py`, and the expected results. Each use case has its own icon (🩺 patient, 🌍 geolocation, 📄 FAQ chunking), so you can tell at a glance which example a section belongs to.

When you move from one use case to the next, the 🔧 parts stay the same and the use-case parts change.

## Before you start

- A Data 360 org (Developer, Enterprise, Performance or Unlimited edition) where you're an admin, with **Code Extension** enabled in Feature Manager and the **Data Cloud Architect** permission set. Details are in [docs/01-setup.md](docs/01-setup.md#org-prerequisites).
- macOS or Windows, with permission to install tools.
- No prior Code Extension knowledge.

---

# Part 2: Use cases

Each use case has its own business problem, sample data, architecture, folder and steps. Do [Part 1](#part-1-general-introduction) first, then pick a use case.

| # | Use case | Code type | What it does | Folder | Status |
|---|---|---|---|---|---|
| 1 | [Patient vaccination XML](#use-case-1-patient-vaccination-xml) | Script | Parses nested XML clinic batches into one clean row per patient, with derived fields | [`use-cases/patient-xml-transform/`](use-cases/patient-xml-transform/) | Available |
| 2 | [Address geolocation (external callout)](#use-case-2-address-geolocation-external-callout) | Script | Calls a geocoding API through a Named Credential to add latitude and longitude to each policyholder | [`use-cases/address-geolocation-callout/`](use-cases/address-geolocation-callout/) | Available |
| 3 | [FAQ chunking (function)](#use-case-3-faq-chunking-function) | **Function** | Splits an FAQ document into exactly one search-index chunk per FAQ | [`use-cases/faq-chunking-function/`](use-cases/faq-chunking-function/) | Available |

## Use case 1: Patient vaccination XML

> Based on an internal Salesforce demo kit. Its code and instructions have been corrected and expanded here into a lab that runs end to end on macOS and Windows.

### The business problem

A healthcare provider sends vaccination records as dense, nested XML. Each row in Data 360 is one **clinic batch** holding several patients, with names, dates of birth and vaccination histories buried in markup. In that shape you can't segment, filter or search the data. For example, you can't find "patients over 60 with no COVID vaccine", because age isn't a field and the vaccine list is inside a string.

### The solution

The script parses each XML blob, creates one row per `<Patient>` and derives clean fields: age, a standardized vaccine list, the most recent vaccination date and a COVID yes/no flag.

### Architecture of this use case

```
 Source DLO: Patients_Raw_XML__dll                Target DLO: Patients_Enriched__dll
 (4 rows: one XML clinic batch each)              (12 rows: one per patient)
 ┌──────────────────────────────────┐            ┌──────────────────────────────────────┐
 │ recordid__c  BATCH-NORTH-2024    │            │ patient_id__c  name__c  age__c        │
 │ rawxml__c    <ClinicBatch>       │            │ vaccines_received__c                  │
 │                <Patient>…        │            │ most_recent_vaccination_date__c       │
 │                <Patient>…        │            │ has_covid_vaccine__c                  │
 └────────────────┬─────────────────┘            └──────────────────▲───────────────────┘
                  │ client.read_dlo()                                │ client.write_to_dlo(OVERWRITE)
                  ▼                                                  │
        ┌────────────────────────────────────────────────────────────┴───┐
        │ use-cases/patient-xml-transform/payload/entrypoint.py           │
        │   parse XML → one dict per <Patient> → derive fields → Spark DF │
        └─────────────────────────────────────────────────────────────────┘
          Data in:   CSV file upload (data stream) → source DLO
          Runs as:   Code Extension "Patient_Data_Transformer" + batch data transform
```

Pattern: **one source DLO → one target DLO, one input row becomes many output rows** (flatten/explode).

### Steps

Do [Part 1](#part-1-general-introduction) first. This use case's docs live in its own folder, [`use-cases/patient-xml-transform/docs/`](use-cases/patient-xml-transform/docs/), and continue the numbering from step 3.

| Step | Doc | What you do | Type | Time |
|---|---|---|---|---|
| 3 | [03-prepare-data.md](use-cases/patient-xml-transform/docs/03-prepare-data.md) | Upload the sample CSV (data stream and source DLO), create the target DLO (by hand or [from the package](docs/install-lab-package.md)) and **attach it to the `default` data space** | 🩺 | 15 min |
| 4 | [04-run-locally.md](use-cases/patient-xml-transform/docs/04-run-locally.md) | Run the script on your laptop against the real data | 🔧 | 10 min |
| 5 | [05-package-and-deploy.md](use-cases/patient-xml-transform/docs/05-package-and-deploy.md) | Scan, zip, deploy, run the batch data transform, check results and logs | 🔧 (validation 🩺) | 20 min |
| 6 | [06-dmo-to-dmo.md](use-cases/patient-xml-transform/docs/06-dmo-to-dmo.md) | **Optional sub use case 1b:** the same transform from a **DMO to a DMO**, with every error we hit and how we solved it | 🔧 (data 🩺) | 30 min |

**Expected result:** 4 clinic batches in, 12 patient rows out, with the COVID flag at Yes = 5 and No = 7.

**Sub use case 1b, DMO → DMO:** step 6 runs the same parsing on the data model. It reads the custom DMO `Patients_Raw_XML__dlm`, and the data transform creates the output DMO `Patients_Enriched_DMO__dlm` from a `dataObjects` schema in `config.json`. It has its own package folder, [`use-cases/patient-xml-transform/dmo-to-dmo/`](use-cases/patient-xml-transform/dmo-to-dmo/). The page also covers the challenges: mixed DLO/DMO layers, writing `config.json` by hand, the missing date type, and `keyQualifierName cannot be null`.

### Data and safety

The sample data in `use-cases/patient-xml-transform/data/` is **fictional**: the names, dates of birth and vaccinations aren't real people. Even so, the lab follows the same rules you'd follow with real data. The script never prints record contents, and the validation queries return counts and IDs only. Code Extension logs land in the `DataCustomCodeLogs__dll` DLO, which **data governance policies don't cover**, so anything your code prints can be read by anyone with access to that DLO.

---

## Use case 2: Address geolocation (external callout)

> Based on an internal Salesforce demo kit. Its code and instructions have been corrected and expanded here. **New in this use case:** the script calls an API **outside Salesforce**, through a Named Credential.

### The business problem

Insurers geocode policyholder addresses to drive territory assignment, agent routing, catastrophe and risk modelling, and map views. The address arrives as text. Latitude and longitude don't exist anywhere in Data 360: they have to come from a third-party geocoding service.

### The solution

The script builds a one-line address for each policyholder, then calls **OpenStreetMap Nominatim** (free, no API key) through the Named Credential `geo_nominatim`. It parses the JSON answer into latitude and longitude, and records a status per row: `OK`, `NO_MATCH`, `SKIPPED_NO_ADDRESS`, `HTTP_<code>`, `BAD_RESPONSE` or `CALLOUT_EXCEPTION`. A bad row is recorded, not fatal.

### Architecture of this use case

```
 Source DLO: Policyholders__dll                    Target DLO: Policyholder_Geocoded__dll
 (12 rows: one per policyholder)                   (12 rows: same keys + coordinates)
 ┌──────────────────────────────────┐             ┌──────────────────────────────────────┐
 │ policyholderid__c  PH-10001      │             │ policyholderid__c  fulladdress__c     │
 │ street__c city__c state__c       │             │ latitude__c  longitude__c             │
 │ postalcode__c country__c         │             │ matchedaddress__c  geocodestatus__c   │
 └────────────────┬─────────────────┘             └──────────────────▲───────────────────┘
                  │ client.read_dlo()                                 │ client.write_to_dlo(OVERWRITE)
                  ▼                                                   │
        ┌─────────────────────────────────────────────────────────────┴──┐
        │ use-cases/address-geolocation-callout/payload/entrypoint.py     │
        │   build address → callout → parse JSON → status per row         │
        └───────────────────────────────┬─────────────────────────────────┘
                                        │ client.named_credential_request(
                                        │   "callout:geo_nominatim/search?q=…")   1 call/second
                                        ▼
        ┌─────────────────────────────────────────────────────────────────┐
        │ Named Credential geo_nominatim ─▶ External Credential + principal │
        │ (Setup; permission set on the Platform Integration User)        │
        └───────────────────────────────┬─────────────────────────────────┘
                                        ▼
                    https://nominatim.openstreetmap.org   (outside Salesforce)

          Local run:  URL from the org's Named Credential (or target_url),
                      auth from external_callout_config.json (never deployed)
          Runs as:    Code Extension "geolocation_callout_demo" + batch data transform
```

Pattern: **one source DLO → one target DLO, one row in → one row out, enriched by an external API**. New here: the Named Credential, its org setup, and the local callout config.

### Steps

Do [Part 1](#part-1-general-introduction) first. Doing [use case 1](#use-case-1-patient-vaccination-xml) first helps, because this use case's deploy page refers to it instead of repeating it. The docs live in [`use-cases/address-geolocation-callout/docs/`](use-cases/address-geolocation-callout/docs/). This use case has **one extra step** (04, the callout setup), so it runs from 03 to 06.

| Step | Doc | What you do | Type | Time |
|---|---|---|---|---|
| 3 | [03-prepare-data.md](use-cases/address-geolocation-callout/docs/03-prepare-data.md) | Upload the sample CSV (data stream and source DLO), create the target DLO (by hand or [from the package](docs/install-lab-package.md)) and **attach it to the `default` data space** | 🌍 | 15 min |
| 4 | [04-set-up-the-callout.md](use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md) | Local callout config, then the Named Credential, External Credential and permission set in the org (by hand or [from the package](docs/install-lab-package.md)), and the Platform Integration User assignment | 🔧 (names 🌍) | 20 min |
| 5 | [05-run-locally.md](use-cases/address-geolocation-callout/docs/05-run-locally.md) | Run the script on your laptop, with real calls to the geocoder | 🔧 | 10 min |
| 6 | [06-package-and-deploy.md](use-cases/address-geolocation-callout/docs/06-package-and-deploy.md) | Scan, zip, deploy, run the transform, check results and logs | 🔧 (validation 🌍) | 20 min |

**Expected result:** 12 policyholders in, 12 geocoded rows out, all with status `OK`.

### Data and safety

The policyholder names and IDs are fictional. The addresses are real, publicly known places, chosen so the geocoder returns a clean match. Addresses are still personal data in a real project, so the script logs **IDs and statuses only**, never addresses or coordinates. `external_callout_config.json` can hold API keys: it's git-ignored, and `zip`/`deploy` never package it. Commit only `external_callout_config.example.json`. Nominatim's public endpoint is for light use (one request per second, descriptive `User-Agent`). Use a commercial geocoder with a key for real volumes.

---

## Use case 3: FAQ chunking (function)

> Based on an internal Salesforce demo kit. **New in this use case:** it's a **function**, not a script. Data 360 calls it from a **search index** to decide how a document is chunked for search and AI retrieval.

### The business problem

Companies keep hundreds of FAQ documents: policy guides, claims procedures, compliance FAQs. When they ground an agent, each FAQ should be **one complete chunk**: one question and its full answer. The built-in chunking splits by size, so chunks break mid-sentence and mix unrelated FAQs. In the field this caused inconsistent agent answers, and slow agents that had to process oversized chunks.

### The solution

A chunking function rebuilds each document from its fragments, strips the footer, splits on `FAQ <number>.` markers and returns **one chunk per FAQ**. Each chunk's citations carry the FAQ number and question. The default index cut the sample policy into 5 broken chunks; the function produces **21**, one per FAQ.

### Architecture of this use case

```
  PDF (fictional Acme Corp travel & expense FAQ)
        │ upload
        ▼
  Agentforce Data Library ─▶ unstructured DLO/DMO for files (created for you)
        │
        ▼
  Search Index (Advanced Setup, Vector Search) ── chunking strategy for pdf: Code Extension
        │                                                         │
        │   SearchIndexChunkingV1Request (text fragments)         ▼
        └──────────────────────────────────────▶ ┌──────────────────────────────────────────┐
                                                  │ use-cases/faq-chunking-function/          │
                                                  │   payload/entrypoint.py: function(...)    │
                                                  │   join fragments → strip footer →         │
                                                  │   split on "FAQ nnn." → 1 chunk per FAQ   │
                                                  └───────────────────┬──────────────────────┘
        ┌───────────────────────────────────────────────────────────┘
        │   SearchIndexChunkingV1Response (21 chunks + citations)
        ▼
  Chunk DMO of the search index ─▶ embeddings ─▶ retriever ─▶ agents / Prompt Builder

          Local run:  function run --test-with payload/tests/test.json (no org needed)
          Runs as:    Code Extension "ACME_FAQ_Chunking" (Code Type: Function),
                      invoked by the search index, not by a data transform
```

Pattern: **one document in → many chunks out, inside the search index pipeline**. There are no source or target DLOs to create, and no data transform.

### Steps

Do [Part 1](#part-1-general-introduction) first. The docs live in [`use-cases/faq-chunking-function/docs/`](use-cases/faq-chunking-function/docs/).

| Step | Doc | What you do | Type | Time |
|---|---|---|---|---|
| 3 | [03-prepare-data.md](use-cases/faq-chunking-function/docs/03-prepare-data.md) | Upload the PDF to an Agentforce Data Library and look at the default chunks | 📄 | 15 min |
| 4 | [04-run-locally.md](use-cases/faq-chunking-function/docs/04-run-locally.md) | Run the function on your laptop against `test.json` | 🔧 | 5 min |
| 5 | [05-package-and-deploy.md](use-cases/faq-chunking-function/docs/05-package-and-deploy.md) | Scan, zip and deploy the function | 🔧 | 10 min |
| 6 | [06-use-in-search-index.md](use-cases/faq-chunking-function/docs/06-use-in-search-index.md) | Create a search index that uses the function, verify the chunks and logs | 🔧 (validation 📄) | 20 min |

**Expected result:** the default index gives 5 broken chunks; the Code Extension index gives **21 chunks, one per FAQ**.

### Data and safety

The PDF describes a **fictional company (Acme Corp)**, and all its content is made up for the demo. A chunking function sees the full **text** of your documents, so it logs counts only: how many fragments came in and how many chunks went out, never the text.

---

## Adding a new use case

Each new use case gets its own folder under `use-cases/`, with the same structure: sample data, `payload/entrypoint.py` and `config.json`, a `.datacustomcode_proj/sdk_config.json` marker (`"type": "script"` or `"type": "function"`), and its own `docs/` folder. Its docs **start at `03`**, because steps 1 and 2 are the shared Part 1. Use case 1 has `03-prepare-data.md`, `04-run-locally.md` and `05-package-and-deploy.md`. A use case with extra setup inserts its own step, as use case 2 does with `04-set-up-the-callout.md`. It also gets its own **architecture** section in this README. It reuses Part 1 as it is, including the shared venv. In its docs, keep the 🔧 steps and write new use-case steps: the data and objects, the logic in `entrypoint.py` (the tables in [use case 1, step 4](use-cases/patient-xml-transform/docs/04-run-locally.md#step-1-know-what-the-script-does) and [use case 3, step 4](use-cases/faq-chunking-function/docs/04-run-locally.md#step-1-know-what-the-function-does) show which parts of a script or function are reusable), the `--name` and `--description` you deploy with, and the expected results.

## Repository layout

```
.
├── README.md                       This page: general introduction + use case catalog
│
│   Part 1: general, at the root (every use case)
├── docs/
│   ├── 01-setup.md                 One-time install + per-terminal environment
│   ├── 02-authorize-org.md         Connect your org to the CLI
│   ├── install-lab-package.md      Optional: org components from the lab package + data kit
│   ├── monitoring.md               Run History, the logs DLO and consumption
│   ├── debugging.md                Find out why a deployed run failed (logs, local vs deployed)
│   └── troubleshooting.md          All errors and fixes
├── env.sh / env.ps1                Enter the shared environment in one command
├── verify.sh / verify.ps1          Preflight check (tools, versions, venv, org connection)
├── logs.sh / logs.ps1              Show the logs of a deployed Code Extension
├── queries/monitoring/             Ready-to-run SQL on the logs DLO (01–07, see its README)
├── requirements-dev.txt            Python tools for the shared .venv (SDK, pipreqs)
├── .venv/                          Shared Python 3.11 venv (you create it; git-ignored)
│
│   Part 2: one folder per use case; run that use case's sf commands from its folder
└── use-cases/
    ├── patient-xml-transform/      Use case 1 (script)
    │   ├── docs/                   Steps 03–05, optional 06 (DMO → DMO) + images/
    │   ├── .datacustomcode_proj/   Package marker (type: script). Keep it
    │   ├── payload/                entrypoint.py + config.json (generated by scan)
    │   ├── requirements.txt        Packages for the deployed code (none needed)
    │   ├── data/patients_raw_xml.csv  Sample data: 4 clinic batches, 12 patients
    │   ├── queries/                Validation queries + logs.sql (log queries)
    │   └── dmo-to-dmo/             Sub use case 1b: its own package (payload with hand-written config.json, queries)
    ├── address-geolocation-callout/  Use case 2 (script with an external callout)
    │   ├── docs/                   Steps 03–06 + images/
    │   ├── .datacustomcode_proj/   Package marker (type: script). Keep it
    │   ├── payload/                entrypoint.py + config.json
    │   ├── external_callout_config.example.json  Copy to external_callout_config.json (git-ignored)
    │   ├── scripts/assign-permset-to-piu.apex  Assign the callout permission set to the Platform Integration User
    │   ├── requirements.txt        Packages for the deployed code (none needed)
    │   ├── data/policyholders.csv  Sample data: 12 policyholders
    │   └── queries/                Validation queries + logs.sql (log queries)
    └── faq-chunking-function/      Use case 3 (function for search index chunking)
        ├── docs/                   Steps 03–06 + images/
        ├── .datacustomcode_proj/   Package marker (type: function). Keep it
        ├── payload/                entrypoint.py + config.json + tests/test.json
        ├── requirements.txt        Packages for the deployed code (none needed)
        ├── data/FAQ-Corporate-Travel-Expense-Policy-Demo.pdf  Sample document: 21 FAQs
        └── queries/                Validation queries + logs.sql (log queries)
```

## Official references

- [Code Extension in Data 360](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-custom-code.html)
- [Set Up Salesforce CLI for Code Extension](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/set-up-sdk.html)
- [Quick Start](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/quickstart.html)
- [Use Custom Functions in Data 360](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-custom-function.html)
- [Code Extension CLI plugin (GitHub)](https://github.com/salesforcecli/plugin-data-code-extension) · [Changelog](https://github.com/salesforcecli/plugin-data-code-extension/blob/main/CHANGELOG.md) (2.0.0 renamed the compute sizes)
- [Data Custom Code Python SDK (GitHub)](https://github.com/forcedotcom/datacloud-customcode-python-sdk) · [PyPI](https://pypi.org/project/salesforce-data-customcode/)
