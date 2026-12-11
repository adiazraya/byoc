# Option: create the lab's org components from the package

[← README](../README.md)

🔧 **Technical:** shared by use cases 1 and 2.

Some of what the use cases need in the org can be created for you: install the **lab package**, then deploy its **data kit**. This saves typing field names, types and settings, and avoids the most common mistakes: a wrong field type, a DLO that isn't in a data space, or a callout setup with a missing piece.

| Component | Use case | By hand | From the package |
|---|---|---|---|
| Target DLO `Patients_Enriched__dll` | 1 | [Step 3, Step 2](../use-cases/patient-xml-transform/docs/03-prepare-data.md#step-2-create-the-target-dlo) | Data kit (Step 2 below) |
| Target DLO `Policyholder_Geocoded__dll` | 2 | [Step 3, Step 2](../use-cases/address-geolocation-callout/docs/03-prepare-data.md#step-2-create-the-target-dlo) | Data kit (Step 2 below) |
| External Credential `Nominatim_Geocoder` with principal `Nominatim_Principal` | 2 | [Step 4, 2a](../use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md#2a-external-credential-and-principal) | Installed with the package |
| Named Credential `geo_nominatim` | 2 | [Step 4, 2b](../use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md#2b-named-credential) | Installed with the package |
| Permission set `Geo_Nominatim_Callout` | 2 | [Step 4, 2c](../use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md#2c-permission-set-for-the-principal) | Installed with the package |

**What the package can't do for you:**
- **Upload the sample data.** You still create the **source** DLOs by uploading each use case's CSV (step 3, Step 1).
- **Assign the permission set to the Platform Integration User.** No package can do that. Run the short Apex snippet in [use case 2, step 4, 2d](../use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md#2d-assign-the-permission-set-to-the-platform-integration-user) once after installing.

Whichever way you create them, the rule is the same: **the target DLO must be attached to a data space, normally `default`**, the same data space as the source DLO and the one in `config.json`. Otherwise every query, and the deployed transform, fails with `table "…__dll" does not exist`.

---

## Step 1: Install the package

The current version is **V3 (1.2.0)**, package version ID **`04tHu000004VYXz`**.

1. Log in to your Data 360 org in the browser, then open:

   **https://login.salesforce.com/packaging/installPackage.apexp?p0=04tHu000004VYXz**

   For a **sandbox**, use `https://test.salesforce.com/packaging/installPackage.apexp?p0=04tHu000004VYXz`, or your My Domain URL in place of `login.salesforce.com`.
2. Choose **Install for Admins Only**, then click **Install**.
3. Wait for the confirmation. You can check it in **Setup → Installed Packages**, where it appears as **BYOC_HandsOn_Package**, version **V3**.

From the CLI instead (same result):

```bash
sf package install --package 04tHu000004VYXz --target-org byoc-org --wait 10 --security-type AdminsOnly
```

> **Already installed version V1** (`04tHu000004VYXa`)? Install V3 with the same link. It upgrades the package and adds the callout components.
>
> **You may face:** a message that the package can't be installed because it's a **beta**. This version's release state is Beta, and Salesforce doesn't allow beta installs in some orgs. It did install in our production Enterprise trial org. If it's refused in yours, create the components by hand (the links in the table above).
>
> **You may face:** the install page asks for an **installation key**. This version isn't password protected, so check that the URL ends exactly in `p0=04tHu000004VYXz`.

## Step 2: Deploy the data kit (target DLOs)

Installing the package adds the callout components straight away, but it only makes the **data kit** available. The target DLOs exist only after you deploy the kit:

1. Open **Data Cloud Setup → Data Kits**.
2. Open the lab's data kit, then click **Data Kit Deploy**.
3. **Select a data space: `default`.** This is the data space the DLOs are attached to, so it must be the one your use case uses.
4. Click **Deploy**, then wait for **Deployment History** to show the deployment as successful. Data kit components deploy in order (DLOs and DMOs first), and if one fails, the deployment stops.

Official reference: [Migrate Code Extension (custom script) to production](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/migrate-code-to-prod.html) (the **Data Kits → Data Kit Deploy** steps).

> **Data kit or data stream?** Some data kits are deployed from **Data Streams → New → Installed Data Kits & Packages** instead. If **Data Kits** doesn't list the lab's kit, look there.

## Step 3: Assign the permission set to the Platform Integration User (use case 2)

The deployed callout runs as the **Platform Integration User**, and the package can't assign permission sets to that user. Follow [use case 2, step 4, 2d](../use-cases/address-geolocation-callout/docs/04-set-up-the-callout.md#2d-assign-the-permission-set-to-the-platform-integration-user) with `permSetName = 'Geo_Nominatim_Callout'`. It's one Apex snippet, which you can run from the Developer Console or from the CLI. That page also explains what to do if the Developer Console isn't in the Setup menu.

## Step 4: Check what was created

The package's contents can change between versions, so check what you got. Don't assume it.

1. **Target DLOs:** open **Data Lake Objects** and look for the one your use case needs:

   | Use case | Target DLO |
   |---|---|
   | 1. Patient vaccination XML | `Patients_Enriched__dll` |
   | 2. Address geolocation | `Policyholder_Geocoded__dll` |

   Open it and check that:
   - **Data Space** (right panel) shows **`default`**. If it says the object isn't in a data space, add it: **Data Spaces → default → Add Data Lake Objects**.
   - The **fields and types** match the table in the use case's step 3, Step 2. For use case 1, `name` must be **Text**. For use case 2, `Latitude` and `Longitude` must be **Text**.
2. **Callout components (use case 2):** in **Setup → Named Credentials**, check that `geo_nominatim` exists with the URL `https://nominatim.openstreetmap.org`, and that the **External Credentials** tab lists `Nominatim_Geocoder` with a principal. Or check from the CLI:
   ```bash
   sf api request rest "/services/data/v63.0/named-credentials/named-credential-setup/geo_nominatim" --target-org byoc-org
   ```
3. Run the use case's **Check before you continue** query in Query Editor. The target DLO must return a count of `0`, not `table does not exist`.

If something you need isn't there, create it by hand: the links are in the table at the top. The rest of the lab works the same either way.

---

[← README](../README.md)
