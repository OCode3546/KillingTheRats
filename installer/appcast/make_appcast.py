#!/usr/bin/env python3
"""Writes the Sparkle/WinSparkle appcast for a release (Phase 9).

One feed serves both platforms: each <item> has a macOS and a Windows
enclosure told apart by sparkle:os. Every enclosure carries the EdDSA
signature from Sparkle's `sign_update` tool; Sparkle and WinSparkle refuse a
download whose signature doesn't match the public key built into the app.

    make_appcast.py --version 0.9.0 --out appcast.xml [--previous old-appcast.xml] \\
        --mac KillingTheRats-0.9.0.dmg https://…/KillingTheRats-0.9.0.dmg <edSignature> \\
        --win KillingTheRats-0.9.0-setup.exe https://…/KillingTheRats-0.9.0-setup.exe <edSignature> \\
        [--notes https://…/releases/tag/v0.9.0] [--min-macos 13.0]

Older items from --previous are kept (newest first, at most 10).
"""
import argparse
import email.utils
import os
import sys
import xml.etree.ElementTree as ET

SPARKLE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", SPARKLE)


def q(tag):
    return f"{{{SPARKLE}}}{tag}"


def enclosure(item, os_name, path, url, signature):
    if not os.path.isfile(path):
        sys.exit(f"missing file: {path}")
    if not signature or len(signature) < 80:
        sys.exit(f"missing or malformed EdDSA signature for {path}")
    attrs = {
        "url": url,
        "length": str(os.path.getsize(path)),
        "type": "application/octet-stream",
        q("os"): os_name,
        q("edSignature"): signature,
    }
    if os_name == "windows":
        # WinSparkle runs the downloaded installer with these arguments.
        attrs[q("installerArguments")] = "/SILENT /SUPPRESSMSGBOXES /NORESTART"
    ET.SubElement(item, "enclosure", attrs)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--previous")
    ap.add_argument("--mac", nargs=3, metavar=("FILE", "URL", "SIG"))
    ap.add_argument("--win", nargs=3, metavar=("FILE", "URL", "SIG"))
    ap.add_argument("--notes")
    ap.add_argument("--min-macos", default="13.0")
    ap.add_argument("--date", help="RFC 2822 publication date (default: now)")
    a = ap.parse_args()
    if not a.mac and not a.win:
        sys.exit("need --mac and/or --win")

    rss = ET.Element("rss", {"version": "2.0"})
    channel = ET.SubElement(rss, "channel")
    ET.SubElement(channel, "title").text = "KillingTheRats"
    ET.SubElement(channel, "description").text = "KillingTheRats updates"
    ET.SubElement(channel, "language").text = "en"

    item = ET.SubElement(channel, "item")
    ET.SubElement(item, "title").text = f"KillingTheRats {a.version}"
    ET.SubElement(item, "pubDate").text = a.date or email.utils.formatdate(usegmt=True)
    ET.SubElement(item, q("version")).text = a.version
    ET.SubElement(item, q("shortVersionString")).text = a.version
    ET.SubElement(item, q("minimumSystemVersion")).text = a.min_macos
    if a.notes:
        ET.SubElement(item, q("releaseNotesLink")).text = a.notes
    if a.mac:
        enclosure(item, "macos", *a.mac)
    if a.win:
        enclosure(item, "windows", *a.win)

    if a.previous and os.path.isfile(a.previous):
        old = ET.parse(a.previous).getroot().find("channel")
        kept = 0
        for it in old.findall("item") if old is not None else []:
            v = it.findtext(q("version"))
            if v == a.version or kept >= 9:
                continue
            channel.append(it)
            kept += 1

    ET.indent(rss)
    ET.ElementTree(rss).write(a.out, encoding="utf-8", xml_declaration=True)
    print(f"wrote {a.out}")


if __name__ == "__main__":
    main()
