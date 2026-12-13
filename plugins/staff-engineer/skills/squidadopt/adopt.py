"""Inspect only project markers. Never import or execute the target project's code."""
import json
import re
from pathlib import Path


def regular(path):
    return not any(p.is_symlink() for p in (path, *path.parents)) and path.is_file()


def scan():
    roots = {Path('.')}
    for pattern in ('*', 'apps/*', 'services/*', 'packages/*'):
        roots.update(p for p in Path().glob(pattern) if not p.name.startswith('.') and p.name != 'node_modules')
    stacks = {'next': [], '@nestjs/core': [], 'prisma': [], 'react': [], 'vite': [], 'express': []}
    postgres = False
    for root in sorted(roots):
        package = root / 'package.json'
        if regular(package):
            try:
                meta = json.loads(package.read_text())
                for name in stacks:
                    if any(name in meta.get(group, {}) for group in ('dependencies', 'devDependencies')):
                        stacks[name].append(root)
            except (ValueError, AttributeError, TypeError):
                print('Invalid package metadata. Repair it before integration.')
        schema = root / 'prisma/schema.prisma'
        if regular(schema):
            postgres |= bool(re.search(r'^\s*provider\s*=\s*"postgresql"', schema.read_text(), re.M))
    print('Read-only assessment. No project code or credentials needed.')
    for name, paths in stacks.items():
        if paths:
            print(name, json.dumps([str(p) for p in paths]))
    print('Available now: squidhelp, squidops (toolchain), squidup.')
    if regular(Path('index.html')) or stacks['next']:
        print('squidseo can check a public deployment. Confirm the canonical host first.')
    if not any(stacks.values()):
        markers = [p for p in ('index.html', 'go.mod', 'pyproject.toml', 'Cargo.toml', 'Gemfile', 'composer.json') if regular(Path(p))]
        print('Other project markers:', ', '.join(markers) or 'none detected')
    front, back = Path('services/frontend'), Path('services/backend')
    missing = []
    for name, path in [('next', front), ('@nestjs/core', back), ('prisma', back)]:
        if path not in stacks[name]:
            missing.append(f'Compare {name} workspace with {path}.')
    if not postgres:
        missing.append('Confirm PostgreSQL and plan a reversible data migration if needed.')
    for path in ['package-lock.json', 'docker-compose.yml', 'services/backend/prisma/schema.prisma',
                 'services/backend/src/main.ts', 'services/backend/migrate.sh',
                 'services/backend/Dockerfile', 'services/frontend/Dockerfile', '.squid/config.yml']:
        if not regular(Path(path)):
            missing.append(f'Review missing {path}.')
    print('Migration plan')
    if missing:
        print('Partial or unsupported layout. Compare with squidapp in a separate empty directory.')
        print(*missing, sep='\n')
    else:
        print('Layout matches squidapp. Review squidinfra and squidci prerequisites next.')
    print('On a branch, verify workspace scripts, secrets provider, migrations and /health locally.')
    print('Test a staging deployment before changing production. No compatibility guarantee.')


if __name__ == '__main__':
    scan()
