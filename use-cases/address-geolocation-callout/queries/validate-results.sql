-- Validation queries for use case 2: address geolocation.
-- Run them in Data 360 -> Query Editor, in the data space that holds the DLOs (default).
-- They return counts and statuses only, never addresses or coordinates.

-- 1. The source should hold 12 policyholders.
SELECT COUNT(*) AS policyholders
FROM "Policyholders__dll";

-- 2. After the transform runs, the target should hold 12 rows (one per policyholder).
SELECT COUNT(*) AS geocoded
FROM "Policyholder_Geocoded__dll";

-- 3. Status breakdown. Expected: OK = 12.
--    Any CALLOUT_EXCEPTION in the deployed run points at the org callout setup (step 4).
SELECT "GeocodeStatus__c", COUNT(*) AS policyholders
FROM "Policyholder_Geocoded__dll"
GROUP BY "GeocodeStatus__c"
ORDER BY "GeocodeStatus__c";

-- 4. Sanity check: an OK row must have coordinates. Expected: 0.
SELECT COUNT(*) AS ok_without_coordinates
FROM "Policyholder_Geocoded__dll"
WHERE "GeocodeStatus__c" = 'OK'
  AND ("Latitude__c" IS NULL OR "Longitude__c" IS NULL);

-- 5. Latest log lines for the transform (newest first).
--    Replace geolocation_callout_demo if you deployed with a different --name.
SELECT "Timestamp__c", "Message__c"
FROM "DataCustomCodeLogs__dll"
WHERE "DataCustomCodeName__c" = 'geolocation_callout_demo'
ORDER BY "Timestamp__c" DESC
LIMIT 100;
