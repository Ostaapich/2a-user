#!/usr/bin/env python3
"""Upload one validated 2A User AAB and optionally submit it to RuStore.

The report contains version, artifact and draft metadata only.
Mutations are never retried automatically.
"""
import argparse
import base64
import datetime as dt
import hashlib
import os
import ssl
import json
import pathlib
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
import zipfile

if __package__:
    from .verify_mobile_release_engine import verify_android_engine
else:
    from verify_mobile_release_engine import verify_android_engine

API = 'https://public-api-m.rustore.ru'
CA_BUNDLE = pathlib.Path(__file__).resolve().parent / 'certs/rustore-request-ca.pem'
# Public certificates from the URLs in RuStore's migration documentation.
# This CA applies only to RuStore requests; never install it into global trust.
TLS_CONTEXT = ssl.create_default_context(cafile=str(CA_BUNDLE))
PACKAGE = 'com.twoalogistic.user'
KEY_ID = 2351027924
KEYCHAIN_SERVICE = '2a-user-rustore-private-key'
ANDROID_NS = 'http://schemas.android.com/apk/res/android'


def fail(code):
    raise RuntimeError(code)


def proto_fields(data):
    offset = 0
    def varint():
        nonlocal offset
        value = 0
        for shift in range(0, 70, 7):
            if offset >= len(data): fail('INVALID_MANIFEST_PROTO')
            byte = data[offset]; offset += 1
            value |= (byte & 127) << shift
            if byte < 128: return value
        fail('INVALID_MANIFEST_PROTO')
    while offset < len(data):
        tag = varint(); field, wire = tag >> 3, tag & 7
        if not field: fail('INVALID_MANIFEST_PROTO')
        if wire == 0: value = varint()
        elif wire in (1, 2, 5):
            length = varint() if wire == 2 else 8 if wire == 1 else 4
            if length > len(data) - offset: fail('INVALID_MANIFEST_PROTO')
            value = data[offset:offset + length]; offset += length
        else: fail('INVALID_MANIFEST_PROTO')
        yield field, wire, value


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''): digest.update(chunk)
    return digest.hexdigest()


def manifest_version(path):
    with zipfile.ZipFile(path) as bundle:
        info = bundle.getinfo('base/manifest/AndroidManifest.xml')
        if info.file_size > 4 * 1024 * 1024: fail('MANIFEST_TOO_LARGE')
        data = bundle.read(info)
    roots = [v for f, w, v in proto_fields(data) if f == 1 and w == 2]
    if len(roots) != 1: fail('INVALID_MANIFEST_ROOT')
    fields = list(proto_fields(roots[0]))
    if [v for f, w, v in fields if f == 3 and w == 2] != [b'manifest']:
        fail('INVALID_MANIFEST_ROOT')
    result = {}
    for field, wire, value in fields:
        if field != 4 or wire != 2: continue
        attrs = list(proto_fields(value))
        def string(key):
            vals = [v for f, w, v in attrs if f == key and w == 2]
            if len(vals) > 1: fail('DUPLICATE_MANIFEST_ATTRIBUTE')
            return vals[0].decode('utf-8') if vals else ''
        name, ns = string(2), string(1)
        if (name == 'package' and not ns) or (name in ('versionName', 'versionCode') and ns == ANDROID_NS):
            if name in result: fail('DUPLICATE_MANIFEST_ATTRIBUTE')
            result[name] = string(3)
    if set(result) != {'package', 'versionName', 'versionCode'}: fail('VERSION_METADATA_MISSING')
    if not re.fullmatch(r'[1-9][0-9]*', result['versionCode']): fail('INVALID_VERSION_CODE')
    return result['package'], result['versionName'], int(result['versionCode'])


def api_json(path, token=None, payload=None, method=None):
    headers = {'Accept': 'application/json'}
    if token: headers['Public-Token'] = token
    data = None
    if payload is not None:
        data = json.dumps(payload, ensure_ascii=False).encode()
        headers['Content-Type'] = 'application/json'
    try:
        request = urllib.request.Request(API + path, data=data, headers=headers, method=method)
        with urllib.request.urlopen(request, timeout=40, context=TLS_CONTEXT) as response:
            content = response.read(4 * 1024 * 1024 + 1)
        if len(content) > 4 * 1024 * 1024: fail('API_RESPONSE_TOO_LARGE')
        value = json.loads(content)
    except urllib.error.HTTPError as error:
        raise ApiFailure('API_HTTP_' + str(error.code), safe_provider_error(error.read(65537), token)) from None
    if not isinstance(value, dict) or value.get('code') != 'OK':
        code = value.get('code', 'INVALID_RESPONSE') if isinstance(value, dict) else 'INVALID_RESPONSE'
        code = code if isinstance(code, str) and re.fullmatch(r'[A-Z0-9_]{1,80}', code) else 'API_ERROR'
        raise ApiFailure(code, safe_provider_error(content, token))
    return value.get('body')


def authorize(private_key=None):
    timestamp = dt.datetime.now(dt.timezone.utc).strftime('%Y-%m-%dT%H:%M:%S.000+00:00')
    message = (str(KEY_ID) + timestamp).encode()
    signer = ['openssl', 'dgst', '-sha512', '-sign']
    legacy_key = pathlib.Path.home() / '.rustore/private_key_user.pem'
    stored = None
    if sys.platform == 'darwin' and private_key is None:
        stored = subprocess.run(['/usr/bin/security', 'find-generic-password',
            '-a', PACKAGE, '-s', KEYCHAIN_SERVICE, '-w'], capture_output=True, timeout=20)
        if stored.returncode and not legacy_key.is_file(): fail('RUSTORE_KEYCHAIN_KEY_UNAVAILABLE')
    if stored is not None and stored.returncode == 0:
        der_key = base64.b64decode(stored.stdout.strip(), validate=True)
        pem_key = subprocess.run(['openssl', 'pkey', '-inform', 'DER'],
            input=der_key, capture_output=True, check=True).stdout
        with tempfile.TemporaryFile() as signing_input:
            signing_input.write(message)
            signing_input.seek(0)
            fd = signing_input.fileno()
            signature = subprocess.run([*signer, '/dev/stdin', f'/dev/fd/{fd}'],
                input=pem_key, pass_fds=(fd,), capture_output=True, check=True).stdout
    else:
        private_key = private_key or legacy_key
        if not private_key.is_file(): fail('PRIVATE_KEY_UNAVAILABLE')
        signature = subprocess.run([*signer, str(private_key)], input=message,
            capture_output=True, check=True).stdout
    auth = api_json('/public/auth/', payload={'keyId': KEY_ID, 'timestamp': timestamp,
        'signature': base64.b64encode(signature).decode()})
    token = auth.get('jwe') if isinstance(auth, dict) else None
    if not isinstance(token, str) or not token: fail('INVALID_AUTH_RESPONSE')
    return token


class ApiFailure(RuntimeError):
    def __init__(self, code, provider):
        super().__init__(code)
        self.provider = provider


class UploadFailure(ApiFailure):
    pass


def safe_provider_error(raw, token):
    # Keep only bounded human diagnostics; never headers, raw payloads or tokens.
    text = raw[:65536].decode('utf-8', 'replace')
    try:
        value = json.loads(text)
    except Exception:
        value = {'message': text}
    if not isinstance(value, dict): value = {'message': str(value)}
    safe = {}
    for key in ('code', 'message', 'errorCode', 'errorMessage'):
        item = value.get(key)
        if not isinstance(item, (str, int)): continue
        item = str(item).replace(token, '[redacted]') if token else str(item)
        item = re.sub(r'https?://[^\s?]+\?[^\s]+', '[URL query redacted]', item)
        item = re.sub(r'[A-Za-z0-9_-]{80,}(?:\.[A-Za-z0-9_-]{10,})*', '[redacted]', item)
        item = ''.join(c for c in item if c in '\n\t' or ord(c) >= 32)
        safe[key] = item[:2048]
    if len(raw) > 65536: safe['truncated'] = True
    return safe


def upload(path, version_id, token):
    # Curl streams the file; Public-Token is stdin-only, never a command argument.
    config = 'header = ' + json.dumps('Public-Token: ' + token) + '\n'
    response = subprocess.run([
        'curl', '--config', '-', '--cacert', str(CA_BUNDLE), '--silent', '--show-error',
        '--max-time', '840', '--write-out', '\n%{http_code}', '--request', 'POST',
        f'{API}/public/v1/application/{PACKAGE}/version/{version_id}/aab',
        '--form', 'file=@' + str(path),
    ], input=config, text=True, capture_output=True, timeout=865)
    raw, separator, status = response.stdout.rpartition('\n')
    if response.returncode or not separator or not status.isdigit():
        raise UploadFailure('UPLOAD_TRANSPORT_ERROR', {'curlExit': response.returncode})
    if len(raw) > 4 * 1024 * 1024: fail('UPLOAD_RESPONSE_TOO_LARGE')
    if not 200 <= int(status) < 300:
        raise UploadFailure('UPLOAD_HTTP_' + status, safe_provider_error(raw.encode(), token))
    parsed = json.loads(raw)
    if parsed.get('code') != 'OK':
        raise UploadFailure('UPLOAD_API_ERROR', safe_provider_error(raw.encode(), token))


def write_report(path, report):
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(path.name + '.tmp')
    temp.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    temp.replace(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--aab', type=pathlib.Path, required=True)
    parser.add_argument('--version-name', required=True)
    parser.add_argument('--version-code', type=int, required=True)
    parser.add_argument('--expected-sha256', required=True)
    parser.add_argument('--whats-new-file', type=pathlib.Path, required=True)
    parser.add_argument('--report', type=pathlib.Path, required=True)
    parser.add_argument('--private-key', type=pathlib.Path, help='Explicit PEM key instead of macOS Keychain')
    parser.add_argument('--resume-report', type=pathlib.Path)
    parser.add_argument('--submit', action='store_true', help='Submit for automatic publication after moderation')
    args = parser.parse_args()
    report = None
    stage = 'preflight'
    try:
        if not args.aab.is_file() or args.aab.suffix.lower() != '.aab': fail('AAB_NOT_FOUND')
        if args.version_code <= 0 or not re.fullmatch(r'[0-9]+(?:\.[0-9]+){2}', args.version_name): fail('INVALID_VERSION_ARGUMENTS')
        if not re.fullmatch(r'[a-f0-9]{64}', args.expected_sha256): fail('INVALID_EXPECTED_SHA256')
        digest = sha256_file(args.aab)
        if digest != args.expected_sha256: fail('ARTIFACT_SHA256_MISMATCH')
        if manifest_version(args.aab) != (PACKAGE, args.version_name, args.version_code): fail('AAB_MANIFEST_VERSION_MISMATCH')
        verify_android_engine(args.aab)
        notes = args.whats_new_file.read_text().strip()
        if not notes or len(notes) > 5000: fail('INVALID_WHATS_NEW')
        token = authorize(args.private_key)
        versions = api_json(f'/public/v1/application/{PACKAGE}/version?page=0&size=100', token)
        versions = versions.get('content') if isinstance(versions, dict) else None
        if not isinstance(versions, list): fail('INVALID_VERSION_LIST')
        if args.resume_report:
            if args.report.resolve() != args.resume_report.resolve(): fail('RESUME_MUST_UPDATE_SAME_REPORT')
            previous = json.loads(args.resume_report.read_text())
            previous_status = previous.get('status')
            if previous_status == 'uploaded_draft_not_submitted' and not args.submit:
                fail('ALREADY_UPLOADED_NO_REPEAT')
            if previous_status == 'submitted_for_review': fail('ALREADY_SUBMITTED')
            if any(previous.get(k) != v for k, v in {'package': PACKAGE, 'versionName': args.version_name,
                'versionCode': args.version_code, 'sha256': digest}.items()): fail('RESUME_REPORT_MISMATCH')
            version_id = previous.get('versionId')
            if not isinstance(version_id, int): fail('INVALID_RESUME_VERSION_ID')
            target = next((v for v in versions if v.get('versionId') == version_id), None)
            if not target or target.get('versionStatus') != 'DRAFT': fail('RESUME_TARGET_NOT_DRAFT')
            report = previous
            if previous_status == 'submit_outcome_requires_read_check':
                report['status'] = 'uploaded_draft_not_submitted'
        else:
            if args.report.exists(): fail('REPORT_ALREADY_EXISTS_USE_EXPLICIT_RESUME')
            if any(v.get('versionStatus') == 'DRAFT' for v in versions): fail('EXISTING_DRAFT_REQUIRES_REVIEW_NO_DELETE')
            if any(isinstance(v.get('versionCode'), int) and v['versionCode'] >= args.version_code for v in versions):
                fail('VERSION_CODE_NOT_NEW')
            report = {'package': PACKAGE, 'versionName': args.version_name, 'versionCode': args.version_code,
                'sha256': digest, 'size': args.aab.stat().st_size, 'status': 'create_requested',
                'createdAt': dt.datetime.now(dt.timezone.utc).isoformat()}
            write_report(args.report, report)
            stage = 'create'
            publish_type = 'INSTANTLY' if args.submit else 'MANUAL'
            contacts = {'email': os.environ.get('RUSTORE_CONTACT_EMAIL', 'info@2a-logistic.ru').strip()}
            website = os.environ.get('RUSTORE_CONTACT_WEBSITE', 'https://2a-logistic.ru').strip()
            vk_community = os.environ.get('RUSTORE_CONTACT_VK', '').strip()
            if website: contacts['website'] = website
            if vk_community: contacts['vkCommunity'] = vk_community
            version_id = api_json(f'/public/v1/application/{PACKAGE}/version', token, {
                'whatsNew': notes, 'publishType': publish_type, 'partialValue': 100,
                'developerContacts': contacts})
            if not isinstance(version_id, int) or version_id <= 0: fail('INVALID_CREATED_VERSION_ID')
            report.update({'versionId': version_id, 'status': 'draft_created'})
            write_report(args.report, report)
        if report['status'] != 'uploaded_draft_not_submitted':
            stage = 'upload'
            upload(args.aab, version_id, token)
            report['status'] = 'uploaded_draft_not_submitted'
            write_report(args.report, report)
        if args.submit:
            stage = 'review_preflight'
            token = authorize(args.private_key)
            version_path = f'/public/v1/application/{PACKAGE}/version/{version_id}'
            detail = api_json(f'/public/v2/application/{PACKAGE}/version/{version_id}', token)
            if not isinstance(detail, dict) or detail.get('versionStatus') != 'DRAFT':
                fail('REVIEW_TARGET_NOT_DRAFT')
            for package in detail.get('packages') or []:
                if (package.get('verName'), package.get('verCode')) != (args.version_name, args.version_code):
                    fail('REVIEW_TARGET_VERSION_MISMATCH')
            if detail.get('publishType') != 'INSTANTLY':
                api_json(f'{version_path}/publish-settings', token, {'publishType': 'INSTANTLY'})
            stage = 'submit'
            api_json(f'{version_path}/commit?priorityUpdate=0', token, method='POST')
            report['status'] = 'submitted_for_review'
            write_report(args.report, report)
        print(json.dumps({k: report[k] for k in ['versionId', 'versionName', 'versionCode', 'status', 'sha256']}))
    except Exception as error:
        code = str(error) if isinstance(error, RuntimeError) else type(error).__name__
        if report:
            report['lastStage'] = stage
            report['lastErrorCode'] = code
            if isinstance(error, ApiFailure): report['providerError'] = error.provider
            if stage == 'create': report['status'] = 'create_outcome_requires_read_check'
            elif stage == 'upload': report['status'] = 'upload_outcome_requires_read_check'
            elif stage == 'submit': report['status'] = 'submit_outcome_requires_read_check'
            write_report(args.report, report)
        failure = {'status': 'failed', 'stage': stage, 'errorCode': code}
        if isinstance(error, ApiFailure): failure['providerError'] = error.provider
        print(json.dumps(failure, ensure_ascii=False), file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
