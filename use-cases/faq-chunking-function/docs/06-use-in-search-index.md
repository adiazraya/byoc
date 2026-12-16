# 6. Use the function in a search index

**Use case 3: FAQ chunking (function)** · [All use cases](../../../README.md#part-2-use-cases)

[← 5. Package and deploy](05-package-and-deploy.md) · Next: [Troubleshooting →](../../../docs/troubleshooting.md)

> **Labels:** 🔧 **Technical** = the same for any Code Extension. 📄 **Use case** = specific to the FAQ example. See [step 3](03-prepare-data.md) for the full legend.

A deployed function does nothing on its own. It runs when a **search index** uses it as its chunking strategy. Here you create a second search index on the same uploaded PDF, with **Code Extension** chunking, and compare its chunks with the default ones from step 3.

**Before you start:**
- `ACME_FAQ_Chunking` shows **Deployment Status: Deployed** ([step 5](05-package-and-deploy.md#step-3-deploy)).
- The PDF is uploaded and the data library is **Ready** ([step 3](03-prepare-data.md#step-1-upload-the-pdf-to-a-data-library)). Chunking runs only on content that already exists in the source.

## Step 1: Create the search index

🔧 **Technical:** the same for any chunking function.

1. In Data 360, open **Search Indexes** (it may be under **More**), then click **New**.
2. Choose **Advanced Setup**, then **Next**.
3. **Search Type:** **Vector Search**. Choose the **`default`** data space, and as the source object the **file data model object** that the data library created (the one the default index uses). Click **Next**.
4. In the chunking step, set the strategy to **Code Extension** and select the function **ACME_FAQ_Chunking**. Depending on the source, this setting appears in one of two places:
   - **Per file type**, as in the screenshot below: in the **pdf** row, set the chunking strategy to **Code Extension**, with the function name **ACME_FAQ_Chunking**.
   - **Per field**: under **Select Fields To Chunk**, click **Manage Fields**, select the field, then set **Chunking Strategy: Code Extension** and **Function Name: ACME_FAQ_Chunking**.
5. Click **Save** on the chunking settings, then **Next**. Keep the embedding model (for example **E5 Large V2 Embedding Model**) and the filtering defaults.
6. Name the index, for example **Code_Extension_Chunking_ACME**, and click **Save**. This can take several minutes, so stay on the page until it finishes.

![The search index Code_Extension_Chunking_ACME: the pdf row uses Code Extension with Function Name ACME_FAQ_Chunking](images/06-code-extension-index.png)

7. Reload the search index record until **Search Index Last Run Status** shows **Ready**.

Official reference: [Use a Code Extension Chunking Function in a Search Index](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-chunking-in-search-index.html).

## Step 2: Verify the chunks

📄 **Use case:** the expected result is specific to the FAQ example.

1. On the new search index record, note the **Chunk Data Model Object** name.
2. Open **Data Explorer**, select the data space **`default`**, the object type **Data Model Object**, and that chunk DMO.

![Data Explorer showing the Code Extension chunks: each row is one FAQ, starting with "FAQ 1xx." or "FAQ 2xx."](images/06-faq-chunks.png)

| Check | Expected |
|---|---|
| Number of chunks | **21**, one per FAQ |
| Each chunk starts with | `FAQ <number>.` followed by the question |
| **Chunk Sequence** | 1 to 21 |
| Table of contents, section headers, footer | Not in any chunk |

Compare with the **5** chunks of the default index in [step 3](03-prepare-data.md#step-2-see-the-problem-with-the-default-chunking): same document, but now every chunk is a complete FAQ that an agent can quote on its own.

Official reference: [Verify Custom Chunking Results](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/verify-chunking-results.html).

## Step 3: Read the logs

🔧 **Technical:** the same for any Code Extension.

Each call to the function logs two lines, the number of input fragments and the number of chunks it generated, to the same `DataCustomCodeLogs__dll` as scripts. In **Query Editor**:

```sql
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'ACME_FAQ_Chunking'
ORDER BY "Timestamp__c" DESC
LIMIT 50;
```

Look for `Generated 21 chunks from … fragments`. A chunking function sees the document's **content**, so never log the text itself: the logs DLO isn't covered by data governance.

**Shortcut:** from the repository root, `./logs.sh <name> byoc-org` (macOS) or `.\logs.ps1 -Name <name> -OrgAlias byoc-org` (Windows) shows the latest run's log without the filler lines. Add `--errors` / `-ErrorsOnly` to see only errors. More options, and how to read a traceback, are in [debugging.md](../../../docs/debugging.md).

**Ready-made queries:** this use case's [`queries/logs.sql`](../queries/logs.sql) has the log queries set to its package name. For Run History, all the log fields and consumption, see [monitoring.md](../../../docs/monitoring.md).

## Errors you may hit

🔧 **Technical:** the same for any Code Extension function.

> **You may face:** **Code Extension** isn't offered as a chunking strategy, or **ACME_FAQ_Chunking** isn't in the function list. The deployment isn't **Deployed** yet, or it wasn't deployed as a **Search Index - Chunking** function. Wait for **Deployed** in the Code Extension list. If it's there and still missing, redeploy with `function deploy` and check the signature.
>
> **You may face:** the search index is **Ready** but has **no chunks**. The source has no content: the PDF didn't upload or ingest. Check the data library's file list and status, then rebuild the index.
>
> **You may face:** only a few large chunks, like the default index. The PDF row still uses a built-in strategy, or you're looking at the default index's chunk DMO. Check the new index's chunking settings and its own **Chunk Data Model Object** name.
>
> **You may face:** the index run fails, and the logs show a timeout. A function run is cancelled after **5 minutes**. This function is fast. If yours is slow, simplify the logic, or check for loops over large documents.

## Cleanup

🔧 **Technical:** the same for any Code Extension.

1. Delete the search index **Code_Extension_Chunking_ACME**. Delete it first: the Code Extension can't be deleted while a search index uses it.
2. In **Data Cloud Setup → Developer Tools → Code Extension**, delete **ACME_FAQ_Chunking**. You can't undo this.
3. Optionally, delete the data library **ACME Policy Document**, which also removes its own index, retriever and objects.

---

[← 5. Package and deploy](05-package-and-deploy.md) · Next: [Troubleshooting →](../../../docs/troubleshooting.md)
