"""
md_to_pdf.py
Génère N rapports PDF à partir d'un template Markdown et d'un fichier variants.json.

Usage:
    python md_to_pdf.py                                      # config par défaut
    python md_to_pdf.py --template ../README.md              # template custom
    python md_to_pdf.py --variants mes_variants.json         # fichier variants custom
    python md_to_pdf.py --output exports/                    # dossier de sortie custom
    python md_to_pdf.py --template t.md --variants v.json --output out/

Structure de variants.json:
    [
      {
        "output": "dossier-projet-nom.pdf",
        "DEVOPS_NAME": "Nom du devops",
        "SCHOOL_NAME": "Etablissement de formation",
        "TEAM": "Nom de l'équipe,
        "SESSION": "Titre de la session",
        "CONTACT_EMAIL": "nom@email.com"
       },
      ...
    ]

Dépendances:
    pip install markdown weasyprint
"""

import json
import os
import argparse
from pathlib import Path

import markdown
from weasyprint import HTML

# ──────────────────────────────────────────────
# CSS du rapport — modifier selon vos besoins
# ──────────────────────────────────────────────
REPORT_CSS = """
@page {
    size: A4;
    margin: 2.5cm 2cm 2.5cm 2cm;

    @top-center {
        content: "Rapport du projet devops fil rouge : ThemePark - 2026";
        font-size: 10pt;
        color: #718096;
        font-family: Arial, 'Helvetica Neue', sans-serif;
    }

    @bottom-right {
        content: "Page " counter(page) " / " counter(pages);
        font-size: 8pt;
        color: #718096;
        font-family: Arial, 'Helvetica Neue', sans-serif;
    }

    @bottom-left {
        content: string(doc-title);
        font-size: 8pt;
        color: #718096;
        font-family: Arial, 'Helvetica Neue', sans-serif;
    }
}

body {
    font-family:  Arial, 'Helvetica Neue', sans-serif;
    font-size: 12pt;
    line-height: 1.7;
    color: #2d3748;
    background: #ffffff;
}

h1, h2, h3, h4, h5, h6 {
    color: #1a365d;
    font-weight: 700;
    margin-top: 1.4em;
    margin-bottom: 0.4em;
    line-height: 1.25;
    page-break-after: avoid;
}

h1 {
    font-size: 22pt;
    border-bottom: 3px solid #2b6cb0;
    padding-bottom: 6px;
    string-set: doc-title content();
}

h2 {
    font-size: 15pt;
    border-bottom: 1px solid #e2e8f0;
    padding-bottom: 4px;
}

h3 { font-size: 12pt;   color: #2b6cb0; }
h4 { font-size: 10.5pt; color: #2b6cb0; }

p { margin: 0.5em 0 0.8em 0; orphans: 3; widows: 3; }

a { color: #3182ce; text-decoration: none; }
a::after {
    content: " (" attr(href) ")";
    font-size: 8pt;
    color: #718096;
}

ul, ol { padding-left: 1.5em; margin: 0.5em 0 0.8em 0; }
li { margin-bottom: 0.25em; }
li > ul, li > ol { margin-top: 0.25em; margin-bottom: 0; }

code {
    font-family: 'Courier New', Courier, monospace;
    font-size: 9pt;
    background: #f7fafc;
    border: 1px solid #e2e8f0;
    border-radius: 3px;
    padding: 1px 5px;
    color: #c53030;
}

pre {
    background: #1a202c;
    color: #e2e8f0;
    border-radius: 6px;
    padding: 14px 16px;
    margin: 1em 0;
    font-size: 8.5pt;
    line-height: 1.5;
    page-break-inside: avoid;
}

pre code {
    background: transparent;
    border: none;
    padding: 0;
    color: inherit;
    font-size: inherit;
}

table {
    width: 100%;
    border-collapse: collapse;
    margin: 1em 0;
    font-size: 9.5pt;
    page-break-inside: avoid;
}

thead { background: #1a365d; color: white; }
th { padding: 8px 12px; text-align: left; font-weight: 600; }
td { padding: 7px 12px; border-bottom: 1px solid #e2e8f0; }
tr:nth-child(even) td { background: #f7fafc; }

blockquote {
    margin: 1em 0;
    padding: 10px 16px;
    border-left: 4px solid #3182ce;
    background: #ebf8ff;
    color: #1a365d;
    border-radius: 0 4px 4px 0;
    font-style: italic;
}
blockquote p { margin: 0; }

hr { border: none; border-top: 2px solid #e2e8f0; margin: 1.5em 0; }

img {
    max-width: 100%;
    height: auto;
    display: block;
    margin: 1em auto;
    border-radius: 4px;
}
"""

HTML_TEMPLATE = """<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="UTF-8">
  <title>{title}</title>
  <style>{css}</style>
</head>
<body>
{body}
</body>
</html>"""


def replace_placeholders(text: str, variables: dict) -> str:
    """Remplace tous les {{PLACEHOLDER}} par leurs valeurs."""
    for key, value in variables.items():
        if key != "output":
            text = text.replace(f"{{{{{key}}}}}", str(value))
    return text


def md_to_pdf(md_content: str, output_path: str, base_url: str = None):
    """Convertit du contenu Markdown en PDF avec le CSS élégant intégré."""
    extensions = [
        "tables",
        "fenced_code",
        "codehilite",
        "toc",
        "attr_list",
        "nl2br",
        "sane_lists",
    ]

    md = markdown.Markdown(
        extensions=extensions,
        extension_configs={
            "codehilite": {"guess_lang": False, "noclasses": True},
            "toc": {"title": "Table des matières"},
        },
    )

    html_body = md.convert(md_content)
    title = Path(output_path).stem

    full_html = HTML_TEMPLATE.format(title=title, css=REPORT_CSS, body=html_body)

    HTML(string=full_html, base_url=base_url).write_pdf(output_path)


def main():
    parser = argparse.ArgumentParser(
        description="Génère des rapports PDF depuis un template Markdown et un fichier variants.json"
    )
    parser.add_argument("--template", default="../README.md",  help="Chemin du template Markdown")
    parser.add_argument("--variants", default="variants.json", help="Fichier JSON des variantes")
    parser.add_argument("--output",   default="output",        help="Dossier de sortie des PDFs")
    args = parser.parse_args()

    template_path = Path(args.template)
    variants_path = Path(args.variants)
    output_dir    = Path(args.output)

    # Vérifications
    if not template_path.is_file():
        raise FileNotFoundError(f"Template introuvable : {template_path}")
    if not variants_path.is_file():
        raise FileNotFoundError(f"Fichier variants introuvable : {variants_path}")

    output_dir.mkdir(parents=True, exist_ok=True)

    with open(template_path, encoding="utf-8") as f:
        template = f.read()

    with open(variants_path, encoding="utf-8") as f:
        variants = json.load(f)

    if not isinstance(variants, list) or len(variants) == 0:
        raise ValueError("variants.json doit contenir une liste non vide d'objets.")

    for i, variant in enumerate(variants):
        if "output" not in variant:
            raise ValueError(f"La variante n°{i+1} n'a pas de clé \"output\".")

    print(f"📄 Template    : {template_path}")
    print(f"📋 Variantes   : {variants_path} ({len(variants)} entrée(s))")
    print(f"📁 Sortie      : {output_dir}/")
    print()

    errors  = []
    success = 0

    for i, variant in enumerate(variants, start=1):
        output_filename = variant["output"]
        output_path     = output_dir / output_filename

        try:
            content = replace_placeholders(template, variant)
            md_to_pdf(
                content,
                str(output_path),
                base_url=str(template_path.parent.resolve()),
            )
            print(f"  ✅ [{i}/{len(variants)}] {output_filename}")
            success += 1
        except Exception as e:
            print(f"  ❌ [{i}/{len(variants)}] {output_filename} — Erreur : {e}")
            errors.append((output_filename, str(e)))

    print()
    print(f"🎉 {success}/{len(variants)} PDF(s) générés dans /{output_dir}")

    if errors:
        print(f"\n⚠️  {len(errors)} erreur(s) :")
        for filename, msg in errors:
            print(f"   • {filename} : {msg}")


if __name__ == "__main__":
    main()
