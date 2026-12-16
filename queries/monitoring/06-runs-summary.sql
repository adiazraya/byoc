-- EXPERIMENTAL (not run yet): one row per run (first and last log time, number of lines), newest first. No placeholder.
SELECT "ExecutionId__c", "DataCustomCodeName__c",
       MIN("Timestamp__c") AS first_log,
       MAX("Timestamp__c") AS last_log,
       COUNT(*) AS log_lines
FROM "DataCustomCodeLogs__dll"
GROUP BY "ExecutionId__c", "DataCustomCodeName__c"
ORDER BY first_log DESC
LIMIT 50;
