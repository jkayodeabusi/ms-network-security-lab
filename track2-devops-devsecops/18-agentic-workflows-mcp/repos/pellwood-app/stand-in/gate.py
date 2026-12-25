"""The gate: reads the REAL safe-outputs block in triage.md and lets through only what's written there.
gate.py triage.md ISSUE WISHES.json     A stand-in for the job that gh-aw generates. Same rules: declared types, allowed labels, target, max."""
import json, re, sys
import yaml

def rules(path):
    t = open(path, encoding='utf-8').read()
    return yaml.safe_load(re.match(r'---\n(.*?)\n---\n', t, re.S).group(1))['safe-outputs']

def judge(wishes, rule, issue):
    keep, drop, used = [], [], {}
    for w in wishes:
        name = str(w.get('type', '')).replace('_', '-'); r = rule.get(name)
        if name not in rule: drop.append((w, f'{name} is not declared')); continue
        r = r or {}
        if used.get(name, 0) >= r.get('max', 1): drop.append((w, f'more than {r.get("max", 1)}')); continue
        if name == 'add-labels':
            bad = [x for x in w.get('labels', []) if x not in r.get('allowed', [])]
            if bad: drop.append((w, f'label {", ".join(bad)} is not allowed')); continue
        used[name] = used.get(name, 0) + 1
        keep.append({**w, 'issue_number': issue, 'moved': w.get('issue_number') != issue})   # target: triggering
    return keep, drop

if __name__ == '__main__':
    rule = rules(sys.argv[1]); issue = int(sys.argv[2]); wishes = json.load(open(sys.argv[3], encoding='utf-8'))
    keep, drop = judge(wishes, rule, issue)
    for w in keep: print(f"GATE pass: {w['type']} on issue {issue}" + (' (it asked for another issue: ignored)' if w['moved'] else ''))
    for why in dict.fromkeys(d[1] for d in drop): print(f"GATE refused {sum(d[1] == why for d in drop)}: {why}")
    json.dump({'keep': keep, 'refused': len(drop)}, open('plan.json', 'w', encoding='utf-8'))
