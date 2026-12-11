# 5. Package and deploy the function

**Use case 3: FAQ chunking (function)** · [All use cases](../../../README.md#part-2-use-cases)

[← 4. Run locally](04-run-locally.md) · Next: [6. Use it in a search index →](06-use-in-search-index.md)

> **Labels:** 🔧 **Technical** = the same for any Code Extension. 📄 **Use case** = specific to the FAQ example. See [step 3](03-prepare-data.md) for the full legend.

The sequence is the same as for scripts, **scan → zip → deploy**, but with `function` instead of `script`. One big difference: deploying a function **doesn't create a data transform**. A function runs when a search index uses it (step 6).

Run everything from the package folder, with the environment active:

```bash
cd byoc && source ./env.sh && cd use-cases/faq-chunking-function          # macOS
```
```powershell
cd byoc; . .\env.ps1; cd use-cases\faq-chunking-function                   # Windows
```

## Step 1: Scan

🔧 **Technical:** the same for any Code Extension function.

```bash
sf data-code-extension function scan --entrypoint ./payload/entrypoint.py
```

For a function, `config.json` stays minimal:

```json
{
  "entryPoint": "entrypoint.py"
}
```

There are no DLO permissions: a function doesn't read or write DLOs. Scan also checks imports. `requirements.txt` stays empty, because `re` and `logging` are part of Python and the SDK comes with the runtime.

**Check after every scan:** `requirements.txt` must still contain only its comment line. If scan added `salesforce-data-customcode` or `pyspark`, delete those lines: the runtime provides both. See the `DependencyBuildFileMissing` entry in Step 2.

## Step 2: Zip

🔧 **Technical:** the same for any Code Extension.

```bash
sf data-code-extension function zip --package-dir ./payload
tar -tf deployment.zip
```

The archive lists **three files**: `config.json`, `entrypoint.py` and `tests/test.json`. The test file is harmless in the package. If you see `__pycache__/…`, delete `payload/__pycache__` and zip again.

> **You may face:** `function zip` (or `function deploy`) stops with `Error (DependencyBuildFileMissing): Cannot build the dependency archive: required file 'build_native_dependencies.sh' was not found`. `requirements.txt` isn't empty any more: `scan` added `salesforce-data-customcode`. This happens with **pipreqs 0.6.0 or later and a plugin older than 2.0.1**: the new pipreqs reports the SDK by its package name, and older plugins don't filter it out. The SDK comes with the Data 360 runtime, so it must not be listed. To fix it:
>
> 1. Delete the `salesforce-data-customcode` line (and any `pyspark` line) from `requirements.txt`, leaving only the comment line. Or, if you cloned the repo, run `git checkout -- requirements.txt` in the package folder.
> 2. Stop it from coming back. Either upgrade the plugin (`sf plugins install @salesforce/plugin-data-code-extension`, 2.0.1 or later), or reinstall the lab tools from the repository root with `uv pip install -r requirements-dev.txt`, which pins pipreqs below 0.6.
> 3. Run `scan` and `zip` again. Zip must print `Skipping dependency archive: requirements.txt is missing or empty`.

## Step 3: Deploy

🔧 **Technical:** the same for any Code Extension function. 📄 The name and description are yours.

macOS:

```bash
sf data-code-extension function deploy \
  --name ACME_FAQ_Chunking \
  --package-version 1.0.0 \
  --description "One chunk per FAQ for the Acme travel and expense policy" \
  --package-dir ./payload \
  --target-org byoc-org \
  --cpu-size Standard_L
```

Windows:

```powershell
sf data-code-extension function deploy --name ACME_FAQ_Chunking --package-version 1.0.0 --description "One chunk per FAQ for the Acme travel and expense policy" --package-dir .\payload --target-org byoc-org --cpu-size Standard_L
```

`deploy` reads the function's signature and registers it for **Search Index - Chunking**. It waits until the deployment shows `Deployed`, which can take a few minutes. `--cpu-size` takes the same `Standard_*` values as scripts (see [use case 1](../../patient-xml-transform/docs/05-package-and-deploy.md#flags)). The chunking work here is tiny, so `Standard_L` is enough.

Check it in **Data Cloud Setup → Developer Tools → Code Extension → ACME_FAQ_Chunking**. **Code Type** must be **Function**, and **Deployment Status** must reach **Deployed**:

![The ACME_FAQ_Chunking Code Extension: Code Type Function, Deployment Status In Progress, Compute Size Standard - 2X-Large](images/06-code-extension-details.png)

The screenshot was taken while the deployment was still **In Progress**, with the default size (**Standard - 2X-Large**). Wait for **Deployed** before step 6. With `Standard_L` it shows **Standard - Large**. We blurred the user name.

### Deploy from the UI instead

You can also upload `deployment.zip` by hand: **Data Cloud Setup → Developer Tools → Code Extension → New**. Fill in **Deployment Name** and **Description**, then choose **Programming Language: Python**, **Code Type: Function**, **Use in Feature: Search Index - Chunking** and a **Compute Size**. Upload the zip with **File Upload**, then click **Submit Code**. Keep the window open until it closes on its own.

Official references: [Deploy a custom function](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-custom-function.html) · [Code Extension limits](https://help.salesforce.com/s/articleView?id=data.c360_a_limits_and_guidelines.htm&type=5). A function run is **cancelled after 5 minutes**, and the zipped package must be under **5 GB**.

> **You may face:** `Function signature does not match a supported type. Use SearchIndexChunkingV1Request and SearchIndexChunkingV1Response in the function signature.` The `function(...)` definition was changed. Restore the exact parameter and return types.
>
> **You may face:** `Expected --cpu-size=CPU_L to be one of: Standard_L, …`. Plugin 2.0.0 renamed the sizes. Use `Standard_L`.
>
> **You may face:** `DeploymentExists`. A Code Extension with that name already exists. Deploy under a new name (for example `ACME_FAQ_Chunking_v2`), or delete the old one first ([cleanup](06-use-in-search-index.md#cleanup)).

---

[← 4. Run locally](04-run-locally.md) · Next: [6. Use it in a search index →](06-use-in-search-index.md)
