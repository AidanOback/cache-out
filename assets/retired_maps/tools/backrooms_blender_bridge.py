"""Send a Python file to Blender's installed null-delimited local MCP bridge."""
import json
import socket
import sys
from pathlib import Path

code = Path(sys.argv[1]).read_text(encoding='utf-8')
with socket.create_connection(('127.0.0.1', 9876), timeout=10) as connection:
    connection.settimeout(180)
    connection.sendall(json.dumps({'type': 'execute', 'code': code, 'strict_json': False}).encode() + b'\0')
    data = bytearray()
    while b'\0' not in data:
        chunk = connection.recv(65536)
        if not chunk:
            break
        data.extend(chunk)
    response = json.loads(data.split(b'\0')[0])
    print(json.dumps(response, indent=2))
    if response.get('status') != 'ok':
        sys.exit(1)
