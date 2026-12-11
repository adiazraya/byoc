# 4. Set up the external callout

**Use case 2: Address geolocation (external callout)** · [All use cases](../../../README.md#part-2-use-cases)

[← 3. Prepare the data](03-prepare-data.md) · Next: [5. Run locally →](05-run-locally.md)

> **Labels:** 🔧 **Technical** = the same for any Code Extension. 🌍 **Use case** = specific to the geolocation example. See [step 3](03-prepare-data.md) for the full legend.

This step is **new in use case 2**. Use case 1 only read and wrote DLOs. Here the script also calls an API **outside Salesforce**, and that call needs setup in two places:

| Where | What | Used by |
|---|---|---|
| **Your laptop** | `external_callout_config.json` | Local runs only (step 5). Never uploaded |
| **Your org** | External Credential + Named Credential + permission set for the Platform Integration User | The deployed transform (step 6) |

You can do the laptop part now and run locally straight away. The org part is only needed before you deploy.

---

## How a callout works in Code Extension

🔧 **Technical:** the same for any Code Extension.

Your code never contains the API's host name or any key. It refers to a **Named Credential** by name, with a `callout:` URL:

```python
request = (
    HTTPRequestBuilder()
    .set_url("callout:geo_nominatim/search?format=jsonv2&limit=1&q=...")   # callout:<NAME>[/<path>]
    .set_method(HTTPMethod.GET)
    .build()
)
response = client.named_credential_request(request)   # .status_code, .body, .headers, .is_success
```

Everything after the name (`/search?...`) is appended to the Named Credential's URL. Where the name gets resolved depends on where the script runs:

```
                     callout:geo_nominatim/search?...
                                   │
              ┌────────────────────┴────────────────────┐
      Local run (step 5)                       Deployed run (step 6)
              │                                         │
  URL:  the org's Named Credential if it        URL + auth: the org's Named
        exists, else target_url from the        Credential and External Credential,
        local file                              as the Platform Integration User
  Auth: always from the local file
              │                                         │
              └────────────► https://nominatim.openstreetmap.org/search?...
```

There are two ways to make the call:

| Method | Runs | Use it when |
|---|---|---|
| `client.named_credential_request(request)` | Once, on the driver | A lookup, or a small dataset you loop over. **This lab uses it** for 12 rows |
| `named_credential_request_col(request, body=..., path=...)` | Once per row, spread across Spark executors | The callout depends on each row's data and the dataset is large |

Official reference: [Call External Services in Code Extension Scripts](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-external-callout-in-custom-script.html).

## Step 1: Create the local callout config

🌍 **Use case:** the file name and location are 🔧, the content is specific to Nominatim.

From the package folder, copy the example file to its real name. The example is committed to the repo, and the real file is git-ignored.

macOS:

```bash
cd byoc/use-cases/address-geolocation-callout
cp external_callout_config.example.json external_callout_config.json
```

Windows:

```powershell
cd byoc\use-cases\address-geolocation-callout
Copy-Item external_callout_config.example.json external_callout_config.json
```

Its content:

```json
{
  "credentials": {
    "callout:geo_nominatim": {
      "auth_type": "Custom",
      "target_url": "https://nominatim.openstreetmap.org",
      "custom_headers": {
        "User-Agent": "SalesforceDataCloud-CodeExtension-Demo/1.0 (address-geolocation)"
      }
    }
  }
}
```

| Key | Meaning |
|---|---|
| `callout:geo_nominatim` | Must match the name in the code, and the Named Credential's name in step 2 |
| `auth_type` | Mirrors the External Credential's protocol. Nominatim needs no key, so `Custom` with only a header |
| `target_url` | The base URL to use when the org has no Named Credential of that name yet |
| `custom_headers` | Sent with every local callout. Nominatim's usage policy requires a descriptive `User-Agent` |

**Where it must live:** in the **package folder** (`use-cases/address-geolocation-callout/`, the parent of `payload/`). The SDK looks in the current folder and its parents, so run the local commands from the package folder. You can also point the `DATACUSTOMCODE_EXTERNAL_CALLOUT_CONFIG` environment variable at the file's absolute path.

**It's never deployed.** `script zip` and `script deploy` skip any file named `external_callout_config.json`, so local keys can't leak into the package.

> ⚠️ **For an API that needs a key**, the key goes in `custom_headers` here, for example `"X-Api-Key": "…"`. That's why the real file is git-ignored. Never commit it. Only commit the `.example.json`, without real values.

## Step 2: Create the Named Credential in the org

🔧 **Technical:** the steps are the same for any callout. 🌍 The names and URL are specific to Nominatim.

The deployed callout runs as the **Platform Integration User**, so it needs a Named Credential, an External Credential with a principal, and a permission set that gives that user access to the principal.

> **Two ways to do it.**
> - **(A) From the lab package:** [install the package](../../../docs/install-lab-package.md). It creates the External Credential `Nominatim_Geocoder` (with its principal), the Named Credential `geo_nominatim` and the permission set `Geo_Nominatim_Callout`. **Skip 2a to 2c**, and do only **2d**: no package can assign a permission set to the Platform Integration User.
> - **(B) By hand:** follow 2a to 2d.

### 2a. External Credential and principal

1. In **Setup**, Quick Find **Named Credentials** → **External Credentials** tab → **New**.
2. **Label:** `Nominatim Geocoder` · **Name:** `Nominatim_Geocoder`.
3. **Authentication Protocol:** **Custom**. Nominatim needs no authentication. **No Authentication** also works if your org offers it.
4. **Save**.
5. Under **Principals**, click **New**. **Parameter Name:** `Nominatim_Principal`, **Sequence Number:** `1`. Identity Type is **Named Principal**, set automatically for Custom. **Save**.

### 2b. Named Credential

1. **Named Credentials** tab → **New**.
2. **Label** and **Name:** `geo_nominatim`. The name must match `callout:geo_nominatim` in the code exactly.
3. **URL:** `https://nominatim.openstreetmap.org`.
4. **External Credential:** `Nominatim_Geocoder`.
5. Keep **Enabled for Callouts** and **Generate Authorization Header** selected. **Save**.

![The geo_nominatim Named Credential: URL https://nominatim.openstreetmap.org, Enabled for Callouts on, External Credential Nominatim_Geocoder](images/04-named-credential.png)

### 2c. Permission set for the principal

1. **Setup → Permission Sets → New**. **Label:** `Geo Nominatim Callout` · **API Name:** `Geo_Nominatim_Callout`. Leave **Session Activation Required** off. **Save**.
2. **External Credential Principal Access → Edit**. Move `Nominatim_Geocoder - Nominatim_Principal` to **Enabled External Credential Principals**. **Save**.
3. **Object Settings → User External Credentials**. Give the access the protocol needs. For **Custom**, the users making callouts need **View All Records**, per Salesforce's [permission concepts](https://help.salesforce.com/s/articleView?id=xcloud.nc_user_external_credentials_permissions.htm&type=5). **Save**.

### 2d. Assign the permission set to the Platform Integration User

You can't do this in the usual **Manage Assignments** screen, because the Platform Integration User isn't editable there. Run the Apex snippet below instead, in one of two ways. Either way you need the **Author Apex** and **Assign Permission Sets** permissions.

**Option 1: Developer Console.** Open it from the Setup gear, then **Debug → Open Execute Anonymous Window**. Paste the snippet, tick **Open Log**, and click **Execute**.

> **Developer Console isn't in the Setup gear menu?** That happens in some orgs. Open it directly by adding `/_ui/common/apex/debug/ApexCSIPage` to your org's domain in the browser's address bar, for example:
> ```
> https://<your-domain>.lightning.force.com/_ui/common/apex/debug/ApexCSIPage
> ```
> Replace `<your-domain>` with the first part of your org's address, the one you see in the browser (`xxxxxx.lightning.force.com`). If that doesn't load, try the same path on the **Instance Url** shown by `sf org display --target-org byoc-org` (`https://xxxxxx.my.salesforce.com/_ui/common/apex/debug/ApexCSIPage`), or use Option 2.

**Option 2: the CLI, without the Developer Console.** The snippet is also in the repo as [`scripts/assign-permset-to-piu.apex`](../scripts/assign-permset-to-piu.apex). From the package folder:

```bash
sf apex run --file scripts/assign-permset-to-piu.apex --target-org byoc-org
```

The command prints the debug log. Look for the `USER_DEBUG` line, which shows one of the three messages below.

The snippet:

```apex
// Assigns a permission set to the Platform Integration User (runs Code Extension callouts).
String permSetName = 'Geo_Nominatim_Callout';   // the permission set API name from 2c

List<User> pius = [SELECT Id FROM User WHERE Name = 'Platform Integration User'];
List<PermissionSet> sets = [SELECT Id FROM PermissionSet WHERE Name = :permSetName];

if (pius.size() == 1 && sets.size() == 1) {
    Id userId = pius[0].Id;
    Id psId = sets[0].Id;
    Integer existing = [SELECT COUNT() FROM PermissionSetAssignment
                        WHERE AssigneeId = :userId AND PermissionSetId = :psId];
    if (existing == 0) {
        insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = psId);
        System.debug('Assigned ' + permSetName + ' to the Platform Integration User.');
    } else {
        System.debug(permSetName + ' was already assigned.');
    }
} else {
    System.debug('Stopped: found ' + pius.size() + ' Platform Integration User(s) and '
        + sets.size() + ' permission set(s) named ' + permSetName + '. Expected 1 and 1.');
}
```

This follows the logic of the snippet in the official setup guide. Check which message it printed: in the Developer Console's log (filter on **Debug Only**), or in the `USER_DEBUG` line of `sf apex run`. If you used the package, `Geo_Nominatim_Callout` is already the right name. If you named your permission set differently in 2c, change `permSetName` first.

Official references: [Set Up Named Credentials for External Callouts in Code Extension](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/set-up-external-callouts.html) · [Move Named Credentials to Production](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/migrate-named-credentials-to-prod.html). A data kit **doesn't** move Named Credentials, so you set them up again in each org.

## Check before you continue

🔧 **Technical:** the same for any Code Extension.

```bash
sf api request rest "/services/data/v63.0/named-credentials/named-credential-setup/geo_nominatim" --target-org byoc-org
```

The response should include `"calloutUrl": "https://nominatim.openstreetmap.org"`. This is the same lookup the local run makes in step 5.

> **You may face:** `NOT_FOUND … We couldn't access the credential(s)`. The Named Credential doesn't exist under that exact name, or your user can't see it. Check the **Name**, not the Label, in Setup. The local run still works without it, because it falls back to `target_url`. The deployed run doesn't.
>
> **You may face:** the debug log says `Stopped: found 0 Platform Integration User(s)`. The user's name differs in your org. Run `SELECT Id, Name, Profile.Name FROM User WHERE Name LIKE '%Integration%'` in the Developer Console **Query Editor**. Find the integration user (profile **Minimum Access - API Only Integrations**, or similar), then put its exact name in the snippet's `WHERE Name = …`.

---

[← 3. Prepare the data](03-prepare-data.md) · Next: [5. Run locally →](05-run-locally.md)
