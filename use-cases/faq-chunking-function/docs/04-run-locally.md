# 4. Run the function locally

**Use case 3: FAQ chunking (function)** · [All use cases](../../../README.md#part-2-use-cases)

[← 3. Prepare the data](03-prepare-data.md) · Next: [5. Package and deploy →](05-package-and-deploy.md)

> **Labels:** 🔧 **Technical** = the same for any Code Extension. 📄 **Use case** = specific to the FAQ example. See [step 3](03-prepare-data.md) for the full legend.

A function's local test doesn't read your org. You give it a **`test.json`** file holding the request Data 360 would send, and it prints the response. That makes it fast and repeatable: you can tune the chunking logic in seconds, without re-indexing anything.

## Step 1: Know what the function does

The function has a technical skeleton, which you reuse, and use-case logic, which you replace:

| Part of [`entrypoint.py`](../payload/entrypoint.py) | What it does | Label |
|---|---|---|
| `def function(request: SearchIndexChunkingV1Request, runtime: Runtime) -> SearchIndexChunkingV1Response` | The entry point Data 360 calls. The exact type names tell `deploy` that this is a **search index chunking** function | 🔧 (keep the signature exactly) |
| `request.input` | The text fragments, each with `text` and `metadata.source_dmo_fields` (for example `FilePath__c`) | 🔧 |
| Grouping fragments by `FilePath__c` | Rebuilds each whole document, so a FAQ split across two fragments keeps its full answer | 🔧 pattern |
| `_FOOTER`, `_FAQ_SPLIT`, `_SECTION_HEADER` regexes | Remove the footer, split on `FAQ <n>.`, drop the ToC and section headers | 📄 |
| `_extract_faq_meta()` | Pulls the FAQ number and question for the citations | 📄 |
| `SearchIndexChunkingV1Output(chunk_type=ChunkType.TEXT, text=…, seq_no=…, citations=…)` | One output chunk. `seq_no` starts at 1 and must be continuous and ordered | 🔧 |
| `logger.info(...)` with counts only | Logs how many fragments came in and how many chunks went out, never the text | 🔧 rule |

The package marker is different from a script's: `.datacustomcode_proj/sdk_config.json` says `"type": "function"`, and `payload/config.json` only names the entry point.

## Step 2: Run it

🔧 **Technical:** the same for any Code Extension function.

Enter the environment ([setup, Part B](../../../docs/01-setup.md#part-b-every-new-terminal)), then run from the **package folder**.

macOS:

```bash
cd byoc && source ./env.sh
cd use-cases/faq-chunking-function

sf data-code-extension function run \
  --entrypoint ./payload/entrypoint.py \
  --test-with ./payload/tests/test.json
```

Windows:

```powershell
cd byoc; . .\env.ps1
cd use-cases\faq-chunking-function

sf data-code-extension function run --entrypoint .\payload\entrypoint.py --test-with .\payload\tests\test.json
```

No `--target-org` is needed. A chunking function only needs an org if it calls an LLM or an external service.

Expected output:

```
INFO:entrypoint_module:Received 1 input fragments to chunk
INFO:entrypoint_module:Generated 21 chunks from 1 fragments
...
RESULT:
{
  "output": [
    {
      "text": "FAQ 101. What is the Corporate Travel & Expense policy at Acme Corp? The Corporate Travel & Expense policy is a company-wide framework …",
      "seq_no": 1,
      "chunk_type": "text",
      "citations": {
        "source": "FAQ – Corporate Travel & Expense Policy (Demo).pdf",
        "faq_number": "101",
        "faq_question": "What is the Corporate Travel & Expense policy at Acme Corp?",
        "FilePath__c": "FAQ – Corporate Travel & Expense Policy (Demo).pdf",
        ...
      }
    },
    ...
  ]
}
Data Code Extension run completed successfully!
```

You should get **21 chunks**, `seq_no` 1 to 21, one per FAQ (101–112, then 201–209). The only text dropped is the table of contents, the two section headers and the footer, about 5% of the words.

## What `test.json` is

🔧 **Technical:** the same for any Code Extension function.

[`payload/tests/test.json`](../payload/tests/test.json) mimics the request a search index sends:

```json
{
  "input": [
    {
      "text": "FAQ Table of Contents – Corporate Travel & Expense Policy … FAQ 101. What is …",
      "metadata": {
        "type": "text",
        "source_dmo_fields": {
          "FilePath__c": "FAQ – Corporate Travel & Expense Policy (Demo).pdf",
          "Size__c": "119194.0",
          "ContentType__c": "pdf",
          "LastModified__c": "2026-06-04T00:00:00.000000"
        }
      }
    }
  ]
}
```

Here the whole PDF text is in **one** fragment. In the real pipeline, Data 360 can send the document as **several fragments**. The function joins them back together by `FilePath__c` before splitting, so a FAQ that straddles two fragments still ends up in one chunk. To test that, split the `text` into two `input` items with the same `FilePath__c` and run again: you still get 21 chunks with the same boundaries. The only difference: the function joins fragments with a space, so a fragment boundary that falls **inside a word** leaves a space there (we saw `night ly` when we cut inside FAQ 106). Real fragments usually break between words.

## Lessons from the original kit

🔧 **Technical:** the same for any Code Extension.

The kit's function ran as published, so the code is unchanged. What we changed around it:

| What | Original | Here | Why |
|---|---|---|---|
| Kit's `deployment.zip` | Contained `__pycache__/entrypoint.cpython-311.pyc` | Not committed (`*.zip` is git-ignored) | Compiled bytecode doesn't belong in a deployment. Delete `payload/__pycache__` before you zip |
| Run commands | The screenshots show plugin "beta" warnings and SDK 5.0.0 | Plugin ≥ 2.0.0 and the current SDK | Function commands are no longer marked beta, and deploy uses the `Standard_*` compute sizes |
| PDF file name | `FAQ – Corporate Travel & Expense Policy (Demo).pdf` (spaces, en dash, `&`) | `FAQ-Corporate-Travel-Expense-Policy-Demo.pdf` in `data/` | Easier to type on every OS. The name only matters as a citation value: `test.json` keeps the original name, and the real pipeline uses whatever you upload |

## Known challenges

🔧 **Technical:** the same for any Code Extension.

> **You may face:** `Missing required flag test-with`. Unlike `script run`, `function run` needs `--test-with <path to test.json>`.
>
> **You may face:** `Generated 0 chunks`. The text in `test.json` has no `FAQ <number>.` markers, for example if you replaced it with another document. The splitting rules are specific to this FAQ format. Adapt `_FAQ_SPLIT` to your own document's structure.
>
> **You may face:** an error about the function's signature or types, for example from `deploy`. The parameter and return types must be exactly `SearchIndexChunkingV1Request` and `SearchIndexChunkingV1Response`. `deploy` reads them to decide the function is a **Search Index - Chunking** function.
>
> **You may face:** `PythonVersionMismatch` or `PackageNotInstalled`. The venv isn't active in this terminal. Run `source ./env.sh` / `. .\env.ps1` from the repository root.

Official reference: [Write a Custom Chunking Function](https://developer.salesforce.com/docs/data/data-cloud-code-ext/guide/write-custom-chunking-function.html).

---

[← 3. Prepare the data](03-prepare-data.md) · Next: [5. Package and deploy →](05-package-and-deploy.md)
