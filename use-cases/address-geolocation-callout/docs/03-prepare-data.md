# 3. Prepare the data: source and target DLOs

**Use case 2: Address geolocation (external callout)** · [All use cases](../../../README.md#part-2-use-cases)

[← 2. Authorize your org](../../../docs/02-authorize-org.md) · Next: [4. Set up the callout →](04-set-up-the-callout.md)

> **How to read the labels in this lab**
>
> - 🔧 **Technical:** the same for **any** Code Extension. Reuse it as it is in your own example.
> - 🌍 **Use case:** specific to this geolocation example. Replace it with your own data, objects and logic.

Every Code Extension script needs a **source DLO** to read from and a **target DLO** to write to. This page creates both for the geolocation example. The [technical rules for DLOs](../../patient-xml-transform/docs/03-prepare-data.md#the-technical-rules-behind-this-page) from use case 1 apply here unchanged.

---

## The use case

🌍 **Use case:** specific to the geolocation example. Replace it in your own.

Insurers geocode policyholder addresses to drive territory assignment, agent routing, catastrophe and risk modelling, and map views. The address arrives as text, and the latitude and longitude don't exist anywhere in Data 360. They have to come from an **external geocoding API**.

The script ([`payload/entrypoint.py`](../payload/entrypoint.py)) reads every policyholder, builds a one-line address, calls the geocoder once per address and writes one row per policyholder to the target DLO:

| Target field | Where it comes from |
|---|---|
| `policyholderid__c` | The input row |
| `fulladdress__c` | **Python:** street, city, state, postal code and country joined with commas, skipping blanks |
| `latitude__c`, `longitude__c` | **Callout:** the geocoder's best match |
| `matchedaddress__c` | **Callout:** the address the geocoder matched |
| `geocodestatus__c` | **Python:** `OK`, `NO_MATCH`, `SKIPPED_NO_ADDRESS`, `HTTP_<code>`, `BAD_RESPONSE` or `CALLOUT_EXCEPTION` |

The geocoder is **OpenStreetMap Nominatim**, which is free and needs no API key. The sample file [`data/policyholders.csv`](../data/policyholders.csv) has **12 policyholders**. The names and IDs are fictional. The addresses are real, publicly known places, so the geocoder returns a clean match. One row (`PH-10011`) has no street or postal code, which shows how a partial address still geocodes on what's left (`Atlanta, GA, USA`).

---

## Step 1: Load the sample data (source DLO)

🌍 **Use case:** specific to the geolocation example. Replace it in your own.

1. In Data 360, open **Data Streams → New** and choose **File Upload** as the source.
2. Upload `use-cases/address-geolocation-callout/data/policyholders.csv`.
3. Confirm all six columns are detected as **Text**: `PolicyholderId`, `Street`, `City`, `State`, `PostalCode` and `Country`.
4. Set **`PolicyholderId`** as the **Primary Key**. We used the category **Profile**.
5. Name the Data Lake Object **`Policyholders`**. Its API name becomes **`Policyholders__dll`**.
6. Choose the **`default`** data space and deploy the stream.

When it finishes, open **Data Lake Objects → Policyholders**:

![The source DLO Policyholders: 12 records, category Profile, data space default, 11 fields](images/03-source-dlo.png)

What to check in the screenshot:

- **Name:** `Policyholders__dll`, linked to the `Policyholders` data stream.
- **Total Records:** **12**.
- **Data Space** (right panel): `default`.
- **Fields (11):** your six columns, with `PolicyholderId` as **Primary Key**, plus five system fields.

The script reads the fields in lowercase: `policyholderid__c`, `street__c`, `city__c`, `state__c`, `postalcode__c` and `country__c`.

> **You may face:** `PostalCode` detected as **Number**. Some postal codes look numeric (`10007`), and the Canadian one (`M5V 2T6`) doesn't. Set the column to **Text** before deploying the stream. A Number type would drop leading zeros and reject the Canadian code.

## Step 2: Create the target DLO

🌍 **Use case:** specific to the geolocation example. Replace it in your own.

> **Two ways to create it.**
> - **(A) From the lab package:** install the package and deploy its data kit, as described in [Option: create the target DLOs from the lab package](../../../docs/install-target-dlos-package.md). Then skip to **2c** below to check the data space.
> - **(B) By hand:** follow 2a to 2c.

### 2a. Create the DLO

Go to **Data Lake Objects → New** and create a DLO from scratch:

- **Object label:** `Policyholder_Geocoded`. **API name:** `Policyholder_Geocoded`, which becomes `Policyholder_Geocoded__dll`.
- **Category:** Profile (as in the screenshot) or Other. Both work.
- **Fields:** all six are **Text**. Data 360 adds `__c` to each API name.

| Field API name | Type | Notes |
|---|---|---|
| `PolicyholderId` | **Text** | **Primary Key** |
| `FullAddress` | **Text** | |
| `Latitude` | **Text** | Text, not Number. See the warning below |
| `Longitude` | **Text** | Text, not Number |
| `MatchedAddress` | **Text** | |
| `GeocodeStatus` | **Text** | |

### 2b. Attach it to the data space (required)

⚠️ **A DLO you create by hand isn't in any data space yet.** Until you attach it, the script can't see it: every query and the deployed transform fail with `table "Policyholder_Geocoded__dll" does not exist`, even though the DLO shows up in **Data Lake Objects**.

1. Open **Data Spaces** and click **`default`**. Use another data space only if your whole lab uses it: the source DLO, this DLO and `config.json` must all name the same one.
2. Click **Add Data Lake Objects**.
3. Select **`Policyholder_Geocoded__dll`** and add it.

The source DLO is already in `default`, because you chose that data space when you created the data stream.

### 2c. Check the DLO

![The target DLO Policyholder_Geocoded: data space default, 11 fields, all Text](images/03-target-dlo.png)

What to check in the screenshot:

- **Name:** `Policyholder_Geocoded__dll`, with **Data Space** `default`.
- **Fields (11):** your six (`FullAddress`, `GeocodeStatus`, `Latitude`, `Longitude`, `MatchedAddress` and `PolicyholderId`) plus five system fields, all **Text**.
- **Total Records** is empty: nothing has been written yet.

> ⚠️ **Latitude and longitude are Text on purpose.** The script writes them as text to match these fields. The original kit's script wrote them as numbers into Text fields. The local run doesn't check types, so it passed there and would have failed in the deployed run with `CANNOT_SAFELY_CAST`. If you'd rather store them as **Number**, create the fields as Number and change the two `StringType()` columns in `entrypoint.py` to `DoubleType()`. Code and DLO must agree.

> **Governance:** addresses are personal data. If your org uses data governance tags, assign them to `Policyholder_Geocoded__dll` **manually**. Tags aren't propagated from source to target.

## Check before you continue

🔧 **Technical:** the same for any Code Extension.

In **Data 360 → Query Editor**, with the `default` data space selected:

```sql
SELECT COUNT(*) AS policyholders FROM "Policyholders__dll";          -- expected: 12
SELECT COUNT(*) AS geocoded      FROM "Policyholder_Geocoded__dll";  -- expected: 0 (nothing written yet)
```

| Result | Meaning |
|---|---|
| **12** and **0** | Ready for [step 4](04-set-up-the-callout.md) |
| `table "…__dll" does not exist` | That DLO isn't in the `default` data space, or you're in a different org |
| First query returns **0** | The data stream hasn't finished loading. Wait and retry |

---

[← 2. Authorize your org](../../../docs/02-authorize-org.md) · Next: [4. Set up the callout →](04-set-up-the-callout.md)
