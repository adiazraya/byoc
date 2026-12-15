# 3. Prepare the data: upload the FAQ document

**Use case 3: FAQ chunking (function)** · [All use cases](../../../README.md#part-2-use-cases)

[← 2. Authorize your org](../../../docs/02-authorize-org.md) · Next: [4. Run locally →](04-run-locally.md)

> **How to read the labels in this lab**
>
> - 🔧 **Technical:** the same for **any** Code Extension. Reuse it as it is in your own example.
> - 📄 **Use case:** specific to this FAQ chunking example. Replace it with your own document and logic.

This use case is **different from use cases 1 and 2**. They were **scripts**: batch data transforms that read one DLO and write another. This one is a **function**: Data 360 calls it from inside a **search index**, to decide how a document is cut into chunks for search and AI retrieval (agents, retrievers, Prompt Builder).

| | Scripts (use cases 1, 2) | Function (this use case) |
|---|---|---|
| What runs it | A batch data transform you **Run Now** or schedule | The **search index** pipeline, when it indexes content |
| Input | `client.read_dlo(...)`: a whole DLO | A `SearchIndexChunkingV1Request`: the text fragments of a document |
| Output | `client.write_to_dlo(...)`: rows in a target DLO | A `SearchIndexChunkingV1Response`: the list of chunks |
| You create | Source and target DLOs | **No DLOs.** The data library and search index create their own objects |
| Local test | `script run` against your org | `function run --test-with tests/test.json`, offline |
| Init / deploy | `script init` / `script deploy` | `function init` / `function deploy` |

Official reference: [Use Custom Functions in Data 360](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/use-custom-function.html).

---

## The use case

📄 **Use case:** specific to the FAQ example. Replace it in your own.

Companies keep hundreds of FAQ documents: policy guides, claims procedures, compliance FAQs. When those documents ground an agent, **each FAQ should be one complete chunk**: one question and its full answer. The built-in chunking splits by size, so chunks break mid-sentence, mix unrelated FAQs, and the agent answers inconsistently or slowly.

The function ([`payload/entrypoint.py`](../payload/entrypoint.py)):

1. Groups the incoming text fragments back into whole documents, using `FilePath__c` from the fragment metadata.
2. Strips the "Document for internal use only…" footer.
3. Splits the text on `FAQ <number>.` markers. The table of contents before the first FAQ and the section headers between FAQs are dropped. Any other text stays with the FAQ it belongs to.
4. Returns **one chunk per FAQ**. Each chunk's **citations** carry the FAQ number, the question and the source file's fields.

The sample document [`data/FAQ-Corporate-Travel-Expense-Policy-Demo.pdf`](../data/FAQ-Corporate-Travel-Expense-Policy-Demo.pdf) is a 5-page travel and expense policy for a **fictional company (Acme Corp)**, with **21 FAQs** (101–112 and 201–209).

---

## Step 1: Upload the PDF to a data library

📄 **Use case:** the document is specific; uploading a file to a data library is 🔧.

1. In **Setup**, Quick Find **Agentforce Data Library**, then click **New Library**.
2. Fill in the form:
   - **Select a Data Space:** **`default`**.
   - **Name:** for example **ACME Policy Document**. The **API Name** becomes `ACME_Policy_Document`.
   - **Description** (required): for example *ACME policy documentation*. It describes how agents should use the library.
3. **Library type: choose Enterprise Library** (supports up to 1000 files), **not** Express Library. This lab was tested with the Enterprise type.
4. Leave **Use Intelligent Context to process content, extract text, tables, images and structures from files** switched **on**.

   ![The New Library form: data space default, name ACME Policy Document, description, Library type Enterprise Library selected, Intelligent Context on, and the Files section with Upload Files](images/03-new-library.png)

5. In **Files**, click **Upload Files**, select `use-cases/faq-chunking-function/data/FAQ-Corporate-Travel-Expense-Policy-Demo.pdf`, then click **Save**. A library's data source can't be changed later.
6. Wait until **Status** shows **Ready**. The library works through its own steps: creating data lake objects, mapping them to data model objects, creating a search index, indexing the files, and building a retriever.

![The data library ACME Policy Document in data space default, status Ready, with every setup step completed](images/03-data-library.png)

The library needs at least one active Salesforce CRM connector in Data 360. PDF uploads can be up to 100 MB.

> **What the data library created.** You didn't create any DLO by hand. The library created the **unstructured** data lake and data model objects for files, plus a default search index and a retriever. In the next step you look at the chunks that the **default** chunking produced. In [step 6](06-use-in-search-index.md) you create a second search index on the same content, with **your** function doing the chunking.

## Step 2: See the problem with the default chunking

📄 **Use case:** specific to the FAQ example.

**Wait for the search index to finish first.** Chunks appear in Data Explorer only once the library's search index has indexed the file, and that can take several minutes after the upload. Until then, the chunk object is missing or empty.

1. In Data 360, open **Search Indexes** and open the index the library created. It's usually under **More**. Wait until **Search Index Last Run Status** shows **Ready**: reload the page from time to time. On the library page, every step must be checked, including **Indexing files** and **Building a retriever from the search index** (see the screenshot in Step 1).
2. In its chunking configuration, the **pdf** row uses a built-in strategy, here **Section Aware Chunking** with **Max Tokens: 512**:

![A search index with default chunking: the pdf row uses Section Aware Chunking, Max Tokens 512](images/03-default-chunking-index.png)

3. Note the **Chunk Data Model Object** name shown on the search index record.
4. Only once the index is **Ready**, open **Data Explorer**, select the data space **`default`**, the object type **Data Model Object**, and that chunk DMO:

![Data Explorer showing the default chunks: 5 chunks that start mid-sentence and mix several FAQs](images/03-default-chunks.png)

The whole document became **5 chunks**. They start mid-sentence ("where possible. The full statement balance…"), mix several FAQs, and the first chunk is mostly the table of contents. An agent grounded on this retrieves fragments of answers.

**Your goal:** 21 chunks, each one exactly one FAQ.

> **You may face:** no chunk object to select in Data Explorer, or one with no rows. Indexing hasn't finished yet. Wait until the search index's **Search Index Last Run Status** shows **Ready**, then click the refresh icon in Data Explorer.
>
> If you see a different number of default chunks, that's fine. The exact count depends on the strategy and token settings. What matters is that the chunks don't match the FAQ boundaries.

## Check before you continue

🔧 **Technical:** the same for any Code Extension function.

- The data library shows **Status: Ready**, and was created as an **Enterprise Library**.
- The library's search index shows **Search Index Last Run Status: Ready**.
- You found the default index's **Chunk Data Model Object** and its chunks in Data Explorer.

You don't need anything else in the org to run the function locally. The next step runs it on your laptop against a saved copy of the document's text.

---

[← 2. Authorize your org](../../../docs/02-authorize-org.md) · Next: [4. Run locally →](04-run-locally.md)
