from pyspark.sql.functions import col, to_timestamp
from pyspark.sql.types import (
    StructType,
    StructField,
    StringType,
    IntegerType,
)
import xml.etree.ElementTree as ET
from datetime import date, datetime

from datacustomcode.client import Client
from datacustomcode.io.writer.base import WriteMode


# Sub use case 1b: DMO -> DMO. Read and write must be the same layer (both DMOs here).
# The output DMO is created by the data transform from the "dataObjects" schema in
# payload/config.json, so its fields must match the columns this script writes (lowercase).
SOURCE_DMO = "Patients_Raw_XML__dlm"
TARGET_DMO = "Patients_Enriched_DMO__dlm"
# Key qualifier of the output DMO: a new output DMO needs a key-qualifier column that the
# primary key points to (config.json: "keyQualifierFieldName": "kq_patient_id__c").
# Without it, creating the data transform fails with "keyQualifierName cannot be null".
KEY_QUALIFIER_VALUE = "Patients_Raw_XML"


VACCINE_CORRECTIONS = {
    "cominarty": "Comirnaty",
    "cominaty": "Comirnaty",
    "comirnaty": "Comirnaty",
    "jansenn": "Janssen",
    "janssen": "Janssen",
    "hpv": "HPV Vaccine",
    "hpv vaccine": "HPV Vaccine",
    "hp vaccinne": "HPV Vaccine",
    "covishield": "Covishield",
    "covaxin": "Covaxin",
    "moderna": "Moderna",
    "pfizer": "Pfizer",
    "spikevax": "Spikevax",
}


def standardize_vaccine_name(raw_name: str) -> str:
    if not raw_name:
        return ""
    key = raw_name.strip().lower()
    if key in VACCINE_CORRECTIONS:
        return VACCINE_CORRECTIONS[key]
    return raw_name.strip().title()


def compute_age(dob_str: str):
    """Derive age in whole years from an ISO date-of-birth string."""
    if not dob_str:
        return None
    try:
        dob = datetime.strptime(dob_str.strip(), "%Y-%m-%d").date()
    except Exception:
        return None
    today = date.today()
    return today.year - dob.year - (
        (today.month, today.day) < (dob.month, dob.day)
    )


def parse_patients(xml_str: str):
    """Parse one raw XML blob into a list of flat patient dicts."""
    results = []
    if not xml_str:
        return results

    try:
        root = ET.fromstring(xml_str)
    except Exception:
        return results

    for patient in root.findall(".//Patient"):
        name = (patient.findtext("Name") or "").strip()
        patient_id = (patient.findtext("PatientId") or "").strip()
        dob = (patient.findtext("DateOfBirth") or "").strip()

        vaccines, dates = [], []
        for vacc in patient.findall(".//Vaccination"):
            vname = (vacc.findtext("Vaccine") or "").strip()
            vdate = (vacc.findtext("Date") or "").strip()
            if vname:
                vaccines.append(standardize_vaccine_name(vname))
            if vdate:
                dates.append(vdate)

        # Parse the various date formats and keep the most recent shot.
        latest_date_iso = ""
        parsed_dates = []
        for d in dates:
            for fmt in ("%Y-%m-%d", "%d/%m/%Y", "%Y/%m/%d", "%d-%m-%Y", "%d-%b-%Y"):
                try:
                    parsed_dates.append(datetime.strptime(d.strip(), fmt))
                    break
                except Exception:
                    continue
        if parsed_dates:
            latest_date_iso = max(parsed_dates).strftime("%Y-%m-%d")

        has_covid = any("covid" in v.lower() for v in vaccines)

        results.append({
            "patient_id__c": patient_id or None,
            "name__c": name or None,
            "age__c": compute_age(dob),
            "vaccines_received__c": ", ".join(vaccines) if vaccines else None,
            "most_recent_vaccination_date__c": latest_date_iso or None,
            "has_covid_vaccine__c": "Yes" if has_covid else "No",
            "kq_patient_id__c": KEY_QUALIFIER_VALUE,
        })

    return results


def main():
    client = Client()

    df = client.read_dmo(SOURCE_DMO)
    # Normalize column names to lowercase. The local run returns them lowercase,
    # but the Data 360 runtime keeps the object's original case (e.g. RawXml__c),
    # so without this, row["policyholderid__c"] works locally and fails when deployed.
    df = df.toDF(*[c.lower() for c in df.columns])
    spark = df.sparkSession

    # Parse each XML blob on the driver with plain Python (no UDF), flattening
    # every clinic batch into one record per patient.
    output_rows = []
    for row in df.select("rawxml__c").collect():
        output_rows.extend(parse_patients(row["rawxml__c"]))

    if not output_rows:
        return

    # Columns match the Patients_Enriched_DMO__dlm schema declared in config.json "dataObjects".
    schema = StructType([
        StructField("patient_id__c", StringType(), True),
        StructField("name__c", StringType(), True),
        StructField("age__c", IntegerType(), True),
        StructField("vaccines_received__c", StringType(), True),
        StructField("most_recent_vaccination_date__c", StringType(), True),
        StructField("has_covid_vaccine__c", StringType(), True),
        StructField("kq_patient_id__c", StringType(), True),
    ])

    df_parsed = spark.createDataFrame(output_rows, schema=schema)

    # DMO schemas have no "date" type (text, email, dateTime, number, boolean),
    # so the vaccination date is written as a timestamp for the dateTime field.
    df_parsed = df_parsed.withColumn(
        "most_recent_vaccination_date__c",
        to_timestamp(col("most_recent_vaccination_date__c"), "yyyy-MM-dd"),
    )

    client.write_to_dmo(TARGET_DMO, df_parsed, write_mode=WriteMode.OVERWRITE)


if __name__ == "__main__":
    main()
