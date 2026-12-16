-- EXPERIMENTAL (not run yet): latest 100 lines that mention an error or exception, across all Code Extensions. No placeholder.
SELECT "Timestamp__c", "DataCustomCodeName__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE LOWER("Message__c") LIKE '%error%'
   OR LOWER("Message__c") LIKE '%exception%'
ORDER BY "Timestamp__c" DESC
LIMIT 100;
