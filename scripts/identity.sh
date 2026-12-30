#!/bin/zsh
# Prints the SHA-1 of the Developer ID to sign with: of the valid ones in this Mac's keychain, the one that ends last.
# A renewed certificate stands beside the old one under the same name, and codesign calls that name ambiguous, so only the hash will do.
# Prints nothing when there is none, or when they belong to more than one team: then the choice is a person's (CUBEAM_SIGN_IDENTITY).
set -euo pipefail
valid="$(security find-identity -v -p codesigning | sed -nE 's/^ *[0-9]+\) ([0-9A-F]{40}) "Developer ID Application: .*\(([A-Z0-9]{10})\)"$/\1 \2/p' | sort -u)"
[[ -n "$valid" && "$(cut -d' ' -f2 <<< "$valid" | sort -u | wc -l)" -eq 1 ]] || exit 0
security find-certificate -a -c "Developer ID Application: " -p | /usr/bin/python3 -c '
import re, ssl, subprocess, sys, hashlib
valid = {line.split()[0] for line in sys.argv[1].splitlines()}
best = None
for pem in re.findall("-----BEGIN CERTIFICATE-----.+?-----END CERTIFICATE-----", sys.stdin.read(), re.S):
    name = hashlib.sha1(ssl.PEM_cert_to_DER_cert(pem)).hexdigest().upper()
    if name not in valid: continue
    end = subprocess.run(["/usr/bin/openssl", "x509", "-noout", "-enddate"], input=pem, capture_output=True, text=True, check=True).stdout
    best = max(best or (0, ""), (ssl.cert_time_to_seconds(end.strip().split("=", 1)[1]), name))
if best: print(best[1])
' "$valid"
