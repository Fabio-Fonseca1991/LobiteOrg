"""Writes the AiEvaluationDefinition of an agent test spec, as `sf agent test create` deploys it.

Usage: python -I scripts/testes/spec_para_xml.py <spec.yaml> <ApiName> [out_dir]
Only for keeping the generated metadata in the repo; the runner deploys with `sf agent test create`.
Needs PyYAML (pip install pyyaml).
"""
import os
import sys
from xml.sax.saxutils import escape

import yaml


def esc(text):
    return escape(str(text), {"'": "&apos;", '"': "&quot;"})


def main():
    spec_path, api_name = sys.argv[1], sys.argv[2]
    out_dir = sys.argv[3] if len(sys.argv) > 3 else "force-app/main/default/aiEvaluationDefinitions"
    spec = yaml.safe_load(open(spec_path, encoding="utf-8"))
    out = ['<?xml version="1.0" encoding="UTF-8" ?>',
           '<AiEvaluationDefinition xmlns="http://soap.sforce.com/2006/04/metadata">',
           f"    <description>{esc(spec['description'])}</description>",
           f"    <name>{esc(spec['name'])}</name>",
           f"    <subjectName>{esc(spec['subjectName'])}</subjectName>",
           f"    <subjectType>{esc(spec['subjectType'])}</subjectType>"]
    for number, case in enumerate(spec["testCases"], start=1):
        out.append("    <testCase>")
        expectations = []
        # sf writes the topic check even when the spec has none, with no value (the case then expects no topic).
        expectations.append(("topic_sequence_match", case.get("expectedTopic") or ""))
        # sf writes the action check even when the spec has none: no expectedActions means "no action" ([]).
        if True:
            actions = case.get("expectedActions") or []
            expectations.append(("action_sequence_match", "[" + ",".join(f"'{a}'" for a in actions) + "]"))
        if case.get("expectedOutcome"):
            expectations.append(("bot_response_rating", case["expectedOutcome"]))
        for name, value in expectations:
            out.append("        <expectation>")
            if value != "":
                out.append(f"            <expectedValue>{esc(value)}</expectedValue>")
            out += [f"            <name>{name}</name>", "        </expectation>"]
        out += ["        <inputs>",
                f"            <utterance>{esc(case['utterance'])}</utterance>",
                "        </inputs>",
                f"        <number>{number}</number>",
                "    </testCase>"]
    out.append("</AiEvaluationDefinition>")
    path = os.path.join(out_dir, f"{api_name}.aiEvaluationDefinition-meta.xml")
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(out) + "\n")
    print(f"{path}: {len(spec['testCases'])} cases")


if __name__ == "__main__":
    main()
