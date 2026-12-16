-- Latest 100 log lines of one Code Extension package. Replace 'my_custom_code' with the --name you deployed with.
SELECT "Timestamp__c", "Message__c", "ProcessDefinitionName__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'my_custom_code'
ORDER BY "Timestamp__c" DESC
LIMIT 100;
