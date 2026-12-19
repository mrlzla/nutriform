import contextlib
from hashlib import sha256
import io
import json
from pathlib import Path
import tempfile
import unittest

from inspect_sources import inspect_xml, main


PUBMED = b"""<PubmedArticleSet>
  <PubmedArticle><MedlineCitation><PMID>314159</PMID></MedlineCitation></PubmedArticle>
</PubmedArticleSet>"""
JATS = b"""<article xmlns="urn:example:jats">
  <front><article-meta>
    <article-id pub-id-type="pmc">123</article-id>
    <article-id pub-id-type="pmid">314159</article-id>
  </article-meta></front>
  <body><sec><p>Full text.</p></sec></body>
</article>"""


def run_report(source_dir):
    output = io.StringIO()
    with contextlib.redirect_stdout(output):
        status = main(["--source-dir", str(source_dir)])
    return status, json.loads(output.getvalue())


class InspectSourcesTest(unittest.TestCase):
    def test_pubmed_requires_an_article_with_a_citation_pmid(self):
        self.assertEqual(inspect_xml(PUBMED, "pubmed"), ("valid", {"pmid": ["314159"]}))
        self.assertEqual(
            inspect_xml(PUBMED.replace(b"314159", b"unknown"), "pubmed")[0],
            "missing_or_invalid_pmid",
        )
        self.assertEqual(
            inspect_xml(b"<PubmedArticleSet/>", "pubmed")[0], "missing_article"
        )

    def test_pmc_accepts_jats_article_and_ncbi_wrapper(self):
        expected = ("valid", {"pmcid": ["PMC123"], "pmid": ["314159"]})
        self.assertEqual(inspect_xml(JATS, "pmc"), expected)
        self.assertEqual(
            inspect_xml(b"<pmc-articleset>" + JATS + b"</pmc-articleset>", "pmc"),
            expected,
        )

    def test_pmc_requires_a_body_and_identifier(self):
        self.assertEqual(
            inspect_xml(JATS.replace(b"Full text.", b" "), "pmc")[0], "missing_body"
        )
        missing_ids = JATS.replace(b"123", b"").replace(b"314159", b"")
        self.assertEqual(inspect_xml(missing_ids, "pmc")[0], "missing_or_invalid_article_id")
        self.assertEqual(
            inspect_xml(
                b"<pmc-articleset>" + JATS + missing_ids + b"</pmc-articleset>", "pmc"
            )[0],
            "missing_or_invalid_article_id",
        )

    def test_response_types_do_not_include_error_contents(self):
        responses = {
            "html_response": b"\xef\xbb\xbf\n<!--test--><!DOCTYPE HTML><html>",
            "json_response": b'\n{"message":"private"}',
            "xml_error_response": b"<PubmedArticleSet><ERROR>private</ERROR></PubmedArticleSet>",
            "empty_file": b"  \n",
            "invalid_xml": b"<unclosed>",
            "unexpected_root": b"<not_an_article/>",
        }
        for expected_status, data in responses.items():
            with self.subTest(expected_status=expected_status):
                self.assertEqual(inspect_xml(data, "pubmed"), (expected_status, {}))

    def test_report_sorts_files_and_hashes_raw_bytes(self):
        with tempfile.TemporaryDirectory() as temp_dir:
            directory = Path(temp_dir)
            (directory / "second.pmc.xml").write_bytes(b"<html>")
            (directory / "first.pubmed.xml").write_bytes(PUBMED)
            (directory / "ignored.xml").write_bytes(b"")
            status, report = run_report(directory)
            self.assertEqual(status, 1)
            self.assertEqual(
                report["sources"],
                [
                    {
                        "source": "first.pubmed.xml",
                        "source_type": "pubmed",
                        "status": "valid",
                        "ids": {"pmid": ["314159"]},
                        "sha256": sha256(PUBMED).hexdigest(),
                    },
                    {
                        "source": "second.pmc.xml",
                        "source_type": "pmc",
                        "status": "html_response",
                        "ids": {},
                        "sha256": sha256(b"<html>").hexdigest(),
                    },
                ],
            )
            (directory / "second.pmc.xml").write_bytes(JATS)
            self.assertEqual(run_report(directory)[0], 0)

    def test_missing_and_empty_source_directories_fail(self):
        with tempfile.TemporaryDirectory() as temp_dir:
            directory = Path(temp_dir)
            self.assertEqual(run_report(directory), (1, {"error": "no_source_files", "sources": []}))
            self.assertEqual(
                run_report(directory / "missing"),
                (1, {"error": "unreadable_source_directory", "sources": []}),
            )


if __name__ == "__main__":
    unittest.main()
