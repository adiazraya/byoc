-- Latest 100 log lines of one batch data transform or search index. Replace 'MyTransformName' with its name (Data Transforms list, or the search index name).
SELECT "Timestamp__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "ProcessDefinitionName__c" = 'MyTransformName'
ORDER BY "Timestamp__c" DESC
LIMIT 100;
