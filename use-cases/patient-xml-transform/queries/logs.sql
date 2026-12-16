-- Log queries for use case 1: patient vaccination XML (script).
-- Run them in Data 360 -> Query Editor (workspace -> Data Lake Objects -> DataCustomCodeLogs).
-- The logs DLO is org-wide and lives in the default data space. Logs can take up to about 10 minutes to appear.
-- Pre-filled with this use case's package name, 'Patient_Data_Transformer' (the --name of the deploy command).
-- Change it if you deployed with a different --name. More queries: queries/monitoring/ at the repository root.

-- 1. Latest 100 log lines of this package, newest first.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'Patient_Data_Transformer'
ORDER BY "Timestamp__c" DESC
LIMIT 100;

-- 2. The one line that names the error of a failed run ("Failed to startup: ..."), newest first.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'Patient_Data_Transformer'
  AND "Message__c" LIKE 'Failed to startup%'
ORDER BY "Timestamp__c" DESC
LIMIT 20;

-- 3. One whole run, oldest first, so it reads in order.
--    Replace the zero UUID with an ExecutionId__c value from query 1 or 2.
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "ExecutionId__c" = '00000000-0000-0000-0000-000000000000'
ORDER BY "Timestamp__c" ASC;

-- 4. Latest 100 lines of one data transform (ProcessDefinitionName__c).
--    Replace '<data transform name>' with the batch data transform's name, in Data 360 -> Data Transforms (step 5, Step 4). For a CLI deploy it's created with the --name, but check the list rather than assuming.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "ProcessDefinitionName__c" = '<data transform name>'
ORDER BY "Timestamp__c" DESC
LIMIT 100;
