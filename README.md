# Bring Your Own Code: Data 360 Code Extension hands-on lab

Run your own Python code **inside Data 360**. Read data from a Data Lake Object, transform it with logic you write, and write the result to another Data Lake Object.

This repository has two parts:

1. **General introduction (common to every use case).** What Code Extension is, how it works, and the one-time setup of your laptop and org.
2. **Use cases.** Each use case is a complete, hands-on example with its own business problem, sample data, architecture, code and steps. **Use case 1 is the patient vaccination XML transform. Use case 2 geocodes addresses through an external API.** More use cases will follow, each with its own architecture.

```
                    ┌──────────────────────────────────────────────┐
                    │  Part 1: General introduction (do it once)   │
                    │  What Code Extension is · setup · org login  │
                    └──────────────────────┬───────────────────────┘
                                           │
               ┌───────────────────────────┼───────────────────────────┐
               ▼                           ▼                           ▼
   ┌───────────────────────┐   ┌───────────────────────┐   ┌───────────────────────┐
   │ Use case 1: Patient   │   │ Use case 2: Address   │   │ Use case …            │
   │ vaccination XML       │   │ geolocation (callout) │   │ coming soon           │
   │ own data, architecture│   │ own data, architecture│   │ own data, architecture│
   │ code and steps        │   │ code and steps        │   │ code and steps        │
   └───────────────────────┘   └───────────────────────┘   └───────────────────────┘
```

---

# Part 1: General introduction

This part applies to **every** use case. Read it first, and do the setup once.

## What is Code Extension?

Code Extension (also called *Bring Your Own Code*) lets you package a Python 3.11 script and run it in Data 360 as a **batch data transform**. You use it when the built-in transforms can't express your logic: parsing nested formats, custom cleansing, complex derivations and so on.

Every script follows the same pattern, whatever the use case:

```
                 ┌──────────────────────────────────────────┐
  Source DLO ───▶│  payload/entrypoint.py                   │───▶ Target DLO
  client.read_dlo│  Python 3.11 + PySpark + YOUR logic       │     client.write_to_dlo
                 └──────────────────────────────────────────┘
                     config.json declares the data space and
                     which DLOs the script may read and write
```

You work with the script in two modes:

| Mode | Command | Where it runs | What it does with the target DLO |
|---|---|---|---|
| **Develop locally** | `sf data-code-extension script run` | Spark on your laptop, reading **real data** from your org | Checks the columns exist, then **prints** the result. Nothing is written |
| **Run in Data 360** | `scan` → `zip` → `deploy`, then **Run Now** on the data transform | Inside Data 360, on the compute size you choose | **Writes** the target DLO. Logs go to `DataCustomCodeLogs__dll` |

## The general workflow

These steps are the same for every use case. Only the data, the objects and the logic change.

```
 Once:          1. Set up your laptop  ──▶  2. Authorize your org
                                                     │
 Per use case:  3. Prepare the data (source + target DLOs)
                4. Run the script locally
                5. Package, deploy, run the data transform and validate
```

| Step | Doc | What you do | Time |
|---|---|---|---|
| 1 | [docs/01-setup.md](docs/01-setup.md) | **Part A (once):** install the CLI, the plugin, uv, Python 3.11 and Java 17 without touching your system defaults. **Part B (every new terminal):** one command to re-enter the environment | 20–30 min |
| 2 | [docs/02-authorize-org.md](docs/02-authorize-org.md) | Connect your Data 360 org to the CLI as `byoc-org` | 5 min |
| – | [docs/troubleshooting.md](docs/troubleshooting.md) | Every error we hit while building this lab, with the fix | – |

**One environment for every use case.** The Python venv lives in `patient-xml-transform/.venv`, and `env.sh` / `env.ps1` activate it for all use cases. You create it once in [setup Step 5](docs/01-setup.md#step-5-clone-the-lab-and-create-the-python-311-environment).

**Opening a new terminal later?** Don't reinstall anything. From the repository root, run `source ./env.sh` (macOS) or `. .\env.ps1` (Windows). That's [Part B of the setup](docs/01-setup.md#part-b-every-new-terminal). Run `./verify.sh` (macOS) or `.\verify.ps1` (Windows) at any point to check your environment.

## Technical steps vs use-case steps

Inside the use-case docs, every section carries one of two labels:

- 🔧 **Technical:** how Code Extension works. It's identical in every use case: running locally, scan, zip, deploy, data transform, logs.
- 🩺 / 🌍 **Use case:** specific to that use case: its sample data, DLO names and fields, the logic in `entrypoint.py`, and the expected results. Each use case has its own icon (🩺 patient, 🌍 geolocation), so you can tell at a glance which example a section belongs to.

When you move from one use case to the next, the 🔧 parts stay the same and the 🩺 parts change.

## Before you start

- A Data 360 org (Developer, Enterprise, Performance or Unlimited edition) where you're an admin, with **Code Extension** enabled in Feature Manager and the **Data Cloud Architect** permission set. Details are in [docs/01-setup.md](docs/01-setup.md#org-prerequisites).
- macOS or Windows, with permission to install tools.
- No prior Code Extension knowledge.

---

# Part 2: Use cases

Each use case has its own business problem, sample data, architecture, package folder and steps. Do [Part 1](#part-1-general-introduction) first, then pick a use case.

| # | Use case | What the script does | Package folder | Status |
|---|---|---|---|---|
| 1 | [Patient vaccination XML](#use-case-1-patient-vaccination-xml) | Parses nested XML clinic batches into one clean row per patient, with derived fields | [`patient-xml-transform/`](patient-xml-transform/) | Available |
| 2 | [Address geolocation (external callout)](#use-case-2-address-geolocation-external-callout) | Calls a geocoding API through a Named Credential to add latitude and longitude to each policyholder | [`address-geolocation-callout/`](address-geolocation-callout/) | Available |
| 3 | *To be announced* | | | Coming soon |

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
        │ patient-xml-transform/payload/entrypoint.py                     │
        │   parse XML → one dict per <Patient> → derive fields → Spark DF │
        └─────────────────────────────────────────────────────────────────┘
          Data in:   CSV file upload (data stream) → source DLO
          Runs as:   Code Extension "Patient_Data_Transformer" + batch data transform
```

Pattern: **one source DLO → one target DLO, one input row becomes many output rows** (flatten/explode).

### Steps

Do [Part 1](#part-1-general-introduction) first. This use case's docs live in its own folder, [`patient-xml-transform/docs/`](patient-xml-transform/docs/), and continue the numbering from step 3.

| Step | Doc | What you do | Type | Time |
|---|---|---|---|---|
| 3 | [03-prepare-data.md](patient-xml-transform/docs/03-prepare-data.md) | Upload the sample CSV (data stream and source DLO) and create the target DLO | 🩺 | 15 min |
| 4 | [04-run-locally.md](patient-xml-transform/docs/04-run-locally.md) | Run the script on your laptop against the real data | 🔧 | 10 min |
| 5 | [05-package-and-deploy.md](patient-xml-transform/docs/05-package-and-deploy.md) | Scan, zip, deploy, run the batch data transform, check results and logs | 🔧 (validation 🩺) | 20 min |

**Expected result:** 4 clinic batches in, 12 patient rows out, with the COVID flag at Yes = 5 and No = 7.

### Data and safety

The sample data in `patient-xml-transform/data/` is **fictional**: the names, dates of birth and vaccinations aren't real people. Even so, the lab follows the same rules you'd follow with real data. The script never prints record contents, and the validation queries return counts and IDs only. Code Extension logs land in the `DataCustomCodeLogs__dll` DLO, which **data governance policies don't cover**, so anything your code prints can be read by anyone with access to that DLO.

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
        │ address-geolocation-callout/payload/entrypoint.py               │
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

Do [Part 1](#part-1-general-introduction) first. Doing [use case 1](#use-case-1-patient-vaccination-xml) first helps, because this use case's deploy page refers to it instead of repeating it. The docs live in [`address-geolocation-callout/docs/`](address-geolocation-callout/docs/). This use case has **one extra step** (04, the callout setup), so it runs from 03 to 06.

| Step | Doc | What you do | Type | Time |
|---|---|---|---|---|
| 3 | [03-prepare-data.md](address-geolocation-callout/docs/03-prepare-data.md) | Upload the sample CSV (data stream and source DLO) and create the target DLO | 🌍 | 15 min |
| 4 | [04-set-up-the-callout.md](address-geolocation-callout/docs/04-set-up-the-callout.md) | Local callout config, then the Named Credential, External Credential and Platform Integration User permission in the org | 🔧 (names 🌍) | 20 min |
| 5 | [05-run-locally.md](address-geolocation-callout/docs/05-run-locally.md) | Run the script on your laptop, with real calls to the geocoder | 🔧 | 10 min |
| 6 | [06-package-and-deploy.md](address-geolocation-callout/docs/06-package-and-deploy.md) | Scan, zip, deploy, run the transform, check results and logs | 🔧 (validation 🌍) | 20 min |

**Expected result:** 12 policyholders in, 12 geocoded rows out, all with status `OK`.

### Data and safety

The policyholder names and IDs are fictional. The addresses are real, publicly known places, chosen so the geocoder returns a clean match. Addresses are still personal data in a real project, so the script logs **IDs and statuses only**, never addresses or coordinates. `external_callout_config.json` can hold API keys: it's git-ignored, and `zip`/`deploy` never package it. Commit only `external_callout_config.example.json`. Nominatim's public endpoint is for light use (one request per second, descriptive `User-Agent`). Use a commercial geocoder with a key for real volumes.

---

## Adding a new use case

Each new use case gets its own folder next to `patient-xml-transform/`, with the same structure: sample data, `payload/entrypoint.py` and `config.json`, and its own `docs/` folder. Its docs **start at `03`**, because steps 1 and 2 are the shared Part 1. Use case 1 has `03-prepare-data.md`, `04-run-locally.md` and `05-package-and-deploy.md`. A use case with extra setup inserts its own step, as use case 2 does with `04-set-up-the-callout.md`. It also gets its own **architecture** section in this README. It reuses Part 1 as it is. In its docs, keep the 🔧 steps and write new 🩺 steps: the data and DLOs, the logic in `entrypoint.py` (the table in [step 4](patient-xml-transform/docs/04-run-locally.md#step-1-know-what-the-script-does) shows which parts of a script are reusable), the `--name` and `--description` you deploy with, and the expected results.

## Repository layout

```
.
├── README.md                       This page: general introduction + use case catalog
│
│   Part 1: general (every use case)
├── docs/
│   ├── 01-setup.md                 One-time install + per-terminal environment
│   ├── 02-authorize-org.md         Connect your org to the CLI
│   └── troubleshooting.md          All errors and fixes
├── env.sh / env.ps1                Enter the project environment in one command
├── verify.sh / verify.ps1          Preflight check (tools, versions, org connection)
│
│   Part 2, use case 1: patient vaccination XML (one folder per use case)
├── patient-xml-transform/          The Code Extension package; run all sf commands from here
│   ├── docs/                       This use case's steps, numbered from 03
│   │   ├── 03-prepare-data.md      Data stream, source and target DLOs
│   │   ├── 04-run-locally.md       Local run
│   │   ├── 05-package-and-deploy.md  Scan, zip, deploy, transform, validation, logs
│   │   └── images/                 Screenshots
│   ├── .datacustomcode_proj/       Package marker (type: script). Keep it
│   ├── payload/
│   │   ├── entrypoint.py           The transform
│   │   └── config.json             Data space and read/write permissions (generated by scan)
│   ├── requirements.txt            Python packages for the deployed code (none needed)
│   ├── data/patients_raw_xml.csv   Sample data: 4 clinic batches, 12 patients
│   └── queries/                    Validation and log queries
│
│   Part 2, use case 2: address geolocation (external callout)
└── address-geolocation-callout/    The Code Extension package; run all sf commands from here
    ├── docs/                       This use case's steps, 03 to 06
    │   ├── 03-prepare-data.md      Data stream, source and target DLOs
    │   ├── 04-set-up-the-callout.md  Local callout config + Named Credential in the org
    │   ├── 05-run-locally.md       Local run with real callouts
    │   ├── 06-package-and-deploy.md  Scan, zip, deploy, transform, validation, logs
    │   └── images/                 Screenshots
    ├── .datacustomcode_proj/       Package marker (type: script). Keep it
    ├── payload/
    │   ├── entrypoint.py           The transform with the callout
    │   └── config.json             Data space and read/write permissions (generated by scan)
    ├── external_callout_config.example.json  Copy to external_callout_config.json (git-ignored)
    ├── requirements.txt            Python packages for the deployed code (none needed)
    ├── data/policyholders.csv      Sample data: 12 policyholders
    └── queries/                    Validation and log queries
```

## Official references

- [Code Extension in Data 360](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-custom-code.html)
- [Set Up Salesforce CLI for Code Extension](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/set-up-sdk.html)
- [Quick Start](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/quickstart.html)
- [Code Extension CLI plugin (GitHub)](https://github.com/salesforcecli/plugin-data-code-extension)
- [Data Custom Code Python SDK (GitHub)](https://github.com/forcedotcom/datacloud-customcode-python-sdk) · [PyPI](https://pypi.org/project/salesforce-data-customcode/)
