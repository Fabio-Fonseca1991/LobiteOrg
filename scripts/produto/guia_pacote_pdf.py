"""Build the hands-on guide «Making the LOBA Agentes package yourself» as a PDF.

Usage (from the repository root, with the normal Python, not python -I: reportlab lives in the user site):
    python scripts/produto/guia_pacote_pdf.py docs/produto/guia-fazer-o-pacote.pdf

The figures are in docs/produto/guia-pacote-figuras/ (real screens of the Dev Hub and of two scratch orgs, taken on
2026-12-02). Every fact in the text was checked that day: against the CLI on the owner's PC (2.159.7), the Dev Hub,
Salesforce's documentation, and the records of the six builds 0.1.0.1 to 0.4.0.2. What could not be checked is listed
in Appendix C of the guide itself. When the process changes, change the text here and build again.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from guia_pdf_base import (B, BOX, CHECK, CODE, CONTENTS, FIG, FLOW, H1, H2, H3, HEAD, N, NEWPAGE, OUT, P, ROOM, SP,  # noqa: E402
                           TABLE, build, c, link, small, story, sub, title)
from reportlab.lib.units import mm  # noqa: E402
from reportlab.platypus import Spacer  # noqa: E402

OUT_FILE = sys.argv[1]
ROOT = pathlib.Path(__file__).resolve().parents[2]
FIGS = ROOT / "docs" / "produto" / "guia-pacote-figuras"
REPO = r"C:\Users\Fabio Fonseca\Documents\GitHub\LobiteOrg-pacote"
PKG_ID = "0Hoak0000007pIjCAI"
V040 = "04tak000000yvhlAAA"

# ------------------------------------------------------------------ cover
story.append(Spacer(1, 30 * mm))
P("Making the LOBA Agentes package yourself", title)
P("A hands-on guide: every click and every command, from a change in the folder<br/>to a released version installed in a client org", sub)
SP(10)
TABLE(["", ""], [
    ["The package", "<b>LOBA Agentes</b>: unlocked, no namespace. Package Id " + c(PKG_ID)],
    ["Latest release", "<b>0.4.0</b> (build 0.4.0.2), released on 2 December 2026. Version Id " + c(V040)],
    ["Next number", c("0.4.1.NEXT") + " is already written in the project file"],
    ["The publisher", "The Dev Hub: a free Developer Edition org, CLI alias " + c("LobaDevHub")],
    ["Where you work", c(REPO) + "<br/>(branch " + c("produto/pacote-agentes") + "), in VS Code, in a PowerShell terminal"],
    ["Checked with", "Salesforce CLI 2.159.7 on this PC, on 2 December 2026"],
], [0.2, 0.8])
P("Everything here was either done for real in the six builds of this package (0.1.0.1 to 0.4.0.2, from 24 November to "
  "2 December 2026) or checked on 2 December against the CLI on this PC, your Dev Hub and Salesforce's documentation. "
  "The pictures are real screens of your Dev Hub and of two scratch orgs. Where something could not be checked, the "
  "guide says so, and Appendix C lists all of it.", small)
P("This guide ends when a released version is installed in a client org. What comes after (settings records, permission "
  "sets, publishing the two agents) is in the migration guides: " + c(r"docs\produto\guia-migracao-passo-a-passo.md") +
  " in this repository and the PDF " + c(r"migrateTeste1\migrateTeste1\docs\guia-migracao-pratica.pdf") + ".", small)

# ------------------------------------------------------------------ contents
NEWPAGE()
HEAD("How to read this guide")
BOX("click", "Click path", ["Steps you do with the mouse, in Salesforce Setup or in VS Code. «Quick Find» is the search box at the top left of Setup."])
BOX("ok", "You should see", ["What a correct result looks like, so you know the step worked."])
BOX("warn", "Watch out", ["A trap that really happened in this project, or a step that cannot be undone."])
BOX("tip", "Tip", ["Something that makes the next time easier."])
P("Grey blocks are commands: type them in the PowerShell terminal of VS Code. When a line ends with " + c("`") +
  " (the backtick, PowerShell's sign for «this command continues on the next line»), that line and the indented line "
  "after it are <b>one</b> command: paste both together, or type it all on one line without the backtick. "
  "A line with no backtick at the end is a command of its own: when a block has several lines, run them one after the other.")
P("Where a command has a blank for you to fill, it is written in angle brackets, like " + c("<alias>") + ", or it ends in three dots, like " + c("04t...") +
  ", or it has a capital N where a number goes, like " + c("0.4.1-N") + ". Replace the whole blank with the real value: " + c("--target-org <alias>") + " becomes " +
  c("--target-org pacoteTeste2") + ". White blocks show what the terminal printed in a real run of this project.")
SP(10)
CONTENTS()

# ------------------------------------------------------------------ 0
H1("0. The idea in one page")
H2("What a package is")
N(["The folder " + c("loba-agentes") + " <b>is</b> the package. Nothing outside it ships.",
   "<b>Build:</b> Salesforce takes a copy of that folder, makes a clean temporary org, puts the copy in it, runs every "
   "test, and freezes the result as a <b>package version</b> with an Id that starts with " + c("04t") + ". A new version is a <b>beta</b>.",
   "<b>Promote:</b> you turn the beta into a <b>released</b> version. This cannot be undone, and that number (0.4.1, say) can never be released a second time.",
   "<b>Install:</b> you put the released version into a client org (Lobauto, DD Solar...), with a command or with a link in the browser."])
P("A package is not a file on your computer. Salesforce keeps the package and all its versions on its servers, inside "
  "the org that owns them: the <b>Dev Hub</b>. Yours has the alias " + c("LobaDevHub") + ". Client orgs only install; they never need to be a Dev Hub.")
H2("The five names you will meet")
TABLE(["Name", "What it is", "Its Id starts with", "In this project"], [
    ["<b>Dev Hub</b>", "The org that owns the package and creates the temporary orgs. Think of it as the publisher's account", "(it is an org)", "alias " + c("LobaDevHub")],
    ["<b>Package</b>", "The product as a whole. Created once", c("0Ho"), "LOBA Agentes = " + c(PKG_ID)],
    ["<b>Package version</b>", "One frozen build of the folder. This is what gets installed. Its number has four parts: major.minor.patch.build", c("04t"), "0.4.0.2 = " + c(V040)],
    ["<b>Build request</b>", "The job that creates a version. You get its Id the moment a build starts", c("08c"), c("08cak000000O3WDAA0") + " made 0.4.0.2"],
    ["<b>Scratch org</b>", "A temporary, empty org that the Dev Hub creates for you to test in. It expires by itself", "(it is an org)", c("pacoteTeste2") + ", " + c("pacoteTeste3") + ", " + c("pacoteUpgrade")],
], [0.16, 0.42, 0.14, 0.28])
P("Two more Ids show up in lists and can be ignored: " + c("05i") + " (Salesforce's internal Id of a version) and " +
  c("0A3") + " / " + c("033") + " (the record of an installed package inside a client org).", small)
P("<b>Other words used in this guide.</b> <b>Org alias:</b> the short nickname the CLI keeps for an org you logged in to (" + c("LobaDevHub") + ", " + c("pacoteTeste2") +
  "), so that you do not type its long username. <b>Package alias:</b> the nickname of a package version in the project file (" + c("LOBA Agentes@0.4.0-2") + " stands for a long " + c("04t") +
  " Id). <b>Version Id:</b> the " + c("04t") + " Id of a version; the CLI prints it as «Subscriber Package Version Id» or «Package Version ID». "
  "<b>Commit:</b> a saved state of the files in git, on this PC. <b>Branch:</b> a line of work in git; this folder is fixed on one. "
  "<b>Tag:</b> a permanent name on one commit. <b>Push:</b> send commits or tags to GitHub.")
H2("The route of a release")
FLOW([("1. Number", "decide x.y.z"), ("2. Test", "scratch org, every test"), ("3. Commit", "nothing left uncommitted"), ("4. Build", "a beta, Id 04t..."),
      ("5. Read it", "coverage, alias"), ("6. Upgrade proof", "install over the last release"), ("7. Real-org check", "before it is permanent"), ("8. Promote", "released, permanent"),
      ("9. Install", "each client org"), ("10. Close", "tag, next number, notes")], per_row=4)
P("Chapter 4 walks through these ten steps one by one.")
H2("Clicks or commands?")
TABLE(["What", "With clicks", "With commands"], [
    ["Turn an org into a Dev Hub (once)", "Yes, in Setup (chapter 2)", "No"],
    ["Create the package (once, already done)", "No", "Yes"],
    ["Test in a scratch org", "No", "Yes"],
    ["<b>Build a version</b>", "No: only the CLI is documented, and no screen was found", "Yes"],
    ["See your package and its versions", "No: «Package Manager» in Setup does not list this kind of package", "Yes"],
    ["Promote a version", "No: only the CLI is documented", "Yes"],
    ["<b>Install</b> in an org", "Yes, with a link", "Yes"],
    ["See what an org has installed", "Yes: Setup, Installed Packages (it shows «0.4»)", "Yes (it shows «0.4.0.2»)"],
], [0.36, 0.36, 0.28])
H2("How long things take (measured in this project)")
TABLE(["What", "Time"], [
    ["Any " + c("sf") + " command, even a simple list", "4 to 7 seconds. Nothing is wrong: the CLI starts up, then calls the org"],
    ["Create a scratch org", "The first one took 24 seconds"],
    ["Put the package folder in a scratch org (673 components)", "About 40 seconds"],
    ["Run all the Apex tests (1 533 on 2 December)", "9 and 16 minutes, from start to end, in the two full runs of 2 December"],
    ["<b>Build a version</b>", "2 to 16 minutes, growing with the package: 0.1.0 about 2 and a half minutes, 0.2.0 six, 0.3.0 five, 0.4.0 nine and then sixteen"],
    ["Install a version in an org", "1 to 2 minutes"],
    ["Promote", "A few seconds"],
], [0.5, 0.5])

# ------------------------------------------------------------------ 1
H1("1. Before you start: the PC, the folder, the terminal")
H2("1.1 What must be on the PC")
TABLE(["Tool", "How to check", "You should see"], [
    ["Salesforce CLI", c("sf --version"), c("@salesforce/cli/2.159.7 win32-x64 node-v26.13.0") + " (the numbers grow with updates)"],
    ["Git", c("git --version"), "A version number"],
    ["Node.js (with npm)", c("node --version"), "A version number. Needed only for the check that runs each time you commit"],
    ["VS Code", "", "It is where you open the folder and the terminal"],
], [0.2, 0.25, 0.55])
BOX("tip", "If " + "sf" + " is not found (a new PC)", [
    "#Open " + link("https://developer.salesforce.com/tools/salesforcecli") + " and, under Windows, click <b>Download for Windows x64</b>",
    "#Run the downloaded " + c("sf-x64.exe") + " and answer its questions",
    "#Close and reopen VS Code and every terminal, then try " + c("sf --version") + " again",
    "§To update the CLI later: " + c("sf update") + ". Do not also install it a second way (npm) on the same PC."])
H2("1.2 Open the package's folder in VS Code")
BOX("click", "Click path", [
    "#VS Code: <b>File</b> → <b>Open Folder...</b>",
    "#Choose " + c(REPO) + " and click <b>Select Folder</b>",
    "#If VS Code asks whether you trust the authors of this folder, answer yes: without it the terminal stays blocked"])
P("This folder is a second working copy of the LobiteOrg repository (git calls it a «worktree»), fixed on the branch " +
  c("produto/pacote-agentes") + ". The package is built from this folder only. Your usual folder " + c("LobiteOrg") +
  " is on another branch: never build from there.")
H2("1.3 Open a PowerShell terminal")
BOX("click", "Click path", [
    "#<b>Terminal</b> → <b>New Terminal</b> (keys: Ctrl+Shift+`)",
    "#Look at the name on the right of the terminal panel: it must say <b>powershell</b>. If it says <b>bash</b>: click the small arrow next to the <b>+</b>, "
    "then <b>Select Default Profile</b>, then <b>PowerShell</b>, and open a new terminal",
    "#The line where you type must end with the folder's name:"])
OUT(r"PS C:\Users\Fabio Fonseca\Documents\GitHub\LobiteOrg-pacote>", "The prompt")
BOX("warn", "Watch out: never Git Bash", [
    "In Git Bash the " + c("sf") + " command fails with " + c(r"'C:\Program' is not recognized...") + " because of the space in «Fabio Fonseca». "
    "It happened in this project. Salesforce also documents the CLI for PowerShell and the Windows command prompt, not for Linux-style terminals."])
H2("1.4 Three habits that prevent accidents")
P("<b>1. Name the org on every command.</b> On this PC the default org is a real client. " + c("sf config list") + " shows it:")
OUT("""Name               Location     Value
disable-telemetry  Environment  true
target-dev-hub     Local        LobaDevHub
target-org         Global       LobautoOrg""", "sf config list (2 December 2026)")
P("So an install, a deploy or a test run typed <b>without</b> " + c("--target-org") + " goes to Lobauto. Always write " +
  c("--target-org <alias>") + " for an org and " + c("--target-dev-hub LobaDevHub") + " for the Dev Hub, and never add " + c("--set-default") + " to a command.")
P("<b>2. Read the last lines, not the colour.</b> Do not add " + c("2>&1") + " or " + c("| Select-String") + " to an " + c("sf") +
  " command: Windows PowerShell then prints its progress text in red as a «NativeCommandError», or reports a failure, while the command "
  "in fact succeeded. The truth is in the last lines the command prints.")
P("<b>3. Use the long names of the options</b> (" + c("--no-prompt") + ", " + c("--target-org") + "), as this guide does. The one-letter forms change from "
  "command to command. And put double quotes around a name with a space: " + c('"LOBA Agentes"') + ".")
H2("1.5 Check that the CLI is logged in")
CODE("sf org list")
OUT("""Warning: You have 1 expired or deleted local scratch org authorizations. ...

         Type      Alias           Status      Expires
 (tree)  DevHub    LobaDevHub      Connected
         DevHub    migrationOrg    Connected
 (leaf)            LobautoOrg      Connected
         Scratch   pacoteTeste2    Active      2026-12-11
         Scratch   pacoteTeste3    Active      2026-12-06
         Scratch   pacoteUpgrade   Active      2026-12-05

Legend: (tree)=Default DevHub, (leaf)=Default Org""", "sf org list on 2 December 2026 (other orgs and the Username and Org Id columns left out; the real table draws a small tree and a maple leaf)")
BOX("ok", "You should see", [
    c("LobaDevHub") + " with the type <b>DevHub</b> and the status <b>Connected</b>",
    "The warning on the first line is harmless: it shows while this PC still remembers a scratch org that has expired. On another day it may be missing"])
BOX("click", "If LobaDevHub is missing or not Connected: log the CLI in again", [
    "#Find the Dev Hub's own address: open " + c("https://login.salesforce.com") + " in the browser, log in with the Dev Hub's username and password, then the gear → Setup → Quick Find «My Domain». "
    "Use the form that ends in " + c("my.salesforce.com"),
    "#Type the command below with that address",
    "#A browser window opens on the Salesforce login page: log in as the Dev Hub's administrator",
    "#Click <b>Allow</b> (it lets the Salesforce CLI use that org)",
    "#The page then says «Authentication Successful»: close the tab and go back to the terminal"])
CODE("""sf org login web --alias LobaDevHub --set-default-dev-hub `
  --instance-url https://<Dev Hub My Domain>.my.salesforce.com""")
P(c("--set-default-dev-hub") + " only says which org is the Dev Hub for this folder. It is not the " + c("--set-default") + " that habit 1 warns about. "
  "The same command with another alias, and without " + c("--set-default-dev-hub") + ", logs the CLI in to any other org.", small)

# ------------------------------------------------------------------ 2
H1("2. The Dev Hub: the publisher's account")
P("You set this up once, and for LOBA Agentes it is done. Read this chapter to know where things are, and come back to it the day you need a new Dev Hub.")
H2("2.1 Why it matters")
B(["<b>It owns the package.</b> Every build is a conversation between the CLI and the Dev Hub, and the Dev Hub creates the temporary orgs where the tests run.",
   "<b>Its two switches are permanent.</b> Once on, they cannot be turned off.",
   "<b>It must stay alive.</b> If the Dev Hub org is lost, so is the access to every version of the package (2.4).",
   "<b>A free one has small daily limits</b> (2.3)."])
H2("2.2 Where the switches are")
BOX("click", "Click path", [
    "#Open the Dev Hub in the browser. The quick way, already logged in: " + c("sf org open --target-org LobaDevHub"),
    "#Click the gear at the top right (1 in the picture), then <b>Setup</b>",
    "#In the <b>Quick Find</b> box on the left (2) type " + c("Dev Hub") + " and click <b>Dev Hub</b> under Development (3)"])
FIG(FIGS / "fig-setup-quickfind.png", "Setup in the Dev Hub org: the gear (1), the Quick Find box (2) and the page it finds (3).")
P("On the <b>Dev Hub</b> page two switches matter: <b>Enable Dev Hub</b> (1) and, further down the same page, "
  "<b>Enable Unlocked Packages and Second-Generation Managed Packages</b> (2). Both must read <b>Enabled</b>.")
FIG(FIGS / "fig-devhub.png", "The Dev Hub page of LobaDevHub on 2 December 2026: both switches are on. The dotted lines mark parts of the page that were left out of the picture.", 150)
BOX("warn", "Watch out", [
    "Above each switch the page says «Note: You can't disable this setting». Turn them on only in an org meant to be a Dev Hub",
    "In a new org both are off. Salesforce's steps are: on this page click to enable Dev Hub, then select <b>Enable Unlocked Packages and Second-Generation Managed Packages</b>. "
    "The picture shows the page after that; the state before was not seen for this guide",
    "A Dev Hub can be a Developer, Enterprise, Performance or Unlimited Edition org. It cannot be a sandbox",
    "With the second switch off, creating a package fails with: «Can't create package. The Dev Hub you specified doesn't have the Second-Generation Managed Packages setting enabled.»"])
H2("2.3 The limits of a free Dev Hub")
P("LobaDevHub is a Developer Edition org. Salesforce's documentation gives such a Dev Hub these limits:")
TABLE(["Limit", "Value", "In this project"], [
    ["Scratch orgs alive at the same time", "<b>3</b>", "All three in use on 2 December (" + c("pacoteTeste2") + ", " + c("pacoteTeste3") + ", " + c("pacoteUpgrade") + "). A fourth has to wait"],
    ["Scratch orgs created per day", "<b>6</b>", "Counted over the last 24 hours, not from midnight. Never reached"],
    ["Package versions built per day", "<b>6</b>", "The most in one day was 2"],
], [0.36, 0.1, 0.54])
CODE("sf org list limits --target-org LobaDevHub")
OUT("""Name                                      Remaining   Max
ActiveScratchOrgs                         0           3
DailyScratchOrgs                          6           6
Package2VersionCreates                    6           6
Package2VersionCreatesWithoutValidation   500         500""", "The four rows that matter, on the evening of 2 December 2026 (the real list has every limit of the org)")
BOX("warn", "Watch out", [
    "Trust the row <b>ActiveScratchOrgs</b>: 0 remaining means no new scratch org until one is deleted or expires",
    "Do not use the two daily rows to count what you used today: that evening they still said 6 of 6, after two builds and one new scratch org that same day. The limit of 6 itself is in the documentation"])
BOX("click", "The same scratch orgs, in the browser", [
    "#In the Dev Hub, click the <b>App Launcher</b> (the nine dots at the top left)",
    "#Type " + c("Active Scratch Orgs") + " and click it"])
FIG(FIGS / "fig-scratch-orgs.png", "Active Scratch Orgs in LobaDevHub on 2 December 2026, with each org's expiry date. All three show the same Org Name because the name comes "
    "from the definition file: tell them apart by the dates. The clock times here follow the time zone of your Salesforce user in that org (it is set to US Pacific), "
    "while the CLI prints UTC: the org created at 12:31 by the CLI's clock appears as 4:32 AM. The dates in this picture are month/day/year: 12/5/2026 is 5 December.")
H2("2.4 Keep the Dev Hub alive")
B(["Log in to it now and then. Salesforce's documentation says: «Developer Edition orgs can expire due to inactivity» and «When a trial or Developer Edition org expires, "
   "you lose access to the package versions». It does not say how long «inactivity» is.",
   "For a product that clients depend on, Salesforce advises that the owner be an active production org. According to its documentation a package can be moved to another "
   "Dev Hub only by Salesforce Support, and not into a trial or Developer Edition org (this last point was read from a search summary, not from the page itself)."])
H2("2.5 Where your package is not shown")
P("In the Dev Hub, Setup → Apps → Packaging → <b>Package Manager</b> looks like the place to find your package. It is not: that page is for first-generation packages, "
  "and in LobaDevHub its «Packages» list is empty. No screen was found that lists an unlocked package or its versions. Use the CLI:")
CODE("sf package list --target-dev-hub LobaDevHub")
OUT("""Packages [1]
Namespace Prefix   Name           Id                   Alias   Description                 Container Options
                   LOBA Agentes   0Hoak0000007pIjCAI           Agentes de vendas LOBA: ... Unlocked""", "What the terminal prints (the description shortened)")
P("This table and the ones that follow are wide (up to 229 characters). Maximise the terminal panel, or they wrap and look broken; the data is fine.", small)

# ------------------------------------------------------------------ 3
H1("3. What the package is made of")
H2("3.1 The folder")
OUT(r"""classes\             210 Apex classes, each with its .cls-meta.xml file
                       114 named LOBA_AC_* (the sales assistant)
                        96 named LOBA_PR_* (the proposals)
                       about half of them are tests (104 are named ...Test)
labels\              1 file with 429 custom labels: every sentence the actions say
objects\             3 custom metadata TYPES, shipped with no records:
                       LOBA_Config_Org__mdt, LOBA_Fonte_Plano__mdt, LOBA_Modelo_Prompt__mdt
                     3 fields on standard objects:
                       Contact.LOBA_Canal_Preferido__c
                       Activity.LOBA_Plano_Semana__c, Activity.LOBA_Resultado__c
permissionsets\      5: LOBA_AC_Campos, LOBA_Assistente_Comercial,
                       LOBA_Assistente_Comercial_Equipa, LOBA_Gestor_Propostas,
                       LOBA_Leitura_Propostas
customPermissions\   1: LOBA_AC_Ver_Equipa""", r"loba-agentes\main\default\ on 2 December 2026: 454 files")
H2("3.2 What never goes in the package")
TABLE(["Not in the package", "Where it lives", "Why"], [
    ["The two agents (their Agent Script files)", "Each client's own project", "The project's notes quote Salesforce's packaging guide: «You can't create packageable agent templates from agents that use Agent Script as their blueprint.» "
     "And a script carries that client's own words"],
    ["The client's settings records and planner rows", "The client's project, " + c("customMetadata") + " folder", "They are facts about one org (its stage names, its roles). The types ship empty"],
    ["The client's own permission sets, pages and flows", "The client's project", "They belong to the client"],
    ["The folder " + c("test-fixtures") + " (32 files of test support, named " + c("LOBA_Fixture_...") + ")", "This repository, outside the package folder", "It goes to scratch orgs only, so that some tests have something real to observe"],
], [0.3, 0.27, 0.43])
P("So after you install a new version in a client org, you publish that client's agent again only if its script changed.")
H2("3.3 The project file, line by line")
P("The file " + c("sfdx-project.json") + ", at the top of the folder, tells the CLI which folder is the package and which number comes next. The part about the package:")
OUT("""{
  "versionName": "ver 0.4",
  "versionNumber": "0.4.1.NEXT",
  "path": "loba-agentes",
  "default": false,
  "package": "LOBA Agentes",
  "versionDescription": "Agentes de vendas LOBA: motor configuravel por cliente (...)",
  "definitionFile": "config/loba-agentes-scratch-def.json",
  "apexTestAccess": { "permissionSets": ["LOBA_AC_Campos"] }
},
...
"namespace": "",
"packageAliases": {
  "LOBA Agentes": "0Hoak0000007pIjCAI",
  ...
  "LOBA Agentes@0.4.0-1": "04tak000000yoOXAAY",
  "LOBA Agentes@0.4.0-2": "04tak000000yvhlAAA"
}""", "sfdx-project.json on 2 December 2026 (shortened)")
TABLE(["Key", "What it does", "When you touch it"], [
    [c("path"), "The folder that becomes the package", "Never"],
    [c("package"), "The package's name. It links the folder to the package Id written under " + c("packageAliases"), "Never"],
    [c("versionNumber"), "major.minor.patch.build. The word " + c("NEXT") + " means «Salesforce, use the next free build number»", "Once per release (step 1 and step 10 of chapter 4)"],
    [c("versionName"), "A label shown on the install screen and in Installed Packages", "Once per release. See the tip below"],
    [c("versionDescription"), "A sentence shown on the install screen", "Rarely"],
    [c("definitionFile"), "The shape of the temporary org the build tests in: Developer edition, Quotes on, Enhanced Email on, Apex tests one class at a time", "Only when the package starts to need another Salesforce feature"],
    [c("apexTestAccess"), "The permission set the build gives to the user who runs the tests, so that the tests can read the package's own fields", "Only if a packaged field moves to another permission set"],
    [c('"namespace": ""'), "No namespace: the class names stay " + c("LOBA_AC_...") + " with no prefix", "Never"],
    [c("packageAliases"), "Readable names for Ids. After every successful build the CLI adds a line: " + c("LOBA Agentes@0.4.1-1") + " means version 0.4.1, build 1", "You only commit what the CLI added"],
], [0.2, 0.52, 0.28])
BOX("tip", "Tip: write the full number in versionName", [
    "§The screens show only the first two parts of the number. On the install screen and in Installed Packages, 0.4.0.1 and 0.4.0.2 both appear as «ver 0.4» and «0.4» "
    "(pictures in step 9). The label is the only free text there, so use it: for example " + c('"versionName": "0.4.1"') + ". The exact build is always visible with the CLI."])
H2("3.4 Rules for anything you add to the folder")
B(["A new Apex class needs its " + c(".cls-meta.xml") + " file next to it (copy a neighbour's). Without it the class is never deployed.",
   "If an agent's action or a rep must use the class, add the class to the permission set that gives the access (" + c("LOBA_Assistente_Comercial") + " or " + c("LOBA_Gestor_Propostas") + "). "
   "A rep without class access has the action silently dropped.",
   "Every sentence shown to a user is a custom label in the one labels file.",
   "Tests: Salesforce needs <b>75 %</b> coverage of the package as a whole before it lets you promote. The project's own bar is higher: 85 % for each class. "
   "The tests use standard objects and fields only, and must pass in an empty org.",
   "No client's word in product code: a client's stage name, product or field belongs in a settings record. A test that needs a client's field means a client word leaked into the product.",
   "No class over 500 lines."])
P("These rules come from " + c(r"docs\produto\testes.md") + " and " + c(r"docs\produto\pacote.md") + "; the 500-line rule is in " + c(r"docs\produto\planeador.md") + ". "
  "Two classes are at that limit today (" + c("LOBA_AC_AgendarSemana") + " with 499 lines and " + c("LOBA_AC_AnularPlano") + " with 500): split them before you add to them.", small)
BOX("warn", "Watch out: removing something is an action on the clients", [
    "If you delete or rename a file in " + c("loba-agentes") + ", the next upgrade removes that component in every client org. Salesforce's default way to upgrade (called «Mixed») "
    "deletes what it can delete safely and keeps the rest marked as deprecated",
    "A rep can lose a class, a label or a permission set this way. Remove something only on purpose, and raise the first number of the version (step 1)",
    "Never add " + c("--upgrade-type Delete") + " to an install: the CLI itself warns that it can lose data",
    "The other way round, a component that a client deleted by hand is created again by the upgrade"])

# ------------------------------------------------------------------ 4
H1("4. A release, step by step")
P("The example releases <b>0.4.1</b>, the number that follows 0.4.0. Use your own number where you see it. Do the steps in order. "
  "Two steps cannot be undone. A build (step 4) uses one of your six builds of the day. A promotion (step 8) is permanent.")
TABLE(["#", "Step", "What it changes", "Time"], [
    ["1", "Decide the number", "One line in the project file", "2 min"],
    ["2", "Test in a scratch org", "A scratch org", "15 to 25 min"],
    ["3", "Commit", "Git, on this PC only", "2 min"],
    ["4", "<b>Build the version</b>", "The Dev Hub: a new beta", "2 to 16 min"],
    ["5", "Read the result, commit the package alias", "Git, on this PC only", "5 min"],
    ["6", "Prove the upgrade", "A scratch org", "5 min"],
    ["7", "Check it in a real test org", "The test client org (" + c("migrationOrg") + ")", "As long as your checks take"],
    ["8", "<b>Promote</b>", "The Dev Hub, permanently", "1 min"],
    ["9", "Install in the client orgs", "Each client org", "2 min each"],
    ["10", "Close the release", "Git: a tag, the next number, the notes", "10 min"],
], [0.06, 0.38, 0.32, 0.24])

H2("Step 1. Decide the number")
TABLE(["What changed", "Which part goes up", "Example"], [
    ["A fix. Nothing new for the client", "The third (patch)", "0.4.0 → 0.4.1"],
    ["New optional behaviour, or a new settings key that has a default", "The second (minor)", "0.4.1 → 0.5.0"],
    ["Something that breaks a client: a settings key removed or renamed, an action whose inputs or outputs changed, a class, label or permission set removed or renamed", "The first (major)", "0.5.0 → 1.0.0"],
], [0.56, 0.22, 0.22])
BOX("click", "Click path", [
    "#In VS Code, click " + c("sfdx-project.json") + " in the Explorer on the left",
    "#In the entry of " + c("loba-agentes") + ", look at " + c('"versionNumber"') + ". On 2 December 2026 it reads " + c('"0.4.1.NEXT"') + ": already right for the next fix. "
    "For a version with something new, change it to " + c('"0.5.0.NEXT"') + ". Keep the word NEXT",
    "#Set " + c('"versionName"') + " to the same number (the tip in 3.3), then save with Ctrl+S"])
BOX("warn", "Watch out: one release per number", [
    "Once a build of 0.4.1 is promoted, no other build of 0.4.1 can be promoted. The CLI answers: «You already promoted a package version with this major.minor.patch "
    "version number. For a given major.minor.patch number, you can promote only one version.» A fix after a release always takes a new number"])

H2("Step 2. Test in a scratch org")
P("The build runs the tests too. But a build that fails may also count against the day's six builds (Salesforce does not say), and it costs ten minutes or more. "
  "A scratch org costs nothing. So the tests must pass here first.")
H3("2a. Is there a scratch org you can use?")
CODE("sf org list")
B(["If " + c("pacoteTeste2") + " is still <b>Active</b> (it lives until 11 December), reuse it. It is the scratch org kept for tests: never run the tests in " + c("pacoteUpgrade") +
   " or in another proof org (step 6). Go to 2c and write " + c("pacoteTeste2") + " instead of " + c("pacoteTeste") + " in every command of 2c and 2e, and add " + c("--ignore-conflicts") +
   " to both deploy commands. Skip 2b and 2d: the org exists and already has the two permission sets that 2d names (the 1 533 tests passed in it on 2 December)."])
ROOM(42)
B(["If the three places are taken by scratch orgs you no longer need, delete one. The command asks you to confirm:"])
CODE("sf org delete scratch --target-org pacoteTeste3")
P(c("pacoteTeste3") + " is an example: write the alias of a scratch org that " + c("sf org list") + " shows and that you no longer need. "
  "Until now this project never needed this command (the scratch orgs were left to expire), so it was not run here. Do not delete " + c("pacoteUpgrade") +
  " (the scratch org used to prove the upgrade, in step 6) while it still holds the last release.", small)
H3("2b. Create a new one")
CODE("""sf org create scratch --definition-file config/loba-agentes-scratch-def.json `
  --alias pacoteTeste --duration-days 7 --target-dev-hub LobaDevHub --wait 15""")
BOX("ok", "You should see", [
    "The command ends by naming the new org: a username such as " + c("test-...@example.com") + ". The first one of this project took 24 seconds",
    c("sf org list") + " now shows " + c("pacoteTeste") + " as <b>Scratch</b>, <b>Active</b>, with the day it expires (7 days from now; this project has used 3 to 14 days)"])
H3("2c. Put the package and the fixtures in it")
P("«Deploy» means: copy files from this folder into an org.")
CODE("""sf project deploy start --source-dir loba-agentes --target-org pacoteTeste --wait 30
sf project deploy start --source-dir test-fixtures --target-org pacoteTeste --wait 30""")
OUT("""Deploying v67.0 metadata to test-...@example.com using the v68.0 SOAP API.

 Preparing
 Waiting for the org to respond
 Deploying Metadata
   Components: 673/673 (100%)
 Done

 Status: Succeeded
 Deploy ID: 0AfEk00000hdnT8KAI
 Target Org: test-...@example.com
 Elapsed Time: 36.45s

Deployed Source
 State      Name                 Type         Path
 ...""", "What the terminal prints for the first command, shortened. Captured on 2 December from a test run of the same deploy (with --dry-run): a test run says "
     "«(dry-run)» after «Deploying», prints two more lines about tests and source tracking, and says «Validated Source» where your real run says «Deployed Source»")
BOX("ok", "You should see", [
    "<b>Status: Succeeded</b> and all the components counted, then a long table with one line per file",
    "Do this for both commands. The second folder, " + c("test-fixtures") + ", is small"])
BOX("warn", "Watch out: the second time in the same scratch org", [
    "A scratch org remembers what it holds. Deploying again can stop with " + c("SourceConflictError") + " and a message such as «114 conflicts detected» "
    "(it said 114 on 24 November, when the package was much smaller: your number will be different)",
    "Add " + c("--ignore-conflicts") + " to the deploy command. It tells the CLI to overwrite what the org holds with your files, so use it only where you do not mind that: "
    "a scratch org. Never add it to a command for a client org"])
H3("2d. Give yourself the two permission sets")
CODE("""sf org assign permset --name LOBA_AC_Campos --target-org pacoteTeste
sf org assign permset --name LOBA_Fixture_Ativos --target-org pacoteTeste""")
P("The administrator of a new scratch org cannot see the package's own fields until a permission set gives them. "
  "Skip this and about 45 tests fail with «Operation failed due to fields being inaccessible on Sobject Contact», and the run ends with "
  "«Average test coverage across all Apex Classes and Triggers is 52%, at least 75% test coverage is required». Both happened on 24 November.")
H3("2e. Run every test")
ROOM(70)
CODE("""sf apex run test --test-level RunLocalTests --code-coverage --result-format human `
  --target-org pacoteTeste --wait 90""")
OUT("""=== Test Summary
Outcome              Passed
Tests Ran            1533
Pass Rate            100%
Fail Rate            0%
Test Run Id          707Ek00003XiK93
Org Wide Coverage    95%""", "The end of the output on 2 December 2026, before the 0.4.0.2 build (some rows left out)")
BOX("ok", "You should see", [
    "A very long list with one line per test, then the coverage of each class, and at the very end the summary above. "
    "The two full runs of 2 December took 9 and 16 minutes from start to end. The summary's own line «Test Total Time» is shorter (344 seconds in the last run): it counts only the tests themselves",
    "<b>Outcome Passed</b>, <b>Fail Rate 0%</b>, and a coverage well above 75 % (this package has stayed between 93 and 95 %)"])
P("If a test fails, its line says <b>Fail</b> with the reason. Correct the code, deploy again (2c, with " + c("--ignore-conflicts") + ") and run again. To run one class only:")
CODE("""sf apex run test --class-names LOBA_PR_PedidoTest --code-coverage --result-format human `
  --target-org pacoteTeste --wait 20""")
BOX("warn", "Watch out: a client org is not the place to judge the tests", [
    "In Lobauto many of the package's tests failed on 24 November (the project's notes say 151 of 224 passed), because one of Lobauto's own validation rules refuses the tests' sample deals. "
    "That is expected. The proof is the empty scratch org, and then the build"])

H2("Step 3. Commit")
P("A commit records the files as they are now in git, on this PC, under a short message. A build takes the files as they are on the disk at that moment. "
  "Commit first, so that what ships is exactly something git can name. "
  "The very first build (0.1.0.1) was made before its commit, and it was built again from the committed files as 0.1.0.2 before the release.")
CODE("git status")
BOX("ok", "You should see", [
    "No changed file inside " + c("loba-agentes") + ", and no change in " + c("sfdx-project.json") + " that you did not make on purpose. That is what the build takes",
    "The first lines may say «Your branch is ahead of 'origin/produto/pacote-agentes' by N commits». That is normal: those commits are not on GitHub yet (step 10)",
    "Files listed under «Untracked files» outside " + c("loba-agentes") + " (for example this guide's own files) are not part of the package. Leave them, or commit them in a commit of their own",
    "Only when the list holds a real change inside " + c("loba-agentes") + " or in " + c("sfdx-project.json") + ": commit it, with the clicks below"])
BOX("click", "Click path (VS Code)", [
    "#Click the <b>Source Control</b> icon in the bar on the far left (keys: Ctrl+Shift+G)",
    "#Read the list of changed files: click one to see what changed in it",
    "#Choose the files that go into this commit (git calls this «staging»): point at a file in the list and click the <b>+</b> that appears next to it. Do this for each file you want",
    "#Type a short message that says what changed, and click <b>Commit</b>. If VS Code asks whether to stage <b>all</b> your changes, click Cancel and use the + instead"])
P("A commit stays on this PC. Sending it to GitHub (a «push») is a separate decision, in step 10.", small)

H2("Step 4. Build the version")
CODE("""sf package version create --package "LOBA Agentes" --target-dev-hub LobaDevHub `
  --installation-key-bypass --code-coverage --wait 90""")
TABLE(["Part of the command", "What it means"], [
    [c('--package "LOBA Agentes"'), "Which package. The name comes from the project file; the quotes are needed because of the space"],
    [c("--installation-key-bypass"), "Nobody needs a password to install this version. So keep the version's Id and its install link to yourself: anyone who has them and a Salesforce login "
     "can install the package in their own org. The CLI insists on either a password (a «key») or this option; this project chose no key"],
    [c("--code-coverage"), "Run the tests and store the coverage. <b>A version built without it can never be promoted</b>"],
    [c("--wait 90"), "Stay and watch for up to 90 minutes. Without it the command ends at once, without waiting, and the CLI does not write the new package alias in the project file"],
], [0.32, 0.68])
OUT("""Version create.... 90 minutes remaining until timeout. Create version status: Initializing
... Create version status: VerifyingFeaturesAndSettings
... Create version status: FinalizingPackageVersion
... Create version status: Success
Successfully created the package version [08cak000000NizdAAC]. Subscriber Package Version Id: 04tak000000xqfJAAQ
Package Installation URL: https://login.salesforce.com/packaging/installPackage.apexp?p0=04tak000000xqfJAAQ
As an alternative, you can use the "sf package install" command.""", "What the terminal printed for the build of 0.3.0 on 26 November 2026")
BOX("ok", "You should see", [
    "«Successfully created the package version» and an Id that starts with " + c("04t") + ". <b>That Id is the version.</b> Copy it somewhere",
    "The status stays on " + c("FinalizingPackageVersion") + " for most of the time. Just wait",
    "A warning about «Record types ... capitalized» is printed on every build. It is harmless"])
TABLE(["Version", "Built on", "Build time", "Coverage", "Released?"], [
    ["0.1.0.1", "24 November", "2 min 48 s", "93 %", "No: the first beta"],
    ["0.1.0.2", "24 November", "2 min 7 s", "93 %", "Yes"],
    ["0.2.0.1", "25 November", "6 min 16 s", "94 %", "Yes"],
    ["0.3.0.1", "26 November", "5 min 9 s", "95 %", "Yes"],
    ["0.4.0.1", "2 December", "8 min 51 s", "95 %", "No: two faults were found in step 7"],
    ["0.4.0.2", "2 December", "16 min 23 s", "95 %", "Yes"],
], [0.14, 0.2, 0.18, 0.14, 0.34])
P("These are the six builds of this package, as the Dev Hub records them.", small)
H3("If the terminal was closed, or the 90 minutes ran out")
P("The build goes on at Salesforce: nothing is lost. This lists today's builds, each with its status and, when it is finished, its " + c("04t") + " Id:")
CODE("sf package version create list --target-dev-hub LobaDevHub --created-last-days 0")
P("For one build, with the Id that starts with " + c("08c") + " from that list:")
CODE("sf package version create report --package-create-request-id 08c... --target-dev-hub LobaDevHub")
P("A build that finished while nobody was watching is not written in the project file. Add the line yourself under " + c("packageAliases") + ", in the shape of the lines above it: " +
  c('"LOBA Agentes@0.4.1-N": "04t..."') + " (N is your build number and 04t... is your Id: both are in the list printed by the first command above).")
BOX("warn", "Watch out", [
    "Do not start a second build because the first one looks stuck: check it with the list above",
    "Never add " + c("--skip-validation") + ". It is faster, but the CLI's own help says «you can't promote unvalidated package versions»",
    "If the build ends with the status <b>Error</b>, it gives the reason (a test that failed, coverage under 75 %, a file that does not deploy). Correct it, repeat step 2, build again"])

H2("Step 5. Read the result and commit the package alias")
P("First look at what the build wrote in the project file:")
CODE("git diff sfdx-project.json")
B(["A new line under " + c("packageAliases") + ", for example " + c('"LOBA Agentes@0.4.1-2": "04t..."') + ". That is the build you just made.",
   "The CLI also spreads the " + c("permissionSets") + " line over three lines. You do nothing about it: the check that runs when you commit puts it back on one line."])
BOX("warn", "Watch out: which name do I type from here on?", [
    "The name before the colon in that new line is <b>your package alias</b>. The number after the dash is the build number: " + c("-2") + " means the second build of 0.4.1",
    "In the commands of this guide the alias is written " + c('"LOBA Agentes@0.4.1-N"') + ". Replace it each time with your own alias (steps 5, 6, 8, 9 and Appendix A)",
    "If you did the practice run of chapter 5, your real build is <b>not</b> " + c("-1") + ": that one is the practice beta",
    "Typed as printed, with the letter N, the CLI answers «could not be resolved to an alias» and does nothing. That is on purpose "
    "(seen with the report command; the install and promote commands read the alias the same way)"])
CODE("""sf package version report --package "LOBA Agentes@0.4.1-N" --target-dev-hub LobaDevHub""")
OUT("""Name                            ver 0.4
Subscriber Package Version Id   04tak000000yvhlAAA
Package Id                      0Hoak0000007pIjCAI
Version                         0.4.0.2
Released                        true
Validation Skipped              false
Code Coverage                   95.00%
Code Coverage Met               true
Build Duration in Seconds       983.0
# MetadataFiles                 438""", "The report of 0.4.0.2 on 2 December 2026 (some rows left out)")
P("This report is of the released 0.4.0.2, so it says Released true. Your new build will say Released <b>false</b>.", small)
BOX("ok", "You should see", [
    "<b>Version</b>: the four-part number of your build",
    "<b>Released false</b>: it is a beta",
    "<b>Code Coverage Met true</b>: it may be promoted later",
    "<b>Validation Skipped false</b>"])
P("If Code Coverage Met says false, stop: do not go on to steps 6 to 9. Go back to step 2.")
P("A package alias only works inside this folder, because it is read from the project file. Anywhere else, use the " + c("04t") + " Id.", small)
P("Now commit the project file, and only that file: in Source Control, point at " + c("sfdx-project.json") + ", click the <b>+</b> next to it, type a message like the ones before it, "
  "«Record the build of LOBA Agentes 0.4.1.N (beta, not promoted yet)» with your own build number instead of N, and click <b>Commit</b>. "
  "Start the message with the words «Record the build of»: step 10 looks for them. Do not add the other files to this commit.")
ROOM(60)
P("All the versions of the package, at any time:")
CODE("""sf package version list --target-dev-hub LobaDevHub --packages "LOBA Agentes" """)
OUT("""Package Versions [6]
Version   Subscriber Package Version Id   Alias                  Released
0.1.0.1   04tak000000xN73AAE              LOBA Agentes@0.1.0-1   false
0.1.0.2   04tak000000xNBtAAM              LOBA Agentes@0.1.0-2   true
0.2.0.1   04tak000000xnBBAAY              LOBA Agentes@0.2.0-1   true
0.3.0.1   04tak000000xqfJAAQ              LOBA Agentes@0.3.0-1   true
0.4.0.1   04tak000000yoOXAAY              LOBA Agentes@0.4.0-1   false
0.4.0.2   04tak000000yvhlAAA              LOBA Agentes@0.4.0-2   true""", "What the terminal prints (four of its thirteen columns)")

H2("Step 6. Prove the upgrade in a scratch org")
P("Every client already has the version before this one. So the question is not «does it install?» but «does it install <b>over</b> the last release?». "
  "Answer it first in a scratch org: the <b>proof org</b>.")
H3("6a. Which org is your proof org?")
CODE("sf package installed list --target-org pacoteUpgrade")
B(["If the <b>Version</b> column shows the <b>last release</b> (on 2 December 2026: 0.4.0.2), your proof org is " + c("pacoteUpgrade") + ". It lives until 5 December. Go to 6b.",
   "If it shows another version (for example a practice beta from chapter 5), or the org is gone, you need a new proof org:"])
N(["Make room. When all three places are taken (" + c("sf org list") + "), delete one scratch org with the command shown in step 2a. "
   "After a practice run, the one to delete is " + c("pacoteUpgrade") + " itself, because it now holds only a beta: " + c("sf org delete scratch --target-org pacoteUpgrade") + ".",
   "Create it as in step 2b, but with " + c("--alias pacoteUpgrade2") + " (or " + c("pacoteUpgrade3") + " if that name is taken: " + c("sf alias list") + " shows the names in use). "
   "Skip 2c to 2e: nothing else goes in it.",
   "Install the <b>last release</b> in it. The last release is the newest row that says Released true in " + c("sf package version list") + " (step 5). "
   "On 2 December 2026 it is 0.4.0.2, the Id in this command:"])
CODE("""sf package install --package 04tak000000yvhlAAA --target-org pacoteUpgrade2 `
  --wait 30 --publish-wait 10 --no-prompt""")
N(["Check it: " + c("sf package installed list --target-org pacoteUpgrade2") + " must show the last release in the Version column. Your proof org is now " + c("pacoteUpgrade2") + ". "
   "(If you named it " + c("pacoteUpgrade3") + ", write that name in the command above and in this check.)"], start=4)
H3("6b. Install your new build over the last release")
P("In the two commands below, write your proof org's alias in place of " + c("<proof org>") + " (from 6a), and your package alias in place of " + c("0.4.1-N") + " (from step 5).")
CODE("""sf package install --package "LOBA Agentes@0.4.1-N" --target-org <proof org> `
  --wait 30 --publish-wait 10 --no-prompt""")
OUT("""Waiting 30 minutes for package install to complete.... 29 minutes remaining until timeout. Install status: IN_PROGRESS
...
Successfully installed package [04tak000000yvhlAAA]""", "What the terminal printed when 0.4.0.2 was installed over 0.4.0.1 in pacoteUpgrade")
CODE("sf package installed list --target-org <proof org>")
OUT("""Package Name   Namespace   Package Version ID   Version Name   Version
LOBA Agentes               04tak000000yvhlAAA   ver 0.4        0.4.0.2""", "What the terminal prints (five of its eight columns)")
BOX("ok", "You should see", [
    "«Successfully installed package» with the new " + c("04t") + " Id, after one to two minutes",
    "In the list, the <b>Version</b> column with all four parts of the new number"])
ROOM(46)
P("What the options of the install command mean:")
TABLE(["Part of the command", "What it means"], [
    [c("--wait 30"), "Stay until the install ends (up to 30 minutes). Without it the command ends at once, without waiting"],
    [c("--publish-wait 10"), "Give a brand-new version up to ten minutes to become visible to the other org"],
    [c("--no-prompt"), "Do not stop to ask. The install only has questions for packages that call outside websites, or when you ask it to delete removed components"],
], [0.28, 0.72])

H2("Step 7. Check it in a real test org, before it is permanent")
P("This step is why 0.4.0 has two builds. Build 0.4.0.1 passed every test and the upgrade proof. Then the agents were used in the test client org, as a rep would use them, "
  "and two faults of the package showed: a task was not found by its client's name, and planning a week that was already scheduled proposed the same visits again. "
  "Because 0.4.0.1 had not been promoted, the fix could still be called 0.4.0: it became build 0.4.0.2. Had it been promoted, the fix would have needed the number 0.4.1.")
ROOM(45)
P("How the check was done: the same files were deployed to " + c("migrationOrg") + ", the test client that may be written to. First a test run that changes nothing (" + c("--dry-run") + "), then the real deploy:")
CODE("""sf project deploy start --source-dir loba-agentes --target-org migrationOrg `
  --test-level NoTestRun --dry-run --wait 30""")
P("Then the same command without " + c("--dry-run") + ". " + c("--test-level NoTestRun") + " is there because the package's tests are not meant to pass in a client org (step 2).")
P("If one of the two ends with <b>Status: Failed</b>, do not promote and do not try other options: copy the whole message and ask for help. The test run (" + c("--dry-run") + ") changes nothing in the org.")
P("Then try the agents there on what changed. The test client's project is this folder, outside this repository:")
OUT(r"C:\Users\Fabio Fonseca\Documents\GitHub\migrateTeste1\migrateTeste1", "The test client's project folder")
B(["Its conversation cases are in " + c(r"verificacao\conversas") + ". How to run them is in " + c(r"docs\produto\guia-migracao-passo-a-passo.md") +
   ", section 9.4 «Draft checks, as the administrator» (and 9.5 for the published agent). Start a terminal in the client's folder, as 9.4 says. "
   "In those checks say yes only to test records: a confirmed write creates real records in migrationOrg.",
   "When the checks are done, come back: open a new terminal in " + c("LobiteOrg-pacote") + " (the prompt must end with that name) before step 8.",
   "<b>If a check fails or an answer is wrong: do not promote.</b> Correct the code in " + c("loba-agentes") + ", go back to step 2, and build again. "
   "The same number gets the next build (for example 0.4.1.3 after 0.4.1.2). Then repeat steps 5 to 7; step 6 then needs a new proof org again, because the old one now holds a beta. "
   "In the end, promote the build whose Version and Id you check in step 8.",
   "The beta itself was only ever installed in scratch orgs. Salesforce's documentation says that versions which do not meet the coverage rule install only in scratch orgs and sandboxes; "
   "whether a good beta installs in a Developer Edition org such as migrationOrg was not tried."])
BOX("warn", "Watch out: a rule to keep from now on", [
    "Only " + c("migrationOrg") + " receives code that is not released. DD Solar and Lobauto receive released versions only. "
    "(Decided on 2 December 2026. Before that, Lobauto did receive files that were not released yet.)"])

ROOM(125)
H2("Step 8. Promote")
P("First check which build the command will release. Read the report of your package alias once more:")
CODE("""sf package version report --package "LOBA Agentes@0.4.1-N" --target-dev-hub LobaDevHub""")
B(["<b>Version</b> must be the four-part number of the build you installed in step 6 and tried in step 7.",
   "<b>Subscriber Package Version Id</b> must be the " + c("04t") + " Id you wrote down in step 4.",
   "<b>Released</b> must say false.",
   "If one of them does not match, stop. A practice beta from chapter 5 (0.4.1.1, alias " + c("LOBA Agentes@0.4.1-1") + ") must never be promoted."])
P("Only then:")
CODE("""sf package version promote --package "LOBA Agentes@0.4.1-N" --target-dev-hub LobaDevHub""")
P("The CLI asks: «Are you sure you want to release package version ...? You can't undo this action. Release package (y/n)?». "
  "Type " + c("y") + " and Enter only if the check above matched. If not, type " + c("n") + ".")
OUT("Successfully promoted the package version, ID: 04tak000000yvhlAAA, to released.", "What the terminal printed for 0.4.0.2 on 2 December 2026")
BOX("warn", "Watch out: this step is permanent", [
    "A released version can never go back to beta, and its content can never change",
    "That number is used up (step 1): the next fix is 0.4.2",
    "The promotion is refused when the version was built without " + c("--code-coverage") + " or has less than 75 % coverage. Do not try again: build a new version (step 4) and repeat steps 5 to 7",
    "Promote only after steps 6 and 7"])

H2("Step 9. Install in the client orgs")
H3("With a command")
P("One org at a time, in this order, each with its own alias in " + c("--target-org") + ":")
TABLE(["Order", "Org", "Alias to type", "Note"], [
    ["1", "The test client", c("migrationOrg"), "First: if something is wrong, it shows here"],
    ["2", "Lobauto", c("LobautoOrg"), ""],
    ["3", "DD Solar", c("ddsolarOrg"), "It holds other people's data. Only a released version, only after the other two worked, and only when you have decided to. Afterwards, read-only checks and nothing else"],
], [0.1, 0.18, 0.2, 0.52])
CODE("""sf package install --package "LOBA Agentes@0.4.1-N" --target-org migrationOrg `
  --wait 30 --publish-wait 10 --no-prompt""")
P("For " + c("--package") + " use the same package alias as in step 8, or the " + c("04t") + " Id of the build. This is how every install of this project was done.")
H3("With clicks")
BOX("click", "Click path", [
    "#In the browser, open the link that the build printed in step 4: " + c("https://login.salesforce.com/packaging/installPackage.apexp?p0=") + " followed by the " + c("04t") + " Id",
    "#It asks you to log in: log in to the <b>client org</b>. (The same path after an org's own address also showed the page in two scratch orgs: the pictures below were taken that way, "
    "through the CLI's sign-in link. Typing it in a browser that is already logged in, and trying it in a client org, was not done. For a sandbox the link starts with " + c("test.salesforce.com") + "; this was not tried.)",
    "#Leave <b>Install for Admins Only</b> selected (1 in the first picture below): the reps get their access through permission sets",
    "#Click <b>Install</b> (2). When the org already has an older version, the page is titled «Upgrade LOBA Agentes» and the button reads <b>Upgrade</b> (second picture)",
    "#Wait for the page that confirms the install. If it takes long, Salesforce finishes it in the background and sends you an email"])
FIG(FIGS / "fig-instalar.png", "The install screen of LOBA Agentes in a scratch org that did not have the package (2 December 2026). (3): the screen shows «ver 0.4» and «0.4», "
    "never the four-part number. For this package it asked for no password and showed no extra checkbox; other orgs or other packages may show one more step.", 132)
FIG(FIGS / "fig-upgrade.png", "The same link in an org that already has the package. The page is titled «Upgrade LOBA Agentes». (1) The banner «An earlier version is installed». "
    "(2) The button Upgrade. Both versions appear as «ver 0.4 (0.4)»: this screen cannot tell two builds apart. That is the reason for the tip in 3.3.", 132)
FIG(FIGS / "fig-instalar-avancado.png", "«Advanced Options», opened. Leave «Compile all Apex in the org (default)» as it is.", 132)
BOX("warn", "Watch out", [
    "The package is installed in the org you log in to in that browser. Check the org's name before you click",
    "If the page is titled «Downgrade LOBA Agentes» and says «A higher version is installed», you opened the link of an older version: click <b>Cancel</b>. "
    "Salesforce's documentation says a lower version over a higher one is «not the same as a rollback, which isn't possible»",
    "The confirmation page and the email were not seen for this guide (every install here was done with the command); they are described from Salesforce's and other vendors' pages",
    "If an install ends in an error or does not finish: stop. Do not install in the other orgs, do not add other options, do not click Uninstall. Look at what the org holds with " +
    c("sf package installed list") + ", copy the whole message, and ask for help before you do anything else. This never happened in this project"])
H3("Check")
CODE("sf package installed list --target-org migrationOrg")
BOX("click", "Or in the browser", [
    "#In the client org: the gear → <b>Setup</b>",
    "#Quick Find: type " + c("Installed Packages") + " and click it (it is under Apps → Packaging)"])
FIG(FIGS / "fig-instalados.png", "Installed Packages in a scratch org with 0.4.0.2 (2 December 2026). (1) The row of the package. "
    "(2) Version Number shows 0.4. The four-part number is only in the CLI's list. The picture is cut from a wider table: only that row and its Version Number matter. "
    "The date in this picture is day/month/year: 02/12/2026 is 2 December.", 150)
BOX("warn", "Watch out: do not click Uninstall", [
    "The link at the start of that row deletes every class, label, permission set and field of the package from that org, and the data in the packaged fields is expected to go with them",
    "Salesforce refuses an uninstall when something else in the org uses a component of the package"])
H3("After the install")
P("Two of the points below give click paths (assigning a permission set, activating an agent version). Those two paths come from earlier work sessions; they were not seen on screen for this guide.", small)
B(["<b>The install is quiet.</b> It runs no tests, and it gives access to administrators only. A rep works with the agents only after getting the permission sets: "
   "Setup → Permission Sets → the set → Manage Assignments, then the button that adds users.",
   "<b>On an upgrade the rep kept his access, in the one case seen.</b> In Lobauto on 2 December the rep asked both agents ten read-only questions right after the upgrade and they answered; "
   "no permission set had been assigned again. Other orgs and other reps were not checked: after an upgrade, open one rep's permission sets and look.",
   "<b>The first install took over the classes that were already in the org.</b> When an org already held the same classes because they had been deployed loose, the install took them over "
   "without an error. This was seen three times (a scratch org and Lobauto on 24 November, Lobauto again on 26 November). Other kinds of component were not checked. "
   "An install overwrites a component that has the same name.",
   "<b>Run the package's self-check</b> (the action " + c("LOBA_AC_VerificarConfig") + "): the migration guide shows how in its section 5.4 «Run the self-check as the rep and as an administrator». "
   "On 2 December it answered «Configuração sem problemas.» in Lobauto. A warning that follows one of the client's own settings is not a fault of the package.",
   "<b>Publish the client's agent again only if its script changed</b>, and activate the new agent version yourself: Setup → Agentforce Agents → the agent → Open in Builder → "
   "the version picker → Activate."])

H2("Step 10. Close the release")
N(["<b>Tag</b> the commit the version was built from (a tag is a permanent name on one commit). " + c("git log --oneline -5") + " lists the newest commit first. "
   "Find the line «Record the build of LOBA Agentes 0.4.1.N» with the N of the build you promoted (if there are two such lines, take that one). "
   "The build commit is the line directly <b>below</b> it (the older one). Copy its short Id:"])
CODE("""git tag -a loba-agentes-0.4.1 <commit Id> -m "LOBA Agentes 0.4.1 (build 0.4.1.N, 04t...)" """)
N(["<b>The project file:</b> move " + c('"versionNumber"') + " to the next number (" + c('"0.4.2.NEXT"') + ") and " + c('"versionName"') + " with it. "
   "From now on the folder is the next version.",
   "<b>The release notes:</b> in " + c(r"docs\produto\notas-de-versao.md") + " add an entry on top, like the ones below it: a heading «0.4.1 (released 2026-MM-DD, build 0.4.1.N)», "
   "the " + c("04t") + " Id, the alias, the coverage, the tag, the commit it was built from, then what is new or fixed, the known limits, the tests, and how to upgrade.",
   "<b>The two places that name the current version.</b> On 2 December both still say 0.3.0, because they were not changed when 0.4.0 was released: set them to the version you just released. "
   "In " + c(r"docs\produto\pacote.md") + ": the line that starts with «Current version:». In " + c(r"docs\produto\README.md") + ": the row «Package version» under the heading «State on ...», and the date in that heading.",
   "<b>This guide</b> (when you next build it): add the new version to the first table of Appendix B, in " + c(r"scripts\produto\guia_pacote_pdf.py") + ".",
   "<b>Commit</b> all of it, with a message such as «LOBA Agentes 0.4.1 released (build 0.4.1.N)».",
   "<b>Push when you decide to.</b> Until then everything above is on this PC only:"], start=2)
CODE("""git push origin produto/pacote-agentes
git push origin loba-agentes-0.4.1""")
P("On 2 December 2026 the 0.4.0 release itself is only on this PC: the branch is 12 commits ahead of GitHub, and the tag " + c("loba-agentes-0.4.0") +
  " has not been pushed. The first command above sends those commits too; for the tag, also run " + c("git push origin loba-agentes-0.4.0") + ".", small)

# ------------------------------------------------------------------ 5
H1("5. A first run, to practise without risk")
P("You can do steps 2 to 6 right away, on the folder as it is, without touching any client. You will have built a real version, read it, and installed it over the last release.")
N(["Chapter 1: the folder, a PowerShell terminal, " + c("sf org list") + " shows LobaDevHub connected.",
   "Optional, 15 minutes: step 2 in " + c("pacoteTeste2") + " (reuse it as 2a says).",
   "Step 3: " + c("git status") + " shows no changed file inside " + c("loba-agentes") + " and none in " + c("sfdx-project.json") + ". <b>Do not commit anything during the practice.</b>",
   "<b>Step 4: build.</b> The version becomes <b>0.4.1.1</b>.",
   "Step 5, without its commit: look at the new alias with " + c("git diff sfdx-project.json") + " (it is " + c("LOBA Agentes@0.4.1-1") + "), then read the report.",
   "Step 6: " + c("pacoteUpgrade") + " holds 0.4.0.2 until 5 December, so it is the proof org (6a). Install the practice build in it (6b) and read the list.",
   "<b>Stop there. Do not promote.</b>",
   "Tidy up: " + c("git restore sfdx-project.json") + ". After it, " + c("git diff sfdx-project.json") + " must print nothing."])
TABLE(["What the practice costs or leaves behind", "What to do about it"], [
    ["One of the six builds of that day", "Nothing"],
    ["A beta 0.4.1.1 in the Dev Hub", "Nothing. Leave it there: it costs nothing and does no harm. The real 0.4.1 will then be build 0.4.1.2, exactly as it went with 0.1.0 and 0.4.0. "
     "It must never be promoted (step 8 checks this)"],
    ["One new alias line in " + c("sfdx-project.json"), "Remove it with " + c("git restore sfdx-project.json") + " (item 8). That command puts the file back as it was at the last commit, so use it only if you made no other change in that file. "
     "The version stays in the Dev Hub either way"],
    [c("pacoteUpgrade") + " now holds 0.4.1.1", "Nothing to clean. But it no longer holds the last release, so it cannot prove an upgrade any more. The real step 6 needs a new proof org (6a)"],
], [0.4, 0.6])
BOX("warn", "Watch out: this guide does not delete versions", [
    "A command exists to delete a version, and Salesforce lets you delete even a <b>released</b> unlocked version. A deletion is permanent, and from then on nobody can install that version, not even a new client",
    "Do not delete versions without a very good reason, and never one that says Released true in " + c("sf package version list")])
P("The folder has not changed since 0.4.0.2 was built, so this practice version holds exactly what 0.4.0 holds. A build of the very same files as the last release was not tried before. "
  "If the build ends in Error, the practice stops there: do not install or promote anything, copy the message and ask for help. " + c("git status") + " shows whether anything changed in the folder.", small)

# ------------------------------------------------------------------ 6
H1("6. Starting another package one day")
BOX("warn", "Watch out", ["Never run " + c("sf package create") + " again for LOBA Agentes. It exists (" + c(PKG_ID) + "). The steps below are for a different product"])
N(["Put the new product's metadata in a folder of its own in the project, with the same inner shape as " + c(r"loba-agentes\main\default") + ".",
   "The Dev Hub must have both switches on (chapter 2).",
   "Create the package. LOBA Agentes was made on 24 November 2026 with a command of this shape. Write your own name, folder and description:"])
CODE("""sf package create --name "My New Package" --package-type Unlocked --no-namespace `
  --path my-new-folder --target-dev-hub LobaDevHub `
  --description "One sentence about the product" """)
BOX("ok", "You should see", [
    "The new package's Id, starting with " + c("0Ho") + " (for LOBA Agentes it printed " + c(PKG_ID) + ")",
    "In " + c("sfdx-project.json") + ", written by the CLI: an entry for the folder with " + c('"package"') + ", " + c('"versionName": "ver 0.1"') + " and " +
    c('"versionNumber": "0.1.0.NEXT"') + ", and the package's name under " + c("packageAliases")])
N(["By hand, add to that entry what the CLI does not write: " + c('"definitionFile"') + " (and write that file: copy " + c("config/loba-agentes-scratch-def.json") + " and keep only "
   "the features the new product needs) and, if its tests read fields that a permission set gives, " + c('"apexTestAccess"') + ".",
   "From here on it is chapter 4. The first build will be 0.1.0.1."], start=4)
TABLE(["Choice made at creation", "What it means", "Can it change later?"], [
    [c("--package-type Unlocked"), "The kind Salesforce offers for metadata you deliver to orgs yourself. The org can still edit what it installs. The other kind, Managed, is for selling on AppExchange", "No"],
    [c("--no-namespace"), "Names keep no prefix (" + c("LOBA_AC_...") + "). The CLI's help says: «This flag is useful when you're migrating an existing org to packages. But use a namespaced package for new metadata.» "
     "This project chose no namespace on 24 November 2026", "No. A namespace is fixed when the package is created"],
    [c("--name") + " and " + c("--path"), "The package's name (it must not exist yet in the Dev Hub) and its folder", "The folder can be moved by editing the project file"],
], [0.26, 0.52, 0.22])

# ------------------------------------------------------------------ 7
H1("7. When something goes wrong")
P("Almost all of these problems happened in this project. The rows that did not happen say «not seen». The text in quotes is what the screen said.")
TABLE(["What you see", "Why", "What to do"], [
    [c(r"'C:\Program' is not recognized..."), "The terminal is Git Bash", "Use PowerShell (1.3)"],
    ["Red text with «NativeCommandError», yet the last line says «Successfully installed package»", "Windows PowerShell colours the CLI's progress text as an error when " + c("2>&1") + " is added", "It worked. Do not add " + c("2>&1") + " or pipes to " + c("sf") + " (1.4)"],
    ["A command acted on Lobauto", "No " + c("--target-org") + ": the default org of this PC is LobautoOrg", "Name the org on every command (1.4)"],
    ["«could not be resolved to an alias»", "The package alias in the command does not exist in the project file (for example the letter N was typed as printed)", "Use the alias that " + c("git diff sfdx-project.json") + " showed (step 5), or the " + c("04t") + " Id"],
    ["About 45 tests fail with «fields being inaccessible on Sobject Contact»; «Average test coverage ... is 52%, at least 75% test coverage is required»", "The two permission sets were not assigned in the scratch org", "Step 2d, then run the tests again"],
    [c("SourceConflictError") + ", «N conflicts detected»", "A second deploy to the same scratch org", "Add " + c("--ignore-conflicts") + " (scratch orgs)"],
    ["«Variable does not exist: RecordType», «Didn't understand relationship 'RecordType' in field path»", "Product code that assumed something an empty org does not have (here, record types on Opportunity)", "Correct the code: the product may only assume what every org has"],
    [c("UNABLE_TO_LOCK_ROW") + " in a few tests that pass when run alone", "Test classes running side by side lock the same rows of the standard price book", "The package's definition file makes tests run one class at a time. In another org, run the failed class again by itself"],
    ["The build command ended at once; no new alias in the project file", "No " + c("--wait"), "Use " + c("--wait 90") + ". If it already ended: step 4, «If the terminal was closed»"],
    ["«You already promoted a package version with this major.minor.patch version number...»", "A build of that number is already released", "Raise the number (step 1) and build again"],
    ["The promotion is refused", "The version was built without " + c("--code-coverage") + ", or its coverage is under 75 %. Not seen", "Do not try again. Build a new version (step 4) and repeat steps 5 to 7"],
    ["An install ends in an error or does not finish", "The message names the reason. Not seen", "Stop. Do not install in the other orgs, add no other option, do not click Uninstall. Check what the org holds with " + c("sf package installed list") + ", copy the whole message and ask for help"],
    ["The package's tests fail in a client org", "The client's own validation rules refuse the tests' sample records", "Nothing: not a fault of the package (step 2)"],
    ["After an install, the self-check reports a setting", "Often one of the client's own rules. In DD Solar on 2 December the setting " + c("Estados_Com_Pdf") + " named the status «Approved», which is not an active proposal status in that org", "Read it; change the client's settings record if it is wrong, not the package"],
    ["Tables look broken in the terminal", "They are up to 229 characters wide", "Maximise the terminal panel"],
    [c("'lint-staged' is not recognized...") + " when committing", "A newly created working copy has no " + c("node_modules") + " folder (24 November)", "This folder already has it. A new working copy needs one extra step, a link to the " + c("node_modules") + " folder: the migration guide shows it"],
    ["A new scratch org is refused", "Three are alive already (2.3). The exact message was not seen", "Delete one (step 2a) or wait for one to expire"],
    ["«Can't create package. The Dev Hub you specified doesn't have the Second-Generation Managed Packages setting enabled.»", "The second switch of the Dev Hub is off. Text from the CLI's own messages; not seen", "Section 2.2"],
    ["The install page is titled «Downgrade LOBA Agentes»", "The link of an older version was opened in an org that has a newer one. Seen while taking the pictures; nothing was clicked", "Cancel (step 9)"],
], [0.36, 0.34, 0.30], font=7.6, tight=True)

# ------------------------------------------------------------------ 8
H1("8. A release on one page")
P("Print this page and tick it as you go. The numbers are the steps of chapter 4. <b>If a box cannot be ticked, stop: do not go on to the next one.</b>")
CHECK([
    "<b>1.</b> " + c("versionNumber") + " and " + c("versionName") + " in " + c("sfdx-project.json") + " say the number I am about to release",
    "<b>2.</b> In a scratch org: package folder and fixtures deployed, the two permission sets assigned, all tests run: Outcome Passed, Fail Rate 0 %, coverage above 75 %",
    "<b>3.</b> My changes are committed. " + c("git status") + " shows no changed file inside " + c("loba-agentes") + " or in " + c("sfdx-project.json"),
    "<b>4.</b> Build with " + c("--code-coverage") + " and " + c("--wait 90") + ": «Successfully created the package version».<br/>Version Id (04t) written down: ______________________________",
    "<b>5.</b> My package alias, read from " + c("git diff sfdx-project.json") + ": ______________________ &nbsp; Version: ____________<br/>Report: Code Coverage Met true. The alias line is committed",
    "<b>6.</b> My proof org (alias ______________) showed the last release (____________) in " + c("sf package installed list") + " before the install.<br/>"
    "My build installed over it: «Successfully installed package», and the list shows the new four-part number",
    "<b>7.</b> Files deployed to migrationOrg and the agents tried there on what changed. Nothing to fix",
    "<b>8.</b> PERMANENT. The report of my alias shows the Version of item 5 and the Id of item 4, and Released false. Only then promoted:<br/>«Successfully promoted the package version ... to released»",
    "<b>9a.</b> Installed, one org at a time, each with its own alias, and checked with " + c("sf package installed list") + ":<br/>"
    "migrationOrg ______ &nbsp;&nbsp; Lobauto ______ &nbsp;&nbsp; DD Solar (other people's data: only if I decided to) ______",
    "<b>9b.</b> In each: the self-check read; one rep's permission sets looked at; the agent published again only if its script changed; the new agent version activated by me",
    "<b>10a.</b> Tag " + c("loba-agentes-x.y.z") + " made; the project file moved to the next " + c(".NEXT") + "; release notes, " + c("pacote.md") + " and " + c("README.md") + " updated; committed",
    "<b>10b.</b> Pushed the branch and the tag (when I decide)",
])

# ------------------------------------------------------------------ A
H1("Appendix A. The commands of a release, in order")
BOX("warn", "Watch out: a list to look commands up in, not a script", [
    "Never paste this page into the terminal in one go. Step 4 (a build, one of six a day), step 8 (promote, permanent) and step 9 (an install in a client) cannot be undone: "
    "type them one at a time, after the checks of the step before",
    "Replace " + c("0.4.1-N") + " with your own package alias, " + c("04t...") + " with your own Id, " + c("<proof org>") + " with your proof org's alias (step 6a) and " + c("<commit Id>") + " with the short Id of the build commit",
    "The scratch org " + c("pacoteTeste") + " is the name for a new one. To reuse a living one, write its alias instead (" + c("pacoteTeste2") + "), skip the " + c("sf org create scratch") +
    " line and the two " + c("sf org assign permset") + " lines, and add " + c("--ignore-conflicts") + " to the two deploy lines",
    "Commands used less often are in their chapters: log in again (1.5), open the Dev Hub (2.2), delete a scratch org (step 2a), look at a build later (step 4), make a new proof org (step 6a), create a package (chapter 6)"])
P("All typed in PowerShell, in " + c(REPO) + ". Lines that start with # are notes, not commands.")
CODE("""# --- look around (changes nothing)
sf --version
sf config list
sf org list
sf org list limits --target-org LobaDevHub
sf package list --target-dev-hub LobaDevHub
sf package version list --target-dev-hub LobaDevHub --packages "LOBA Agentes" """)
CODE("""# --- step 2: test in a scratch org
sf org create scratch --definition-file config/loba-agentes-scratch-def.json `
  --alias pacoteTeste --duration-days 7 --target-dev-hub LobaDevHub --wait 15
sf project deploy start --source-dir loba-agentes --target-org pacoteTeste --wait 30
sf project deploy start --source-dir test-fixtures --target-org pacoteTeste --wait 30
sf org assign permset --name LOBA_AC_Campos --target-org pacoteTeste
sf org assign permset --name LOBA_Fixture_Ativos --target-org pacoteTeste
sf apex run test --test-level RunLocalTests --code-coverage --result-format human `
  --target-org pacoteTeste --wait 90

# --- step 3: commit
git status""")
CODE("""# --- step 4: build (one of six a day)
sf package version create --package "LOBA Agentes" --target-dev-hub LobaDevHub `
  --installation-key-bypass --code-coverage --wait 90
sf package version create list --target-dev-hub LobaDevHub --created-last-days 0

# --- step 5: read your alias, read the report, commit the alias
git diff sfdx-project.json
# 0.4.1-N is only an example: use the last alias in sfdx-project.json
sf package version report --package "LOBA Agentes@0.4.1-N" --target-dev-hub LobaDevHub""")
CODE("""# --- step 6: upgrade proof
# the Version column of this first command MUST show the LAST RELEASE (0.4.0.2 on 2 December 2026).
# If it shows anything else, STOP and read step 6a: do not run the install line
sf package installed list --target-org <proof org>
sf package install --package "LOBA Agentes@0.4.1-N" --target-org <proof org> `
  --wait 30 --publish-wait 10 --no-prompt
sf package installed list --target-org <proof org>

# --- step 7: the same files in the test client: a test run first...
sf project deploy start --source-dir loba-agentes --target-org migrationOrg `
  --test-level NoTestRun --dry-run --wait 30
# ...then the same, for real, after the test run succeeded
sf project deploy start --source-dir loba-agentes --target-org migrationOrg `
  --test-level NoTestRun --wait 30""")
NEWPAGE()
P("<b>From here on: the steps that cannot be undone.</b> One command at a time, each after the check written above it.")
CODE("""# --- step 8: promote. PERMANENT.
# First the report: Version and Id must be the build you tested, Released must say false
sf package version report --package "LOBA Agentes@0.4.1-N" --target-dev-hub LobaDevHub
# Only then (it asks y/n: answer y only if the report matched)
sf package version promote --package "LOBA Agentes@0.4.1-N" --target-dev-hub LobaDevHub""")
CODE("""# --- step 9: install, one org at a time: migrationOrg first, then LobautoOrg.
# ddsolarOrg only if you decided to (it holds other people's data)
sf package install --package "LOBA Agentes@0.4.1-N" --target-org migrationOrg `
  --wait 30 --publish-wait 10 --no-prompt
sf package installed list --target-org migrationOrg

# --- step 10: close
git log --oneline -5
# the build commit is the line directly BELOW the one that starts «Record the build of»
git tag -a loba-agentes-0.4.1 <commit Id> -m "LOBA Agentes 0.4.1 (build 0.4.1.N, 04t...)"
git push origin produto/pacote-agentes
git push origin loba-agentes-0.4.1""")

# ------------------------------------------------------------------ B
H1("Appendix B. The names and Ids of this project")
TABLE(["Version", "Version Id (04t)", "Package alias", "Built", "State", "Git tag"], [
    ["0.1.0.1", c("04tak000000xN73AAE"), c("LOBA Agentes@0.1.0-1"), "24 Nov", "beta", ""],
    ["0.1.0.2", c("04tak000000xNBtAAM"), c("LOBA Agentes@0.1.0-2"), "24 Nov", "<b>released</b>", c("loba-agentes-0.1.0")],
    ["0.2.0.1", c("04tak000000xnBBAAY"), c("LOBA Agentes@0.2.0-1"), "25 Nov", "<b>released</b>", c("loba-agentes-0.2.0")],
    ["0.3.0.1", c("04tak000000xqfJAAQ"), c("LOBA Agentes@0.3.0-1"), "26 Nov", "<b>released</b>", c("loba-agentes-0.3.0")],
    ["0.4.0.1", c("04tak000000yoOXAAY"), c("LOBA Agentes@0.4.0-1"), "2 Dec", "beta", ""],
    ["0.4.0.2", c(V040), c("LOBA Agentes@0.4.0-2"), "2 Dec", "<b>released</b>", c("loba-agentes-0.4.0")],
], [0.1, 0.22, 0.25, 0.09, 0.12, 0.22], font=8)
TABLE(["Org alias in the CLI", "What it is", "What it may receive"], [
    [c("LobaDevHub"), "The Dev Hub: a free Developer Edition org. It owns the package", "Builds and promotions. Nothing is installed in it"],
    [c("pacoteTeste2") + ", " + c("pacoteTeste3") + ", " + c("pacoteUpgrade"), "Scratch orgs. They expire on 11, 6 and 5 December 2026", "Anything"],
    [c("migrationOrg"), "The test client that may be written to", "Files that are not released yet (step 7), then the released version"],
    [c("ddsolarOrg"), "A client with other people's data. " + c("sf org list") + " shows this org under another of its aliases, " + c("portoworkOrg") + "; both names work in " + c("--target-org") + ". " +
     c("sf alias list") + " shows every alias", "Released versions only, then read-only checks"],
    [c("LobautoOrg"), "A client. Also the default org of this PC", "Released versions only (from 2 December 2026)"],
], [0.3, 0.42, 0.28])
P("Every path below starts at " + c(REPO) + ".", small)
TABLE(["What", "Where"], [
    ["The package's folder", c("loba-agentes")],
    ["The project file", c("sfdx-project.json")],
    ["The shape of the build's org", c(r"config\loba-agentes-scratch-def.json")],
    ["The release notes", c(r"docs\produto\notas-de-versao.md")],
    ["The package's own reference, and its test rules", c(r"docs\produto\pacote.md") + ", " + c(r"docs\produto\testes.md")],
    ["Installing and fitting a client", c(r"docs\produto\guia-migracao-passo-a-passo.md") + ", " + c(r"docs\produto\instalar-num-cliente.md")],
    ["This guide's source (change it and build again)", c(r"scripts\produto\guia_pacote_pdf.py") + ", pictures in " + c(r"docs\produto\guia-pacote-figuras")],
    ["Package Id (0Ho)", c(PKG_ID)],
    ["Install link of 0.4.0", "<font name='Mono' size='7.4'>https://login.salesforce.com/packaging/installPackage.apexp?p0=</font><br/>with " + c(V040) + " written straight after the = sign, with no space"],
], [0.4, 0.6])

# ------------------------------------------------------------------ C
H1("Appendix C. What this guide could not check")
P("The text says each of these things with care. They are listed here together, so that you know which statements are less certain.")
B(["<b>The Dev Hub's switches before they were turned on.</b> The pictures show the page with both already on. The steps to turn them on are Salesforce's own words.",
   "<b>A beta outside scratch orgs.</b> The betas of this project were installed in scratch orgs only. Whether a beta that passed the coverage rule installs in a Developer Edition or production org was not tried. The safe rule: promote first.",
   "<b>The daily counters.</b> The limit of six builds and six scratch orgs a day is documented (for scratch orgs, counted over the last 24 hours). The «Remaining» numbers the CLI prints for them did not move on a day with two builds. "
   "Whether a failed build counts is not documented.",
   "<b>How long a Developer Edition org may stay unused</b> before Salesforce lets it expire.",
   "<b>Deleting a scratch org, deleting a version, uninstalling the package.</b> The commands exist and their options were checked, but none was ever run in this project. "
   "Salesforce says an uninstall deletes all components of the package; that the data of the three packaged fields is lost is expected, not tried.",
   "<b>The confirmation page and the email of a browser install</b>, the link for a sandbox, and what the install screen shows in a client org as opposed to a scratch org (for example an extra checkbox).",
   "<b>The message of a scratch org refused</b> because three are alive, and <b>the message of a build whose wait ran out</b> (the CLI's files say it prints the command to check the build).",
   "<b>What an upgrade does to something a client changed after installing</b> (an edited class, or an edited settings record that the package ships). Salesforce's documentation says a component "
   "with the same name is overwritten. This is why the package ships its settings types empty.",
   "<b>That the first install takes over other kinds of component than Apex classes</b> (seen for classes only), and <b>the permission-set assignments after an upgrade</b> (seen to stay for one rep in Lobauto).",
   "<b>The click paths for assigning a permission set and for activating an agent version</b> (from earlier work sessions, not seen on screen for this guide).",
   "<b>A build of the very same files as the last release</b> (chapter 5).",
   "<b>Whether Agent Script agents can travel in a package at all.</b> The project's notes quote a sentence of Salesforce's packaging guide saying they cannot; it was not looked up again for this guide."])
P("Sources: the CLI's own help and message files on this PC (version 2.159.7); read-only commands against LobaDevHub and the scratch orgs on 2 December 2026; "
  "Salesforce DX Developer Guide, chapter «Unlocked Packages», and the Salesforce CLI Setup Guide (versions current that day); VS Code's documentation; "
  "the records of this project's work sessions from 24 November to 2 December 2026.", small)

# ------------------------------------------------------------------ build
build(OUT_FILE, "Making the LOBA Agentes package yourself", "Making the LOBA Agentes package yourself · hands-on guide",
      author="Fábio Fonseca", subject="How to test, build, release and install a version of the unlocked package LOBA Agentes")
