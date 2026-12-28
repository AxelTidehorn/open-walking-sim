"""Bundle the GLB and JS into one offline file after npm install."""
import base64
from pathlib import Path
import subprocess

js = subprocess.check_output([
    "node_modules/.bin/esbuild", "viewer.js", "--bundle", "--minify",
    "--format=iife", "--legal-comments=inline"
]).decode()
model = base64.b64encode(Path("Torget.glb").read_bytes()).decode()
license_text = Path("node_modules/three/LICENSE").read_text()
html = Path("viewer.html").read_text()
Path("Mariannelund.html").write_text(
    html.replace("__MODEL__", model)
    .replace("__EXTRA__",base64.b64encode(Path("Variant.glb").read_bytes()).decode())
    .replace("__SCRIPT__", js.replace("</script", r"<\/script"))
    .replace("__LICENSE__", license_text)
)
