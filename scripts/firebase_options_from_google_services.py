#!/usr/bin/env python3
"""Create Android FirebaseOptions from a google-services.json client configuration."""
import argparse
import json
from pathlib import Path

def required(obj, key, section):
    value = obj.get(key)
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f'Missing {section}.{key}')
    return value

def generate(data, package, project):
    info = data.get('project_info') or {}
    project_id = required(info, 'project_id', 'project_info')
    if project_id != project:
        raise ValueError(f'Firebase project mismatch: expected {project!r}, got {project_id!r}')
    sender = required(info, 'project_number', 'project_info')
    matches = [
        c for c in data.get('client', [])
        if c.get('client_info', {}).get('android_client_info', {}).get('package_name') == package
    ]
    if len(matches) != 1:
        raise ValueError(f'Expected one Android client for {package!r}; found {len(matches)}')
    client = matches[0]
    app_id = required(client.get('client_info', {}), 'mobilesdk_app_id', 'client_info')
    keys = client.get('api_key', [])
    if not keys:
        raise ValueError('Android client has no API key')
    api_key = required(keys[0], 'current_key', 'api_key')
    fields = [
        f'apiKey: {json.dumps(api_key)}',
        f'appId: {json.dumps(app_id)}',
        f'messagingSenderId: {json.dumps(sender)}',
        f'projectId: {json.dumps(project_id)}',
    ]
    bucket = info.get('storage_bucket')
    if isinstance(bucket, str) and bucket:
        fields.append(f'storageBucket: {json.dumps(bucket)}')
    options = ',\n      '.join(fields)
    return f"""// Generated from the Firebase Android app client configuration.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform, kIsWeb;

class DefaultFirebaseOptions {{
  static FirebaseOptions get currentPlatform {{
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {{
      return android;
    }}
    throw UnsupportedError('ChatBoard Firebase config only supports Android.');
  }}

  static const FirebaseOptions android = FirebaseOptions(
      {options},
  );
}}
"""

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--project', default='chatboard-b98f3')
    parser.add_argument('--package', default='com.example.chatboard')
    args = parser.parse_args()
    config = json.loads(args.input.read_text(encoding='utf-8'))
    generated = generate(config, args.package, args.project)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(generated, encoding='utf-8')
    print(f'Created {args.output} for {args.project} / {args.package}')

if __name__ == '__main__':
    main()
