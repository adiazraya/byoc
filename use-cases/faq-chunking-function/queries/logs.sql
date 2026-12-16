-- Log queries for use case 3: FAQ chunking function (function).
-- Run them in Data 360 -> Query Editor (workspace -> Data Lake Objects -> DataCustomCodeLogs).
-- The logs DLO is org-wide and lives in the default data space. Logs can take up to about 10 minutes to appear.
-- Pre-filled with this use case's package name, 'ACME_FAQ_Chunking' (the --name of the deploy command).
-- Change it if you deployed with a different --name. More queries: queries/monitoring/ at the repository root.

-- 1. Latest 100 log lines of this package, newest first.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'ACME_FAQ_Chunking'
ORDER BY "Timestamp__c" DESC
LIMIT 100;

-- 2. The one line that names the error of a failed run ("Failed to startup: ..."), newest first.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'ACME_FAQ_Chunking'
  AND "Message__c" LIKE 'Failed to startup%'
ORDER BY "Timestamp__c" DESC
LIMIT 20;

-- 3. One whole run, oldest first, so it reads in order.
--    Replace the zero UUID with an ExecutionId__c value from query 1 or 2.
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "ExecutionId__c" = '00000000-0000-0000-0000-000000000000'
ORDER BY "Timestamp__c" ASC;

-- 4. Latest 100 lines of one search index (ProcessDefinitionName__c).
--    Replace '<search index name>' with the name of the search index that uses the function, the one you created in step 6, Step 1 (Data 360 -> Search Indexes). A function has no data transform, so filter by package name (query 1) unless you need one index.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "ProcessDefinitionName__c" = '<search index name>'
ORDER BY "Timestamp__c" DESC
LIMIT 100;
