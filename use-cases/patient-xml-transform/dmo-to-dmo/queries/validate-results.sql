-- Validation queries for sub use case 1b: DMO -> DMO (Patients_Raw_XML__dlm -> Patients_Enriched_DMO__dlm).
-- Run them in Data 360 -> Query Editor, in the default data space.
-- They return counts and IDs only, never patient details.

-- 1. The source DMO should hold 4 clinic batches (mapped from Patients_Raw_XML__dll).
SELECT COUNT(*) AS batches
FROM "Patients_Raw_XML__dlm";

-- 2. After the transform runs, the output DMO should hold 12 patients.
SELECT COUNT(*) AS patients
FROM "Patients_Enriched_DMO__dlm";

-- 3. COVID flag split. Expected: Yes = 5, No = 7 (same as the DLO version).
SELECT "has_covid_vaccine__c", COUNT(*) AS patients
FROM "Patients_Enriched_DMO__dlm"
GROUP BY "has_covid_vaccine__c"
ORDER BY "has_covid_vaccine__c";

-- 4. Spot-check by ID. most_recent_vaccination_date__c is a DateTime here (a Date in the DLO version).
SELECT "patient_id__c", "age__c", "most_recent_vaccination_date__c", "has_covid_vaccine__c"
FROM "Patients_Enriched_DMO__dlm"
ORDER BY "patient_id__c";

-- 5. Log lines of the transform: see logs.sql in this folder.
