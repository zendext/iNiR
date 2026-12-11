#!/usr/bin/env python3
from pathlib import Path
import stat
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
original = (root / 'assets/systemd/inir.service').read_bytes()
with tempfile.TemporaryDirectory(prefix='inir-service-install-') as scratch:
    work = Path(scratch)
    source = work / 'assets/systemd/inir.service'
    source.parent.mkdir(parents=True)
    source.write_bytes(original)
    for kind in ('regular', 'source-link', 'dangling-link'):
        dest = work / f'{kind} unit directory'
        dest.mkdir()
        target = dest / 'inir.service'
        if kind == 'regular':
            target.write_text('old unit\n')
        elif kind == 'source-link':
            target.symlink_to(source)
        else:
            target.symlink_to(dest / 'missing-original')
        result = subprocess.run(['make', '--no-print-directory', '-f', str(root / 'Makefile'),
            'install-systemd', 'PREFIX=/opt/inir-test', f'SYSTEMD_USER_DIR={dest}'],
            cwd=work, text=True, capture_output=True)
        assert result.returncode == 0, result.stderr
        assert source.read_bytes() == original, f'{kind}: source overwritten'
        assert not target.is_symlink(), f'{kind}: destination still a link'
        text = target.read_text()
        assert 'ExecStart=/opt/inir-test/bin/inir run --session\n' in text
        assert 'ExecStopPost=-/opt/inir-test/bin/inir cleanup-orphans\n' in text
        assert stat.S_IMODE(target.stat().st_mode) == 0o644
        assert not (dest / 'missing-original').exists()
        assert not list(dest.glob('.inir.service.*'))
        print(f'PASS {kind}: valid unit, source preserved, spaced destination and cleanup')
    for kind in ('directory', 'directory-link'):
        dest = work / f'{kind} destination'
        dest.mkdir()
        target = dest / 'inir.service'
        actual_dir = work / f'{kind} original directory'
        actual_dir.mkdir()
        if kind == 'directory':
            target.mkdir()
        else:
            target.symlink_to(actual_dir, target_is_directory=True)
        result = subprocess.run(['make', '--no-print-directory', '-f', str(root / 'Makefile'),
            'install-systemd', 'PREFIX=/opt/inir-test', f'SYSTEMD_USER_DIR={dest}'],
            cwd=work, capture_output=True)
        assert source.read_bytes() == original
        assert not list(actual_dir.iterdir())
        assert not list(dest.glob('.inir.service.*'))
        if kind == 'directory':
            assert result.returncode != 0
            assert target.is_dir() and not list(target.iterdir())
        else:
            assert result.returncode == 0
            assert not target.is_symlink() and target.is_file()
            assert 'ExecStart=/opt/inir-test/bin/inir run --session\n' in target.read_text()
        print(f'PASS {kind}: exact path semantics and original directory preserved')
    dest = work / 'failed render'
    dest.mkdir()
    target = dest / 'inir.service'
    target.write_text('preserve existing unit\n')
    source.rename(source.with_suffix('.held'))
    result = subprocess.run(['make', '--no-print-directory', '-f', str(root / 'Makefile'),
        'install-systemd', f'SYSTEMD_USER_DIR={dest}'], cwd=work, capture_output=True)
    assert result.returncode != 0
    assert target.read_text() == 'preserve existing unit\n'
    assert not list(dest.glob('.inir.service.*'))
    print('PASS failed render: previous destination intact, no temporary unit left')
