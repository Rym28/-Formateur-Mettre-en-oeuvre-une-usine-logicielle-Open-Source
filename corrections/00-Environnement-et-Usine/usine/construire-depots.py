"""Construit un dépôt Git Padel365 (main + branches pratique-*) et le dépôt GitOps, puis padel365.bundle et gitops.bundle.

Usage : python construire-depots.py [dossier de sortie] (par défaut : un dossier temporaire).
"""
import os, re, shutil, stat, subprocess, sys, glob, tempfile
sys.stdout.reconfigure(encoding="utf-8")
ICI = os.path.dirname(os.path.abspath(__file__))
SP = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else tempfile.mkdtemp()
COR = os.path.abspath(os.path.join(ICI, "..", ".."))
SRC = os.path.abspath(os.path.join(COR, "..", "..", "padel365"))
R = os.path.join(SP, "pad"); O = os.path.join(SP, "gitops")
ENVS_README = """# Environnements

Un dossier par stagiaire : `envs/<prenom>/values.yaml` (Atelier 06).
Chacun ne modifie que le sien ; Argo CD l'assemble avec le chart `charts/padel365`.
"""
def rm(d):
    def f(fn, p, e): os.chmod(p, stat.S_IWRITE); fn(p)
    if os.path.exists(d): shutil.rmtree(d, onerror=f)
def g(*a, cwd=R):
    return subprocess.run(["git", "-c", "user.name=Formateur Padel365", "-c", "user.email=formateur@example.com",
        "-c", "core.autocrlf=false", *a], cwd=cwd, check=True, capture_output=True, text=True, encoding="utf-8").stdout
def rd(p): return open(os.path.join(R, p), encoding="utf-8", newline="").read().replace("\r\n", "\n")
def wr(p, t): open(os.path.join(R, p), "w", encoding="utf-8", newline="\n").write(t)
def one(s, a, b):
    assert s.count(a) == 1, (a, s.count(a)); return s.replace(a, b)
def br(n):
    g("switch", "-q", "-c", f"pratique-{n}-depart", "main")
def ci(n):
    g("add", "-A"); g("commit", "-q", "-m", f"chore: préparer la pratique {n}"); print(n, g("show", "--stat", "--format=", "HEAD").strip().splitlines()[-1])
rm(R); rm(O)
shutil.copytree(SRC, R, ignore=shutil.ignore_patterns("target", "node_modules", "dist", ".terraform", ".git", ".env", "*.tfstate*"))
g("init", "-q", "-b", "main"); g("add", "-A"); g("commit", "-q", "-m", "feat: application Padel365 1.4.0"); print(g("ls-files").count("\n"), "fichiers")
br("2.1"); p = "api/src/main/java/fr/padel365/version/VersionController.java"; s = rd(p)
s = one(s, """    @GetMapping("/api/version")
    public Version version() {
        return version;
    }
""", "    // TODO pratique 2.1 : exposer GET /api/version, qui renvoie le champ version\n"); wr(p, s)
os.remove(os.path.join(R, "api/src/test/java/fr/padel365/version/VersionControllerTest.java")); ci("2.1")
br("3.1"); g("rm", "-q", "api/Dockerfile"); s = rd("compose.yaml")
i = s.index("  api:\n"); j = s.index("volumes:\n  pgdata"); wr("compose.yaml", s[:i].rstrip("\n") + "\n\n" + s[j:]); ci("3.1")
br("4.2"); shutil.copy(glob.glob(COR + r"\03-*\depart\api-deployment.yaml")[0], os.path.join(R, "charts/padel365/templates/api-deployment.yaml")); ci("4.2")
br("5.1"); os.remove(os.path.join(R, "Jenkinsfile")); ci("5.1")
br("6.1"); d = glob.glob(COR + r"\05-bis-*\depart")[0]   # Atelier 05 bis (version complète)
for f in ("main.tf", "variables.tf", "outputs.tf"): shutil.copy(d + "/infra/" + f, os.path.join(R, "infra", f))
shutil.copy(d + "/ansible/socle.yml", os.path.join(R, "ansible/socle.yml"))
for f in glob.glob(os.path.join(R, "infra", "*.tfvars")): os.remove(f)
ci("6.1")
br("6.2"); d = glob.glob(COR + r"\05-IaC-*\depart")[0]   # Atelier 05 (version guidée)
for f in glob.glob(os.path.join(R, "infra", "*.tfvars")): os.remove(f)
for f in ("main.tf", "variables.tf", "outputs.tf", "formation.tfvars", "preparer.sh"): shutil.copy(d + "/infra/" + f, os.path.join(R, "infra", f))
shutil.copy(d + "/ansible/socle.yml", os.path.join(R, "ansible/socle.yml"))
ci("6.2")
br("8.1"); s = rd("api/pom.xml")
s = one(s, "    <!-- Tests unitaires", "    <dependency>\n      <groupId>org.apache.commons</groupId>\n      <artifactId>commons-text</artifactId>\n      <version>1.9</version>\n    </dependency>\n\n    <!-- Tests unitaires"); wr("api/pom.xml", s)
s = rd("Jenkinsfile")
for st in ("Qualité", "Quality Gate", "Scan", "SBOM et signature"):
    n = re.subn(r"    stage\('" + re.escape(st) + r"'\) \{\n.*?\n    \}\n\n", "", s, count=1, flags=re.S); assert n[1] == 1, st; s = n[0]
wr("Jenkinsfile", s); print([x for x in re.findall(r"stage\('(.*?)'\)", s)], s.count("{") == s.count("}")); ci("8.1")
br("9.1"); s = rd("api/pom.xml")
s = one(s, "    <dependency>\n      <groupId>io.micrometer</groupId>\n      <artifactId>micrometer-registry-prometheus</artifactId>\n    </dependency>\n", ""); wr("api/pom.xml", s)
if os.path.exists(os.path.join(R, "charts/padel365/templates/monitoring.yaml")):  # absent du chart simplifié (9 déc. 2026)
    g("rm", "-q", "charts/padel365/templates/monitoring.yaml")
ci("9.1")
g("switch", "-q", "main"); print(g("branch"))
os.makedirs(O); shutil.copytree(os.path.join(R, "charts"), os.path.join(O, "charts")); g("init", "-q", "-b", "main", cwd=O)
os.makedirs(os.path.join(O, "envs"))  # Atelier 06 : « ls » doit montrer charts et envs dès le premier clone
open(os.path.join(O, "envs", "README.md"), "w", encoding="utf-8", newline="\n").write(ENVS_README)
g("add", "-A", cwd=O); g("commit", "-q", "-m", "chore: charts Padel365", cwd=O)
g("bundle", "create", os.path.join(SP, "padel365.bundle"), "--all"); g("bundle", "create", os.path.join(SP, "gitops.bundle"), "--all", cwd=O)
print("Fichiers :", SP)
