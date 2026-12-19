#!/usr/bin/env python3
"""Check saved PubMed and PMC XML files without accessing the network."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET


DEFAULT_SOURCE_DIR = Path(__file__).resolve().parents[1] / "data" / "raw" / "pubmed"
HTML_PREFIX = re.compile(
    rb"^\s*(?:(?:<\?xml\s+.*?\?>|<!--.*?-->)\s*)*"
    rb"(?:<!doctype\s+html\b|<html\b)",
    re.IGNORECASE | re.DOTALL,
)


def pubmed_ids(root):
    if root.tag != "PubmedArticleSet":
        return "unexpected_root", {}

    citations = [
        (article, pmid_path)
        for article_tag, pmid_path in (
            ("PubmedArticle", "MedlineCitation/PMID"),
            ("PubmedBookArticle", "BookDocument/PMID"),
        )
        for article in root.findall(article_tag)
    ]
    if not citations:
        return "missing_article", {}

    pmids = [article.findtext(path, "").strip() for article, path in citations]
    valid_pmids = [pmid for pmid in pmids if re.fullmatch(r"[1-9][0-9]*", pmid)]
    status = "valid" if len(valid_pmids) == len(pmids) else "missing_or_invalid_pmid"
    return status, {"pmid": sorted(set(valid_pmids))}


def jats_ids(article):
    ids = []
    for node in article.findall("front/article-meta/article-id"):
        id_type = node.get("pub-id-type", "").lower()
        value = (node.text or "").strip()
        if id_type in {"pmc", "pmcid"}:
            match = re.fullmatch(r"(?:PMC)?([1-9][0-9]*)", value, re.IGNORECASE)
            if match:
                ids.append(("pmcid", "PMC" + match[1]))
        elif id_type in {"pubmed", "pmid"} and re.fullmatch(r"[1-9][0-9]*", value):
            ids.append(("pmid", value))
        elif id_type == "doi" and re.fullmatch(r"10\.[0-9]+/\S+", value):
            ids.append(("doi", value))
    return ids


def pmc_ids(root):
    if root.tag == "article":
        articles = [root]
    elif root.tag == "pmc-articleset":
        articles = root.findall("article")
    else:
        return "unexpected_root", {}
    if not articles:
        return "missing_article", {}

    ids = {}
    status = "valid"
    for article in articles:
        article_ids = jats_ids(article)
        for name, value in article_ids:
            ids.setdefault(name, set()).add(value)
        body = article.find("body")
        if body is None or not any(text.strip() for text in body.itertext()):
            status = "missing_body"
        elif not article_ids and status == "valid":
            status = "missing_or_invalid_article_id"
    return status, {name: sorted(values) for name, values in ids.items()}


def inspect_xml(data, source_type):
    prefix = data[:4096].removeprefix(b"\xef\xbb\xbf")
    if HTML_PREFIX.match(prefix):
        return "html_response", {}
    if prefix.lstrip().startswith((b"{", b"[")):
        return "json_response", {}
    if not data.strip():
        return "empty_file", {}

    try:
        root = ET.fromstring(data)
    except (ET.ParseError, LookupError, ValueError):
        return "invalid_xml", {}

    for node in root.iter():
        node.tag = node.tag.rsplit("}", 1)[-1]
    if root.tag.lower() == "html":
        return "html_response", {}
    if root.tag.lower() == "error" or any(child.tag.lower() == "error" for child in root):
        return "xml_error_response", {}
    if source_type == "pubmed":
        return pubmed_ids(root)
    return pmc_ids(root)


def inspect_file(path):
    source_type = path.name.rsplit(".", 2)[1]
    record = {
        "source": path.name,
        "source_type": source_type,
        "status": "unreadable_file",
        "ids": {},
        "sha256": None,
    }
    try:
        data = path.read_bytes()
    except OSError:
        return record

    record["sha256"] = hashlib.sha256(data).hexdigest()
    record["status"], record["ids"] = inspect_xml(data, source_type)
    return record


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=DEFAULT_SOURCE_DIR)
    args = parser.parse_args(argv)

    try:
        paths = sorted(
            path
            for path in args.source_dir.iterdir()
            if path.name.endswith((".pubmed.xml", ".pmc.xml"))
        )
    except OSError:
        report = {"error": "unreadable_source_directory", "sources": []}
    else:
        report = {"sources": [inspect_file(path) for path in paths]}
        if not paths:
            report["error"] = "no_source_files"

    print(json.dumps(report, indent=2, sort_keys=True))
    return int("error" in report or any(row["status"] != "valid" for row in report["sources"]))


if __name__ == "__main__":
    raise SystemExit(main())
