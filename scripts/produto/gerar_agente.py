"""Writes a client's agent script from the product's template and the client's values file.

The template (docs/produto/modelos/*.agent) is the agent script every client starts from: the structure (variables,
router, the saves the script runs, the tools and the action definitions) is the product's and is the same for every
client; what a client says in its own words (who the company is, its examples, its field labels, what the agent
refuses) comes from the client's values file. So a product fix reaches every client by generating again, and a
client's script is never edited by hand.

Usage (from the product's repo root, with python -I):
  gerar_agente.py <modelo.agent> <valores.json> <saida.agent> [--config <pasta customMetadata>] [--check]
  gerar_agente.py --selftest

  --config  the client's customMetadata folder: a capability the values file does not name is on when the
            LOBA_Config_Org record that decides it has a value (see CAPACIDADES), and off when it has none.
            Only the capabilities the template names count: a template that never says «planeador» is not
            made to depend on its setting.
  --check   writes nothing: compares what would be generated with <saida.agent> and exits 1 when they differ
            (the script was edited by hand, or the template or the values changed since it was generated).
            Pass the same --config as when generating. Exit 2 means the run itself failed (a missing file, a
            mistyped option, a values file the template refuses).

What the template may hold (a directive is a line whose only text is `#{{...}}`; directives never reach the output):
  {{nome}}             a value: values file, "valores": {"nome": "..."}. A name with no value stops the run.
  #{{bloco NOME}}      a named block, closed by #{{fim}}. The lines between are the product's neutral wording; the
                       values file may replace them: "blocos": {"NOME": ["line", "line"]} (lines without the block's
                       indentation, which is the directive's).
  #{{se CAP}}          kept only when capability CAP is on, closed by #{{fim}}. "capacidades": {"CAP": true}.
  #{{se nao CAP}}      kept only when capability CAP is off.
  {{?CAP|text}}        inside a line: the text is kept only when capability CAP is on; {{?!CAP|text}} only when it
                       is off. The text may hold {{values}} and other inline texts; it ends at the first «}}» that
                       no «{{» inside it opened. The capabilities a client's script may switch are listed
                       in CAPACIDADES (from the settings) and in the values file ("capacidades").
  {{ferramentas_rever}} is worked out when the values file does not give it: the review tools, with the asset
                       one ({{rever_ativo}}) only when the capability «ativos» is on.
  #{{sim}}             the yes key: the `if` chain that recognises a plain yes, built from "sim" (a list of phrases;
                       DEFAULT_SIM when absent) in every usual spelling (capital, final stop or exclamation mark).
                       "sim_mais" adds phrases after those (the area's own words, e.g. «marca»); a phrase may also be a list of
                       exact words, each written as it must be recognised (no other spelling is added).
  #{{sim_simples}}     the same chain for an area that deletes or cancels: a bare sim, Sim or SIM (each with an
                       optional . or !) also sets sim_turno, which is what lint rule R10 lets a delete ask for;
                       every other word sets confirmado_turno alone. The list must hold the word «sim».
  #{{nao}}             the short-no chain: "nao" (DEFAULT_NAO when absent) sets nao_turno.
  #{{nao_obrigado}}    the same, with a thanks counted as a no: "agradecimentos" (DEFAULT_AGRADECIMENTOS when absent)
                       first, then the no words.
  "manter_marcas"      in the values file: true keeps the `# bloco: NAME` comment lines the template carries (they
                       tell a maintainer which package block a region comes from); by default they are left out.
  "substituicoes"      in the values file: [["exact text", "its replacement"], ...], applied to the finished script
                       (for the odd label inside an action definition), every occurrence, all pairs in one pass.
                       A text that is not found stops the run. Use whole phrases, never a short word.

The result still goes through `sf agent validate authoring-bundle` and specs/conversas/lint_agent.py.
"""

import html
import io
import json
import os
import re
import sys

# A capability the values file does not name follows the client's settings: on when this record has a value, or,
# for the planner, only when its value is «Sim» (a «Não» must not switch it on). Only a capability the template
# names is looked up at all.
CAPACIDADES = {
    "ativos": ("Campo_Ativo_Linha", False),
    "gerar_pdf": ("Pagina_Pdf_Proposta", False),
    "planeador": ("Capacidade_Planeador", True),
}

# The plain go-aheads, one per message. Only these save a review: see docs/produto/propostas-escrita.md.
DEFAULT_SIM = [
    "sim", "ok", "okay", "yes", "confirmo", "confirmado", "pode ser", "avança", "isso", "isso mesmo", "é isso",
    "certo", "claro", "exato", "está bem", "tudo certo", "de acordo", "siga", "vai em frente",
    "grava", "regista", "pode", "podes", "pode gravar", "podes gravar", "pode registar", "podes avançar", "podes criar",
    "sim, grava", "sim, regista", "sim, cria", "sim, avança", "sim, pode", "sim, podes", "sim, muda", "sim, altera",
    "sim, aprova", "sim, por favor", "ok, grava", "ok, regista", "ok, cria", "ok, avança",
]  # fmt: skip

# The short no (and the thanks that counts as one in an area that deletes): see docs/produto/modelos/.
DEFAULT_NAO = [
    "não", "nao", "não, obrigado", "não obrigado", "esquece", "deixa", "deixa estar", "deixa lá", "cancela",
    "cancelar", "melhor não", "afinal não", "não apagues", "não apaga", "nada", ["NÃO", "NAO"], "não quero",
    "não, deixa", "não, deixa estar", "não, esquece", "não, cancela", "agora não", "não é preciso",
    "nao, obrigado", "nao obrigado", "não, não", "nem pensar", "deixa ficar", "afinal não quero",
    "não apagues nada", "não, afinal não",
]  # fmt: skip
DEFAULT_AGRADECIMENTOS = [
    "obrigado", "obrigada", "muito obrigado", "muito obrigada", "obrigadão", ["ok, obrigado", "Ok, obrigado"],
    ["ok obrigado", "Ok obrigado"], ["ok, obrigada", "Ok, obrigada"], ["ok obrigada", "Ok obrigada"],
]  # fmt: skip

DIRECTIVE = re.compile(r"^(\s*)#\{\{(.+?)\}\}\s*$")
VALUE = re.compile(r"\{\{([A-Za-z0-9_]+)\}\}")
MARK = re.compile(r"^\s*# bloco: [A-Za-z0-9_]+\s*$")
BARE_SIM = re.compile(r"^(?:sim|Sim|SIM)[.!]?$")
SE_REFERENCE = re.compile(r"^\s*#\{\{se (?:nao )?([A-Za-z0-9_]+)\}\}\s*$", re.M)
INLINE_REFERENCE = re.compile(r"\{\{\?!?([A-Za-z0-9_]+)\|")


class Erro(Exception):
    pass


def spellings(phrase):
    """A phrase as people type it: lower case, with a capital, «OK» for «ok», each with no mark, a stop or «!».
    However the list wrote it («Sim», «sim.»), the forms start from the bare lower-case phrase."""
    phrase = phrase.strip().rstrip(".!").strip().lower()
    forms = [phrase, phrase[:1].upper() + phrase[1:]]
    if phrase.split(",")[0] in ("ok", "sim"):
        head, _, tail = phrase.partition(",")
        forms.append(head.upper() + (("," + tail) if tail else ""))
    seen = []
    for form in forms:
        for end in ("", ".", "!"):
            if form + end not in seen:
                seen.append(form + end)
    return seen


def words_of(items, what):
    """The words a list of phrases stands for, in order, with no word twice. A phrase (a string) is spelled in every
    usual way; a list of exact words is kept as written, each with no mark, a stop and «!»."""
    words = []
    for item in items:
        if isinstance(item, list):
            forms = []
            for exact in item:
                exact = str(exact).strip().rstrip(".!").strip()
                if not exact:
                    raise Erro("an empty word in the values file (%s)" % what)
                forms.extend(exact + end for end in ("", ".", "!"))
        else:
            if not str(item).strip().rstrip(".!").strip():
                raise Erro("an empty yes phrase in the values file (\"sim\")" if what == "sim" else "an empty phrase in the values file (%s)" % what)
            forms = spellings(str(item))
        for form in forms:
            if '"' in form or "\\" in form:
                raise Erro("a phrase cannot hold a double quote or a backslash: " + form)
            if form not in words:
                words.append(form)
    return words


def chain_lines(items, indent, what, sets, bare_sets=None):
    """The `if` chain of a set of words, six comparisons per line, each followed by its `set` lines. With bare_sets,
    the bare sim, Sim and SIM of a line go in an `if` of their own, first, with those `set` lines."""
    words = words_of(items, what)
    if bare_sets is not None and not any(BARE_SIM.match(w) for w in words):
        raise Erro("the yes list has no «sim»: the area that deletes needs a bare sim (values file, \"sim\")")
    lines = []

    def emit(group, setting):
        tests = " or ".join('@system_variables.user_input == "%s"' % w for w in group)
        lines.append("%sif %s:" % (indent, tests))
        lines.extend("%s    set @variables.%s = @variables.turno" % (indent, name) for name in setting)

    for start in range(0, len(words), 6):
        chunk = words[start : start + 6]
        if bare_sets is not None:
            bare = [w for w in chunk if BARE_SIM.match(w)]
            if bare:
                emit(bare, bare_sets)
            chunk = [w for w in chunk if not BARE_SIM.match(w)]
        if chunk:
            emit(chunk, sets)
    return lines


def yes_lines(phrases, indent):
    """The `if` chain of the yes key, six comparisons per line."""
    return chain_lines(phrases, indent, "sim", ["confirmado_turno"])


def config_values(folder):
    """The client's LOBA_Config_Org records: {key: its text value, LOBA_Valor__c} ("" when the record has none).
    A folder that is missing or holds no such record stops the run: it would switch every capability off unseen."""
    if not os.path.isdir(folder):
        raise Erro("--config: the folder does not exist: " + folder)
    found = {}
    for name in sorted(os.listdir(folder)):
        match = re.match(r"LOBA_Config_Org\.(.+)\.md-meta\.xml$", name)
        if not match:
            continue
        text = io.open(os.path.join(folder, name), encoding="utf-8-sig").read()
        value = ""
        for field, body in re.findall(r"<field>(\w+)</field>\s*<value[^>]*?(?:/>|>(.*?)</value>)", text, re.S):
            if field == "LOBA_Valor__c" and body:
                value = html.unescape(body).strip()
        found[match.group(1)] = value
    if not found:
        raise Erro("--config: no LOBA_Config_Org.*.md-meta.xml record in " + folder)
    return found


def config_on(name, config):
    """Whether the setting behind a capability switches it on (see CAPACIDADES)."""
    key, only_sim = CAPACIDADES[name]
    value = config.get(key, "")
    return value.strip().lower() == "sim" if only_sim else bool(value)


def referenced(template):
    """The capabilities a template names (a region, an inline text, or the review tools that depend on «ativos»)."""
    names = set(SE_REFERENCE.findall(template)) | set(INLINE_REFERENCE.findall(template))
    if "{{ferramentas_rever}}" in template:
        names.add("ativos")
    return names


def resolve_capabilities(template, values, config):
    """{capability: bool}: the values file's, then, for each one the template names that has a setting, the setting
    (on without --config). A capability the template never names is not asked for."""
    capabilities = dict(values.get("capacidades", {}))
    for name in CAPACIDADES:
        if name not in capabilities and name in referenced(template):
            capabilities[name] = config_on(name, config) if config is not None else True
    return capabilities


def expand_inline(line, capabilities, number):
    """The inline texts of a line: {{?CAP|text}} kept when CAP is on, {{?!CAP|text}} when it is off."""
    out, at = [], 0
    while True:
        found = line.find("{{?", at)
        if found < 0:
            out.append(line[at:])
            return "".join(out)
        out.append(line[at:found])
        bar = line.find("|", found)
        name = line[found + 3 : bar] if bar > 0 else ""
        negated = name.startswith("!")
        name = name.lstrip("!")
        if not re.fullmatch(r"[A-Za-z0-9_]+", name):
            raise Erro("line %d: an inline text must read {{?capability|text}} or {{?!capability|text}}" % number)
        if name not in capabilities:
            raise Erro("line %d: capability «%s» has no value (values file, \"capacidades\")" % (number, name))
        depth, at = 0, bar + 1
        while at < len(line):
            if line.startswith("{{", at):
                depth += 1
                at += 2
            elif line.startswith("}}", at):
                if depth == 0:
                    break
                depth -= 1
                at += 2
            else:
                at += 1
        else:
            raise Erro("line %d: an inline text is never closed by }}" % number)
        if bool(capabilities[name]) != negated:
            out.append(expand_inline(line[bar + 1 : at], capabilities, number))
        at += 2


def generate(template, values, config=None):
    blocks = values.get("blocos", {})
    scalars = values.get("valores", {})
    capabilities = resolve_capabilities(template, values, config)
    keep_marks = bool(values.get("manter_marcas"))
    # The review tools the instructions name: the asset one only when the client has assets on its deal lines.
    scalars = dict(scalars)
    if "ferramentas_rever" not in scalars:
        tools = ["rever_criar", "rever_alterar", "rever_estado", "rever_negocio"]
        if capabilities.get("ativos") and scalars.get("rever_ativo"):
            tools.append(str(scalars["rever_ativo"]))
        scalars["ferramentas_rever"] = ", ".join(tools + ["rever_decisao"])
    yes_words = values.get("sim") or DEFAULT_SIM
    yes_words = list(yes_words) + list(values.get("sim_mais", []))
    no_words = values.get("nao") or DEFAULT_NAO
    thanks_words = values.get("agradecimentos") or DEFAULT_AGRADECIMENTOS
    chains = {
        "sim": lambda indent: chain_lines(yes_words, indent, "sim", ["confirmado_turno"]),
        "sim_simples": lambda indent: chain_lines(yes_words, indent, "sim", ["confirmado_turno"], ["confirmado_turno", "sim_turno"]),
        "nao": lambda indent: chain_lines(no_words, indent, "nao", ["nao_turno"]),
        "nao_obrigado": lambda indent: chain_lines(list(thanks_words) + list(no_words), indent, "nao", ["nao_turno"]),
    }
    out, stack, used_blocks, missing = [], [], set(), set()
    for number, line in enumerate(template.split("\n"), 1):
        directive = DIRECTIVE.match(line)
        if directive:
            indent, words = directive.group(1), directive.group(2).split()
            keeping = all(frame["keep"] for frame in stack)
            if words == ["fim"]:
                if not stack:
                    raise Erro("line %d: #{{fim}} closes nothing" % number)
                stack.pop()
            elif words[0] == "se" and (len(words) == 2 or (len(words) == 3 and words[1] == "nao")):
                if words[-1] not in capabilities:
                    raise Erro("line %d: capability «%s» has no value (values file, \"capacidades\")" % (number, words[-1]))
                stack.append({"keep": bool(capabilities[words[-1]]) != (len(words) == 3)})
            elif words[0] == "bloco" and len(words) == 2:
                override = blocks.get(words[1])
                used_blocks.add(words[1])
                if override is not None and keeping:
                    if isinstance(override, str):
                        override = override.split("\n")
                    out.extend((indent + text) if text else "" for text in override)
                stack.append({"keep": override is None})
            elif len(words) == 1 and words[0] in chains:
                if keeping:
                    out.extend(chains[words[0]](indent))
            else:
                raise Erro("line %d: unknown directive %s" % (number, line.strip()))
            continue
        text = expand_inline(line, capabilities, number)
        if all(frame["keep"] for frame in stack) and (keep_marks or not MARK.match(line)):
            out.append(text)
    if stack:
        raise Erro("%d directive(s) never closed by #{{fim}}" % len(stack))
    unknown = sorted(set(blocks) - used_blocks)
    if unknown:
        raise Erro("the values file names blocks the template does not have: " + ", ".join(unknown))

    def fill(match):
        if match.group(1) not in scalars:
            missing.add(match.group(1))
            return match.group(0)
        return str(scalars[match.group(1)])

    text = VALUE.sub(fill, "\n".join(out))
    if missing:
        raise Erro("values missing in the values file (\"valores\"): " + ", ".join(sorted(missing)))
    left = re.search(r"#?\{\{.{0,40}", text)
    if left:
        raise Erro("left in the script (a directive that is not alone on its line, or a value written with spaces): " + left.group(0))
    # Every replacement is looked for in the script as it is here, and all are made in one pass (the longest text
    # first), so one replacement never rewrites what another put there.
    pairs = {}
    for old, new in values.get("substituicoes", []):
        if not old or old not in text:
            raise Erro("a replacement's text is not in the script: " + old[:80])
        pairs[old] = new
    if pairs:
        pattern = "|".join(re.escape(old) for old in sorted(pairs, key=len, reverse=True))
        text = re.sub(pattern, lambda found: pairs[found.group(0)], text)
    return text


def parse_args(args):
    """(the three paths, the --config folder or None, whether --check). Anything else stops the run: a mistyped
    --check would otherwise write over the script it was meant to compare."""
    paths, config, check, index = [], None, False, 0
    while index < len(args):
        arg = args[index]
        if arg == "--check":
            check = True
        elif arg == "--config":
            index += 1
            if index >= len(args) or args[index].startswith("--"):
                raise Erro("--config needs a folder")
            config = args[index]
        elif arg.startswith("--"):
            raise Erro("unknown option %s (the options are --config <folder>, --check and --selftest)" % arg)
        else:
            paths.append(arg)
        index += 1
    if len(paths) != 3:
        raise Erro("three paths are needed: the template, the values file and the script to write or check")
    return paths, config, check


def selftest():
    template = "\n".join([
        "a: {{nome}}",
        "    #{{sim}}",
        "  #{{bloco b1}}",
        "  neutral {{nome}}",
        "  #{{fim}}",
        "  #{{bloco b2}}",
        "  kept",
        "  #{{fim}}",
        "#{{se ativos}}",
        "assets",
        "  #{{bloco b3}}",
        "  inner",
        "  #{{fim}}",
        "#{{fim}}",
        "#{{se stock}}",
        "stock label",
        "#{{fim}}",
        "end",
    ])  # fmt: skip
    values = {"valores": {"nome": "X"}, "blocos": {"b1": ["one", "", "two"], "b3": "x"}, "sim": ["ok", "sim, cria"],
              "capacidades": {"stock": True}, "substituicoes": [["stock label", "em stock"]]}  # fmt: skip
    failures = []

    def expect(what, got, wanted):
        if got != wanted:
            failures.append("%s: got %r, wanted %r" % (what, got, wanted))

    lines = generate(template, values, {"Campo_Ativo_Linha": ""}).split("\n")
    expect("value", lines[0], "a: X")
    expect("yes line", lines[1].startswith('    if @system_variables.user_input == "ok" or @system_variables.user_input == "ok."'), True)
    expect("yes forms", spellings("ok"), ["ok", "ok.", "ok!", "Ok", "Ok.", "Ok!", "OK", "OK.", "OK!"])
    expect("yes forms with a comma", spellings("sim, cria")[-1], "SIM, cria!")
    expect("yes set line", lines[2], "        set @variables.confirmado_turno = @variables.turno")
    rest = lines[lines.index("  one") :]
    expect("override and default", rest, ["  one", "", "  two", "  kept", "em stock", "end"])
    expect("capability from config", "assets" in generate(template, values, {"Campo_Ativo_Linha": "Viatura__c"}), True)
    expect("override inside a capability", "  x" in generate(template, values, {"Campo_Ativo_Linha": "V"}), True)
    for bad, why in [
        (dict(values, valores={}), "missing value"),
        (dict(values, blocos={"nope": []}), "unknown block"),
        (dict(values, substituicoes=[["absent", "x"]]), "replacement not found"),
    ]:
        try:
            generate(template, bad, {})
            failures.append(why + ": no error")
        except Erro:
            pass
    # A region for when a capability is off, and the list of review tools worked out from the capabilities.
    off, on = {"Campo_Ativo_Linha": ""}, {"Campo_Ativo_Linha": "Viatura__c"}
    expect("se nao: kept when off", generate("#{{se nao ativos}}\nno assets\n#{{fim}}", {}, off), "no assets")
    expect("se nao: dropped when on", generate("#{{se nao ativos}}\nno assets\n#{{fim}}\nend", {}, on), "end")
    expect("review tools with assets", generate("{{ferramentas_rever}}", {"valores": {"rever_ativo": "rever_x"}}, on), "rever_criar, rever_alterar, rever_estado, rever_negocio, rever_x, rever_decisao")
    expect("review tools without assets", generate("{{ferramentas_rever}}", {"valores": {"rever_ativo": "rever_x"}}, off), "rever_criar, rever_alterar, rever_estado, rever_negocio, rever_decisao")
    # Found by the review of 2026-11-25.
    expect("a phrase typed with a capital gives the same forms", spellings("Sim"), spellings("sim"))
    expect("a phrase typed with its mark gives the same forms", spellings("sim."), spellings("sim"))
    expect("replacements see the template's text, not each other's", generate("AAA BBB", {"substituicoes": [["AAA", "BBB"], ["BBB", "C"]]}, {}), "BBB C")
    # Added for the sales assistant's template (F5).
    plain = "x\n#{{se planeador}}\nplanner\n#{{fim}}"
    for setting, wanted in [("Sim", True), ("sim", True), ("SIM ", True), ("Não", False), ("Nao", False), ("", False), ("Sim, depois", False)]:
        expect("planner setting %r" % setting, "planner" in generate(plain, {}, {"Capacidade_Planeador": setting}), wanted)
    expect("planner with no record", "planner" in generate(plain, {}, {"Outra": "Sim"}), False)
    expect("planner with no --config", "planner" in generate(plain, {}, None), True)
    expect("the values file wins over the setting", "planner" in generate(plain, {"capacidades": {"planeador": True}}, {"Capacidade_Planeador": ""}), True)
    expect("a capability the template never names is not asked for", resolve_capabilities("no regions", {}, {}), {})
    expect("only the named ones are asked for", sorted(resolve_capabilities("#{{se ativos}}\n#{{fim}}", {}, {})), ["ativos"])
    expect("an inline text of a capability that is on", generate("a{{?planeador|, b {{n}}}}c", {"valores": {"n": "N"}, "capacidades": {"planeador": True}}), "a, b Nc")
    expect("an inline text of a capability that is off", generate("a{{?planeador|, b {{n}}}}c", {"valores": {"n": "N"}, "capacidades": {"planeador": False}}), "ac")
    expect("an inline text for when it is off", generate("a{{?!planeador|, b}}c", {"capacidades": {"planeador": False}}), "a, bc")
    expect("inline texts inside one another", generate("{{?a|1{{?!b|2}}{{?b|3}}}}", {"capacidades": {"a": True, "b": False}}), "12")
    no_chain = generate("  #{{nao}}", {"nao": ["não", ["NÃO"]]}).split("\n")
    expect("the no chain", [l.split('"')[1] for l in no_chain if l.strip().startswith("if")], ["não", "NÃO"])
    expect("the no chain sets nao_turno", no_chain[1], "      set @variables.nao_turno = @variables.turno")
    expect("the default no words are all there", generate("#{{nao}}", {}).count('user_input == "nem pensar"'), 1)
    expect("the thanks come first in the no chain with thanks", generate("#{{nao_obrigado}}", {"nao": ["não"], "agradecimentos": ["obrigado"]}).split('"')[1], "obrigado")
    simple = generate("#{{sim_simples}}", {"sim": ["sim", "ok"]}).split("\n")
    expect("the bare sim comes first", simple[0].startswith('if @system_variables.user_input == "sim" or') and simple[0].count(" or ") == 5, True)
    expect("the bare sim sets sim_turno too", simple[1:3], ["    set @variables.confirmado_turno = @variables.turno", "    set @variables.sim_turno = @variables.turno"])
    expect("only the bare sim sets sim_turno", "\n".join(simple).count("sim_turno"), 2)
    expect("every other word sets confirmado_turno alone", "\n".join(simple).count("confirmado_turno"), 4)
    for bad_call, why in [
        (lambda: generate("#{{sim_simples}}", {"sim": ["ok"]}), "sim_simples with no «sim»"),
        (lambda: generate("{{?nope|x}}", {}), "an inline text of an unknown capability"),
        (lambda: generate("{{?a|x", {"capacidades": {"a": True}}), "an inline text never closed"),
        (lambda: generate("{{?a b|x}}", {"capacidades": {"a": True}}), "an inline text with a bad name"),
    ]:
        try:
            bad_call()
            failures.append(why + ": no error")
        except Erro:
            pass
    extra = generate("#{{sim}}", {"sim": ["ok"], "sim_mais": [["marca", "Marca"], ["reagenda", "Reagenda"]]}).split("\n")
    expect("extra phrases continue the same chain", [l.count("user_input") for l in extra if l.startswith("if")], [6, 6, 6, 3])
    expect("an exact-word phrase comes after the others", [l for l in extra if l.startswith("if")][3].split('"')[1::2][-1], "Reagenda!")
    expect("exact words are spelled as written", words_of([["marca", "Marca"]], "sim"), ["marca", "marca.", "marca!", "Marca", "Marca.", "Marca!"])
    expect("the block markers are left out", generate("#{{se a}}\n# bloco: x\nbody\n#{{fim}}", {"capacidades": {"a": True}}), "body")
    expect("the block markers are kept on request", generate("# bloco: x\nbody", {"manter_marcas": True}), "# bloco: x\nbody")
    expect("arguments", parse_args(["t", "v", "o", "--config", "c", "--check"]), (["t", "v", "o"], "c", True))
    import tempfile

    with tempfile.TemporaryDirectory() as tmp:
        record = '<CustomMetadata><values><field>LOBA_Numero__c</field><value xsi:type="xsd:double">5.0</value></values><values><field>LOBA_Valor__c</field><value xsi:type="xsd:string">%s</value></values></CustomMetadata>'
        io.open(os.path.join(tmp, "LOBA_Config_Org.Com_Texto.md-meta.xml"), "w", encoding="utf-8").write(record % "A &amp; B")
        io.open(os.path.join(tmp, "LOBA_Config_Org.So_Numero.md-meta.xml"), "w", encoding="utf-8").write(
            '<CustomMetadata><values><field>LOBA_Numero__c</field><value xsi:type="xsd:double">5.0</value></values><values><field>LOBA_Valor__c</field><value xsi:nil="true"/></values></CustomMetadata>'
        )
        expect("settings: the text value, unescaped; a number alone is no value", config_values(tmp), {"Com_Texto": "A & B", "So_Numero": ""})
        empty = os.path.join(tmp, "vazia")
        os.makedirs(empty)
        for bad_folder in (empty, os.path.join(tmp, "nao-existe")):
            try:
                config_values(bad_folder)
                failures.append("a settings folder with no records: no error")
            except Erro:
                pass
    for bad_call, why in [
        (lambda: generate("#{{bloco a}}\nx", {}, {}), "unclosed block"),
        (lambda: generate("x {{ nome }}", {"valores": {"nome": "X"}}, {}), "a placeholder written with spaces is left in the text"),
        (lambda: generate("x #{{sim}}", {}, {}), "a directive that is not alone on its line"),
        (lambda: generate("#{{bloco a}}\nx\n#{{fim a}}", {}, {}), "#{{fim}} with words"),
        (lambda: yes_lines(["sim", " "], ""), "an empty yes phrase"),
        (lambda: parse_args(["t", "v", "o", "--chek"]), "a mistyped flag"),
        (lambda: parse_args(["t", "v", "o", "--config"]), "--config without its folder"),
        (lambda: parse_args(["t", "v", "o", "--config=c"]), "--config=folder"),
        (lambda: parse_args(["t", "v"]), "two paths"),
    ]:
        try:
            bad_call()
            failures.append(why + ": no error")
        except Erro:
            pass
    print("selftest:", "OK" if not failures else "FAILED\n  " + "\n  ".join(failures))
    return not failures


def main():
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    args = sys.argv[1:]
    if "--selftest" in args:
        sys.exit(0 if selftest() else 1)
    # Exit codes: 0 done (or --check found no difference), 1 --check found a difference, 2 the run could not be made.
    try:
        paths, config_folder, check = parse_args(args)
        template = io.open(paths[0], encoding="utf-8-sig").read().replace("\r\n", "\n")
        values = json.load(io.open(paths[1], encoding="utf-8-sig"))
        config = config_values(config_folder) if config_folder else None
        text = generate(template, values, config)
        current = io.open(paths[2], encoding="utf-8-sig").read().replace("\r\n", "\n") if check else None
    except Erro as problem:
        print("gerar_agente: " + str(problem), file=sys.stderr)
        sys.exit(2)
    except (OSError, ValueError) as problem:
        print("gerar_agente: %s: %s" % (type(problem).__name__, problem), file=sys.stderr)
        sys.exit(2)
    capabilities = dict(values.get("capacidades", {}))
    for name, (key, _) in CAPACIDADES.items():
        if name not in capabilities and name in referenced(template):
            capabilities[name] = "%s (setting %s)" % (config_on(name, config), key) if config is not None else "True (no --config)"
    print("capabilities: " + "; ".join("%s = %s" % item for item in sorted(capabilities.items())))
    if check:
        if current == text:
            print("check: the script is what the template and the values generate")
            return
        ours, theirs = text.split("\n"), current.split("\n")
        shown = 0
        for index in range(max(len(ours), len(theirs))):
            a = ours[index] if index < len(ours) else "(no line)"
            b = theirs[index] if index < len(theirs) else "(no line)"
            if a != b:
                print("line %d\n  generated: %s\n  in file:   %s" % (index + 1, a[:160], b[:160]))
                shown += 1
                if shown == 5:
                    break
        print("check: the script differs from what the template and the values generate", file=sys.stderr)
        sys.exit(1)
    io.open(paths[2], "w", encoding="utf-8", newline="\n").write(text)
    print("written: %s (%d lines)" % (paths[2], text.count("\n") + 1))


if __name__ == "__main__":
    main()
