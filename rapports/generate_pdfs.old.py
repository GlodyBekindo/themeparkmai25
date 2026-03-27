import json
import re
import os
from pathlib import Path

# Conversion Markdown → PDF via WeasyPrint + Markdown
import markdown
from weasyprint import HTML, CSS

def replace_placeholders(text: str, variables: dict) -> str:
    """Remplace tous les {{PLACEHOLDER}} par leurs valeurs."""
    for key, value in variables.items():
        if key != "output":
            text = text.replace(f"{{{{{key}}}}}", value)
    return text

def md_to_pdf(md_content: str, output_path: str):
    """Convertit du Markdown en PDF avec style."""
    html_content = markdown.markdown(md_content, extensions=["tables", "fenced_code"])
    
    full_html = f"""
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <style>
        body {{ font-family: 'Helvetica', sans-serif; margin: 40px; color: #333; }}
        h1 {{ color: #2c3e50; border-bottom: 2px solid #3498db; padding-bottom: 8px; }}
        h2 {{ color: #34495e; }}
        code {{ background: #f4f4f4; padding: 2px 6px; border-radius: 3px; }}
        pre {{ background: #f4f4f4; padding: 12px; border-radius: 5px; }}
      </style>
    </head>
    <body>{html_content}</body>
    </html>
    """
    HTML(string=full_html).write_pdf(output_path)
    print(f"✅ Généré : {output_path}")

def main():
    template_path = "../README.md"
    variants_path = "variants.json"
    output_dir = "output"
    
    os.makedirs(output_dir, exist_ok=True)
    
    with open(template_path, "r", encoding="utf-8") as f:
        template = f.read()
    
    with open(variants_path, "r", encoding="utf-8") as f:
        variants = json.load(f)
    
    for variant in variants:
        content = replace_placeholders(template, variant)
        output_path = os.path.join(output_dir, variant["output"])
        md_to_pdf(content, output_path)
    
    print(f"\n🎉 {len(variants)} PDF(s) générés dans /{output_dir}")

if __name__ == "__main__":
    main()