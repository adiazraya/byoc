-- Log queries for sub use case 1b: DMO -> DMO.
-- Run them in Data 360 -> Query Editor (workspace -> Data Lake Objects -> DataCustomCodeLogs).
-- Pre-filled with this sub use case's package name, 'Patient_Data_Transformer_DMO' (the --name of the deploy command).

-- 1. Latest 100 log lines of this package, newest first.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'Patient_Data_Transformer_DMO'
ORDER BY "Timestamp__c" DESC
LIMIT 100;

-- 2. The one line that names the error of a failed run, newest first.
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'Patient_Data_Transformer_DMO'
  AND "Message__c" LIKE 'Failed to startup%'
ORDER BY "Timestamp__c" DESC
LIMIT 20;

-- 3. One whole run, oldest first. Replace the zero UUID with an ExecutionId__c value from query 1 or 2.
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "ExecutionId__c" = '00000000-0000-0000-0000-000000000000'
ORDER BY "Timestamp__c" ASC;
