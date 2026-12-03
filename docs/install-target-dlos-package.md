# Option: create the target DLOs from the lab package

[← README](../README.md)

🔧 **Technical:** shared by use cases 1 and 2.

Use cases 1 and 2 each need a **target DLO** that the script writes to. You can create it by hand, as the use case's step 3 explains, or **install the lab package and deploy its data kit**. The package option saves typing field names and types, and avoids the most common mistakes: a wrong field type, or a DLO that isn't in a data space.

| | By hand (step 3 of each use case) | From the package (this page) |
|---|---|---|
| Effort | Create each DLO, field by field | Install once, deploy the data kit |
| Risk of a wrong field type | Yes (for example `name` as Number) | No, the types come from the kit |
| Data space | You add the DLO to `default` yourself | You choose it when you deploy the kit |
| What you still do by hand | Everything | The **source** data streams (CSV uploads) and the checks |

Whichever option you use, the rule is the same: **the target DLO must be attached to a data space, normally `default`**, the same data space as the source DLO and the one in `config.json`. Otherwise every query, and the deployed transform, fails with `table "…__dll" does not exist`.

---

## Step 1: Install the package

1. Log in to your Data 360 org in the browser, then open:

   **https://login.salesforce.com/packaging/installPackage.apexp?p0=04tHu000004VYXa**

   For a **sandbox**, use `https://test.salesforce.com/packaging/installPackage.apexp?p0=04tHu000004VYXa`, or your My Domain URL in place of `login.salesforce.com`.
2. Choose **Install for Admins Only**, then click **Install**.
3. Wait for the confirmation. You can check it in **Setup → Installed Packages**, where it appears as **BYOC_HandsOn_Package**.

From the CLI instead (same result):

```bash
sf package install --package 04tHu000004VYXa --target-org byoc-org --wait 10 --security-type AdminsOnly
```

> **You may face:** `This package can't be installed` or a message that **beta** packages can't be installed in this org. This package version is a **beta** of an unlocked package (`v1`, release state Beta). Salesforce usually allows beta versions only in sandboxes, scratch orgs and Developer Edition orgs, not in production orgs. If your lab org is a production org, create the target DLOs by hand instead (step 3 of each use case). Or ask the lab owner for a released (promoted) version of the package.
>
> **You may face:** the install page asks for an **installation key**. This version isn't password protected, so check that the URL ends exactly in `p0=04tHu000004VYXa`.

## Step 2: Deploy the data kit

Installing the package only makes the **data kit** available. The DLOs exist only after you deploy it:

1. Open **Data Cloud Setup → Data Kits**.
2. Open the lab's data kit, then click **Data Kit Deploy**.
3. **Select a data space: `default`.** This is the data space the DLOs are attached to, so it must be the one your use case uses.
4. Click **Deploy**, then wait for **Deployment History** to show the deployment as successful. Data kit components deploy in order (DLOs and DMOs first), and if one fails, the deployment stops.

Official reference: [Migrate Code Extension (custom script) to production](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/migrate-code-to-prod.html) (the **Data Kits → Data Kit Deploy** steps).

> **Data kit or data stream?** Some data kits are deployed from **Data Streams → New → Installed Data Kits & Packages** instead. If **Data Kits** doesn't list the lab's kit, look there.

## Step 3: Check what was created

The package's contents can change between versions, so check what you got. Don't assume it.

1. Open **Data Lake Objects** and look for the target DLO of your use case:

   | Use case | Target DLO |
   |---|---|
   | 1. Patient vaccination XML | `Patients_Enriched__dll` |
   | 2. Address geolocation | `Policyholder_Geocoded__dll` |

2. Open it and check that:
   - **Data Space** (right panel) shows **`default`**. If it says the object isn't in a data space, add it: **Data Spaces → default → Add Data Lake Objects**.
   - The **fields and types** match the table in the use case's step 3, Step 2. For use case 1, check that `name` is **Text**. For use case 2, check that `Latitude` and `Longitude` are **Text**.
3. Run the use case's **Check before you continue** query in Query Editor. The target DLO must return a count of `0`, not `table does not exist`.

If a DLO you need isn't there, create it by hand following the use case's step 3. The rest of the lab works the same either way.

> The package doesn't upload the sample data. You still create the **source** DLOs by uploading each use case's CSV (step 3, Step 1).

---

[← README](../README.md)
