-- Every log line written in the last 60 minutes, across all Code Extensions. No placeholder.
-- Official example. Through the Query API (sf api request rest / logs.sh) TIMESTAMPADD was rejected
-- ("function TIMESTAMPADD does not exist"); if Query Editor rejects it too, use this filter instead:
--   WHERE "Timestamp__c" >= CURRENT_TIMESTAMP - INTERVAL '1' HOUR
SELECT "Timestamp__c", "DataCustomCodeName__c", "Message__c", "ExecutionId__c"
FROM "DataCustomCodeLogs__dll"
WHERE "Timestamp__c" >= TIMESTAMPADD('minute', -60, CURRENT_TIMESTAMP)
ORDER BY "Timestamp__c" DESC;
