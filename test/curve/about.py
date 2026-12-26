"""about.py PAGE: the About panel of m9curve's page as plain text, by
Python's own HTML parser -- the oracle for Load.About.  Paragraphs are
the panel's <p> elements, their text with runs of white space made one
blank, a blank line between two."""
import sys
from html.parser import HTMLParser


class About(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.inside = 0          # depth inside the panel's section
        self.para = None
        self.paras = []

    def handle_starttag(self, tag, attrs):
        if self.inside:
            if tag == "section":
                self.inside += 1
            if tag == "p":
                self.para = []
        elif tag == "section" and ("id", "panel-about") in attrs:
            self.inside = 1

    def handle_endtag(self, tag):
        if not self.inside:
            return
        if tag == "p" and self.para is not None:
            self.paras.append(" ".join("".join(self.para).split()))
            self.para = None
        if tag == "section":
            self.inside -= 1

    def handle_data(self, data):
        if self.inside and self.para is not None:
            self.para.append(data)


a = About()
a.feed(open(sys.argv[1], encoding="utf-8").read())
print("\n\n".join(a.paras))
