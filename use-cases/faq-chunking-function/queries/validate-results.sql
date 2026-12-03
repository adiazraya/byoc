-- Validation queries for use case 3: FAQ chunking function.
-- Run them in Data 360 -> Query Editor, in the default data space.
-- They return counts and log lines only, never the document text.

-- 1. Latest log lines of the chunking function (newest first).
--    Expect pairs like "Received N input fragments to chunk" / "Generated 21 chunks from N fragments".
--    Replace ACME_FAQ_Chunking if you deployed with a different --name.
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'ACME_FAQ_Chunking'
ORDER BY "Timestamp__c" DESC
LIMIT 50;

-- 2. Count the chunks produced by the Code Extension search index. Expected: 21.
--    Replace <Chunk_DMO_Name> with the "Chunk Data Model Object" name shown on your
--    search index record (step 6). Check its exact API name in Data Explorer first.
-- SELECT COUNT(*) AS chunks FROM "<Chunk_DMO_Name>";
