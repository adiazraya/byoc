#!/usr/bin/env python3
"""
Address -> Geolocation via External Callout (Code Extension Script)

Use case: geocode each policyholder's mailing address to latitude/longitude
and store the coordinates. The geocoder (OpenStreetMap Nominatim) is registered
in Salesforce as a Named Credential, so this code calls it through a
``callout:`` URL and never sees the endpoint host or any credentials.

Logging rule: everything printed here lands in the DataCustomCodeLogs__dll DLO,
which data governance policies don't cover. So the script logs policyholder IDs,
counts and HTTP status codes only, never addresses or coordinates.
"""

import json
import logging
import time
import urllib.parse

from pyspark.sql.types import StringType, StructField, StructType

from datacustomcode.client import Client
from datacustomcode.io.writer.base import WriteMode
from datacustomcode.named_credential.types.http_method import HTTPMethod
from datacustomcode.named_credential.types.http_request_builder import (
    HTTPRequestBuilder,
)

logger = logging.getLogger(__name__)
logging.basicConfig(level=logging.INFO)

SOURCE_DLO = "Policyholders__dll"
TARGET_DLO = "Policyholder_Geocoded__dll"

# Named Credential in Setup that fronts OpenStreetMap Nominatim
# (URL https://nominatim.openstreetmap.org). Everything after the name is
# appended to the Named Credential's URL verbatim; this code never sees the host.
NAMED_CREDENTIAL = "geo_nominatim"

# Nominatim usage policy: at most 1 request per second, and identify the caller
# with a descriptive User-Agent. Honour both or the endpoint blocks you.
NOMINATIM_MIN_INTERVAL_SECONDS = 1.0
USER_AGENT = "SalesforceDataCloud-CodeExtension-Demo/1.0 (address-geolocation)"


def _build_address(row) -> str:
    """Join the available address parts into one geocodable line.

    Any part can be missing. A blank street or postal code is skipped, so the
    row still geocodes on what remains (for example city, state, country).
    Returns "" only when no part is usable, which the caller records as
    SKIPPED_NO_ADDRESS.
    """
    values = row.asDict()
    parts = [
        values.get("street__c"),
        values.get("city__c"),
        values.get("state__c"),
        values.get("postalcode__c"),
        values.get("country__c"),
    ]
    return ", ".join(
        str(p).strip() for p in parts if p is not None and str(p).strip()
    )


def _geocode(client, policyholder_id: str, address: str):
    """Geocode one address with a single callout on the driver.

    Returns ``(latitude, longitude, matched_address, status)`` as strings (the
    target DLO stores them as Text). On any failure the coordinates are None and
    the status carries the reason, so a bad row is recorded instead of aborting
    the run.
    """
    # GET /search?format=jsonv2&limit=1&q=<url-encoded address>. The query
    # varies per row, so the URL is rebuilt for every call.
    query = urllib.parse.urlencode({"format": "jsonv2", "limit": "1", "q": address})
    request = (
        HTTPRequestBuilder()
        .set_url(f"callout:{NAMED_CREDENTIAL}/search?{query}")
        .set_method(HTTPMethod.GET)
        .set_headers({"Accept": "application/json", "User-Agent": USER_AGENT})
        .set_response_timeout_seconds(30)
        .build()
    )

    # The callout can raise before any response exists: the Named Credential
    # may be missing or not permitted, or the network may fail. Catch it so one
    # bad row is recorded as CALLOUT_EXCEPTION instead of aborting the job.
    # For large datasets, use the per-row helper named_credential_request_col so
    # the calls fan out across Spark executors. This demo has 12 rows, so the
    # simpler driver-side call is enough.
    try:
        response = client.named_credential_request(request)
    except Exception as exc:
        logger.warning("[geo] %s: callout raised %s", policyholder_id, type(exc).__name__)
        return (None, None, None, "CALLOUT_EXCEPTION")

    if not response.is_success:
        logger.warning("[geo] %s: callout returned HTTP %s", policyholder_id, response.status_code)
        return (None, None, None, f"HTTP_{response.status_code}")

    try:
        results = json.loads(response.body) if response.body else []
    except (ValueError, TypeError):
        logger.warning("[geo] %s: response is not valid JSON", policyholder_id)
        return (None, None, None, "BAD_RESPONSE")

    if not results:
        return (None, None, None, "NO_MATCH")

    top = results[0]
    try:
        lat = str(float(top["lat"]))
        lon = str(float(top["lon"]))
    except (KeyError, ValueError, TypeError):
        logger.warning("[geo] %s: result has no valid lat/lon", policyholder_id)
        return (None, None, None, "BAD_RESPONSE")

    return (lat, lon, top.get("display_name"), "OK")


def main():
    client = Client()

    df = client.read_dlo(SOURCE_DLO)
    # Normalize column names to lowercase. The local run returns them lowercase,
    # but the Data 360 runtime keeps the DLO's original case (e.g. PolicyholderId__c),
    # so without this, row["policyholderid__c"] works locally and fails when deployed.
    df = df.toDF(*[c.lower() for c in df.columns])
    spark = df.sparkSession
    rows = df.collect()
    total = len(rows)
    logger.info("[geo] read %d policyholders from %s", total, SOURCE_DLO)

    out_rows = []
    status_counts = {}
    for i, row in enumerate(rows, start=1):
        policyholder_id = row["policyholderid__c"]
        address = _build_address(row)
        if not address:
            status = "SKIPPED_NO_ADDRESS"
            out_rows.append((policyholder_id, None, None, None, None, status))
        else:
            lat, lon, matched, status = _geocode(client, policyholder_id, address)
            out_rows.append((policyholder_id, address, lat, lon, matched, status))
            # Honour Nominatim's 1 request per second policy between calls.
            time.sleep(NOMINATIM_MIN_INTERVAL_SECONDS)
        status_counts[status] = status_counts.get(status, 0) + 1
        logger.info("[geo] row %d/%d %s -> %s", i, total, policyholder_id, status)

    logger.info("[geo] status breakdown: %s", status_counts)

    # Every target field is Text, so every column is a string.
    schema = StructType(
        [
            StructField("policyholderid__c", StringType(), False),
            StructField("fulladdress__c", StringType(), True),
            StructField("latitude__c", StringType(), True),
            StructField("longitude__c", StringType(), True),
            StructField("matchedaddress__c", StringType(), True),
            StructField("geocodestatus__c", StringType(), True),
        ]
    )
    out_df = spark.createDataFrame(out_rows, schema=schema)

    client.write_to_dlo(TARGET_DLO, out_df, write_mode=WriteMode.OVERWRITE)
    logger.info("[geo] wrote %d rows to %s", len(out_rows), TARGET_DLO)


if __name__ == "__main__":
    main()
