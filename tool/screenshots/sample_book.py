"""Writes the story used for store screenshots, so no real book appears in them.

    python tool/screenshots/sample_book.py out.epub
"""

import sys
import zipfile

TITLE = "The Lantern Maker"
CHAPTERS = [
    ("Chapter 1: The Shop by the River", [
        "Meera opened the shop every morning before the sun reached the river.",
        "Her grandfather had made lanterns there for fifty years. He taught her "
        "to cut the paper slowly and to fold each corner twice.",
        "A good lantern, he said, does not hide the flame. It gives the light a "
        "place to rest.",
        "On the day the rains stopped, a boy came in holding a broken frame. He "
        "asked whether it could be mended before evening.",
        "Meera turned it over in her hands. The bamboo was old, but it was still "
        "strong.",
        "She told him to sit by the window and wait, and she put the water on "
        "for tea.",
    ]),
    ("Chapter 2: The Festival", [
        "By evening the whole street was full of people.",
        "Children ran between the stalls, and music came from the temple steps.",
        "Meera hung the last lantern above her door and watched it turn in the "
        "warm air.",
    ]),
    ("Chapter 3: A Letter from the City", [
        "The letter arrived on a quiet afternoon.",
        "A shop in the city wanted a hundred lanterns before the new year.",
    ]),
    ("Chapter 4: The Long Night", [
        "She worked until the lamps along the river went out one by one.",
    ]),
]

XHTML = ('<?xml version="1.0" encoding="utf-8"?>'
         '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>{0}</title>'
         '</head><body><h1>{0}</h1>{1}</body></html>')


def main(path):
    ids = [f"c{i}" for i in range(1, len(CHAPTERS) + 1)]
    with zipfile.ZipFile(path, "w") as book:
        book.writestr("mimetype", "application/epub+zip")
        book.writestr("META-INF/container.xml",
            '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:'
            'names:tc:opendocument:xmlns:container"><rootfiles><rootfile '
            'full-path="book.opf" media-type="application/oebps-package+xml"/>'
            '</rootfiles></container>')
        book.writestr("book.opf",
            '<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" '
            'version="3.0" unique-identifier="id"><metadata xmlns:dc="http://'
            f'purl.org/dc/elements/1.1/"><dc:title>{TITLE}</dc:title>'
            '<dc:identifier id="id">sample</dc:identifier></metadata><manifest>'
            + "".join(f'<item id="{i}" href="{i}.xhtml" '
                      'media-type="application/xhtml+xml"/>' for i in ids)
            + "</manifest><spine>"
            + "".join(f'<itemref idref="{i}"/>' for i in ids)
            + "</spine></package>")
        for i, (heading, paragraphs) in zip(ids, CHAPTERS):
            body = "".join(f"<p>{p}</p>" for p in paragraphs)
            book.writestr(f"{i}.xhtml", XHTML.format(heading, body))


if __name__ == "__main__":
    main(sys.argv[1])
