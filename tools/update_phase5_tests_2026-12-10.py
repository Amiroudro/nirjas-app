#!/usr/bin/env python3
"""Update phase5_test.dart fake fetchers for the new FetchResult
EditionFetcher signature (Trisha's subagent, 2026-12-10).
- (url) async {  ->  (url, {String? ifNoneMatch}) async {
- (url) async => ->  (url, {String? ifNoneMatch}) async =>
- return jsonEncode(X); -> return FetchResult(statusCode: 200, body: jsonEncode(X));
  (balanced-paren match so multi-line map literals wrap correctly)
- return ''; -> return const FetchResult(statusCode: 200, body: '');
Only touches lines inside the download-service / loader-merge test
groups (the whole file's fetchers are in those groups; the other
groups have no fetcher).
"""
import re

P = '/home/hatch/workspace/sarangsho-plus/app/test/phase5_test.dart'
src = open(P, encoding='utf-8').read()

# 1. fetcher signatures
src = src.replace('fetcher: (url) async {',
                  'fetcher: (url, {String? ifNoneMatch}) async {')
src = src.replace('fetcher: (url) async =>',
                  'fetcher: (url, {String? ifNoneMatch}) async =>')

# 2. wrap `return jsonEncode(...)` with balanced-paren matching.
#    Scan for the token; find the matching close paren of jsonEncode(.
def wrap_jsonencode(text):
    out = []
    i = 0
    tok = 'return jsonEncode('
    while True:
        j = text.find(tok, i)
        if j == -1:
            out.append(text[i:])
            break
        out.append(text[i:j])
        # position just after 'jsonEncode('
        k = j + len('return jsonEncode(')
        # depth counts parens; start at 1 (the jsonEncode open paren)
        depth = 1
        p = k
        in_s = None  # ' or "
        while p < len(text) and depth > 0:
            ch = text[p]
            if in_s:
                if ch == '\\':
                    p += 2
                    continue
                if ch == in_s:
                    in_s = None
            else:
                if ch in ('"', "'"):
                    in_s = ch
                elif ch == '(':
                    depth += 1
                elif ch == ')':
                    depth -= 1
            p += 1
        # p is just past the closing paren of jsonEncode(
        # text[j:p] is 'return jsonEncode(...)'  (without the ';')
        inner = text[j:p]
        out.append('return FetchResult(statusCode: 200, body: ' +
                   inner[len('return '):] + ')')
        i = p
    return ''.join(out)

src = wrap_jsonencode(src)

# 3. bare empty-string returns inside fetchers
src = src.replace("return '';",
                  "return const FetchResult(statusCode: 200, body: '');")

open(P, 'w', encoding='utf-8').write(src)

# report
print('fetcher signatures now:', src.count('fetcher: (url, {String? ifNoneMatch})'))
print('FetchResult returns:', src.count('FetchResult(statusCode: 200, body:'))
print('old-style fetcher left:', src.count('fetcher: (url) async'))
print('old jsonEncode returns left:',
      len(re.findall(r'return jsonEncode\(', src)))
print('DONE')
