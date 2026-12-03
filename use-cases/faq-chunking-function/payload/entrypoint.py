# Note: This code is an AI-assisted example. It is intended as a starting point —
# review carefully and adapt to your specific requirements before using in production.

import logging
import re
import sys

from datacustomcode.function import Runtime
from datacustomcode.function.feature_types.chunking import (
    ChunkType,
    SearchIndexChunkingV1Output,
    SearchIndexChunkingV1Request,
    SearchIndexChunkingV1Response,
)

logger = logging.getLogger(__name__)
logging.basicConfig(level=logging.INFO, stream=sys.stdout)

_FAQ_SPLIT = re.compile(
    r"(?=FAQ\s+\d+[\.\s])"
    r"|(?<=\s)(?<!FAQ )(?=\d{1,2}\.\s+[A-Z][a-z])"
)
# Matches "Document for internal use only..." footers to end of text
_FOOTER = re.compile(r"\s*Document for internal use only\..*$", re.DOTALL | re.IGNORECASE)
# Matches section header lines like "1. General travel..." or "2. Reimbursement..."
_SECTION_HEADER = re.compile(r"^\d+\.\s+[A-Z]")


def _strip_footer(text: str) -> str:
    return _FOOTER.sub("", text).strip()


def _normalize(text: str) -> str:
    """Collapse all whitespace runs (incl. newlines) to single spaces."""
    return " ".join(text.split())


def _extract_faq_meta(block: str) -> tuple[str | None, str | None]:
    """Return (faq_number, faq_question) — question captured up to the first '?'."""
    match = re.match(r"^FAQ\s+(\d+)[.\s]+(.+?\?)", block)
    if match:
        return match.group(1), match.group(2)
    # Fallback: header with no question mark (e.g. FAQ 110 is a statement)
    m2 = re.match(r"^FAQ\s+(\d+)[.\s]+(.*)", block)
    if m2:
        return m2.group(1), m2.group(2).strip()
    return None, None


def _reassemble(fragments: list[str]) -> str:
    """Rejoin pre-chunked fragments into continuous text. """
    return " ".join(f.strip() for f in fragments if f and f.strip())


def function(
    request: SearchIndexChunkingV1Request, runtime: Runtime
) -> SearchIndexChunkingV1Response:
    logger.info("Received %d input fragments to chunk", len(request.input))

    # Group incoming fragments back into their source documents (in arrival
    # order), so we can reassemble and split per whole document. If we instead
    # chunked each fragment independently, every FAQ that straddles a fragment
    # boundary would lose its answer — the answer body arrives in the NEXT
    # fragment with no "FAQ nnn" marker and gets dropped.
    docs_by_source: dict[str, dict] = {}
    source_order: list[str] = []
    for doc in request.input:
        source_key = "__default__"
        metadata = doc.metadata
        if metadata and metadata.source_dmo_fields:
            source_key = str(
                metadata.source_dmo_fields.get("FilePath__c")
                or metadata.source_dmo_fields.get("RecordId__c")
                or "__default__"
            )
        if source_key not in docs_by_source:
            docs_by_source[source_key] = {"fragments": [], "metadata": metadata}
            source_order.append(source_key)
        docs_by_source[source_key]["fragments"].append(doc.text or "")

    chunks = []
    seq_no = 1

    for source_key in source_order:
        entry = docs_by_source[source_key]
        metadata = entry["metadata"]
        text = _strip_footer(_reassemble(entry["fragments"]))  # whole doc, footer stripped

        raw_blocks = [b.strip() for b in _FAQ_SPLIT.split(text) if b.strip()]

        # Decide what each raw block is. The invariant for this feature: once we
        # are inside a FAQ, any block that is NOT a new FAQ marker is answer
        # continuation and must be KEPT. The only blocks we drop are (a) the
        # table-of-contents preamble before the first FAQ, and (b) a section
        # header that introduces the next section — i.e. a _SECTION_HEADER block
        # whose following block is itself a FAQ marker.
        merged_blocks = []
        for i, block in enumerate(raw_blocks):
            next_block = raw_blocks[i + 1] if i + 1 < len(raw_blocks) else ""
            is_faq = bool(re.match(r"^FAQ\s+\d+", block))
            is_section_header = bool(_SECTION_HEADER.match(block))
            next_is_faq = bool(re.match(r"^FAQ\s+\d+", next_block))

            if is_faq:
                merged_blocks.append(block)
            elif not merged_blocks:
                continue  # drop table-of-contents preamble before the first FAQ
            elif is_section_header and next_is_faq:
                continue  # drop a section header that introduces the next section
            else:
                merged_blocks[-1] = merged_blocks[-1] + " " + block

        for block in merged_blocks:
            # Collapse whitespace (incl. the newlines carried in from the PDF
            # text extraction) so each stored chunk is clean single-spaced prose.
            block = _normalize(block)
            faq_number, faq_question = _extract_faq_meta(block)

            citations = {"source": source_key}
            if faq_number:
                citations["faq_number"] = faq_number
            if faq_question:
                citations["faq_question"] = faq_question
            if metadata and metadata.source_dmo_fields:
                for key, value in metadata.source_dmo_fields.items():
                    citations[key] = str(value)

            chunks.append(
                SearchIndexChunkingV1Output(
                    chunk_type=ChunkType.TEXT,
                    text=block,
                    seq_no=seq_no,
                    citations=citations,
                )
            )
            seq_no += 1

    logger.info("Generated %d chunks from %d fragments", len(chunks), len(request.input))
    return SearchIndexChunkingV1Response(output=chunks)
