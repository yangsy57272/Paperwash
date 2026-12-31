#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
fixture=$(mktemp -d "${TMPDIR:-/tmp}/paperwash-desk-tests.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
python3 - "$fixture" <<'PYFIX'
import sys, zipfile
from pathlib import Path
root=Path(sys.argv[1])
(root/'sample.txt').write_text('Example reading.\n')
with zipfile.ZipFile(root/'sample.epub','w') as book:
    book.writestr('mimetype','application/epub+zip')
    book.writestr('META-INF/container.xml','<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/book.opf"/></rootfiles></container>')
    book.writestr('OEBPS/book.opf','<package xmlns="http://www.idpf.org/2007/opf"><manifest><item id="one" href="one.xhtml"/><item id="two" href="two.xhtml"/></manifest><spine><itemref idref="one"/><itemref idref="two"/></spine></package>')
    book.writestr('OEBPS/one.xhtml','<html xmlns="http://www.w3.org/1999/xhtml"><body><p>First chapter</p></body></html>')
    book.writestr('OEBPS/two.xhtml','<html xmlns="http://www.w3.org/1999/xhtml"><body><p>Second chapter</p></body></html>')
PYFIX
clang -fobjc-arc -O2 -Wall -Wextra -Wno-unused-parameter -framework Cocoa -framework PDFKit -framework WebKit -framework QuartzCore -framework IOKit Tests/DeskTests.m Sources/WorkspaceData.m Sources/DisplayExtras.m Sources/PaperTheme.m -o "$fixture/desk-tests"
"$fixture/desk-tests" "$fixture"
