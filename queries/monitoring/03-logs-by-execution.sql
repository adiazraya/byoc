-- Every log line of one run, oldest first, so it reads in order. Replace the zero UUID with an ExecutionId__c value from query 01, 02 or 06.
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "ExecutionId__c" = '00000000-0000-0000-0000-000000000000'
ORDER BY "Timestamp__c" ASC;
