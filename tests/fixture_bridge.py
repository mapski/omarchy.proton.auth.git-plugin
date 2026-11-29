"""Test-only helper boundary. Public keys, disposable vault, never user services."""
import contextlib
import json
from pathlib import Path
import shutil
import sqlite3
import sys
import time
from unittest.mock import patch
from test_helper import h, item, vault, record, string, buffer, ROOT, IV, SALT

root=Path(sys.argv.pop(1)).resolve()
assert root.name.startswith('protonauth-refresh-')
db=root/'databases/indexeddb/fixture/IndexedDB.sqlite3'
if '--create' in sys.argv:
    db.parent.mkdir(parents=True)
    with vault([item(id=f'fixture-{n}') for n in range(100)]) as source:
        shutil.copyfile(source,db)
    with contextlib.closing(sqlite3.connect(db)) as con: con.execute('PRAGMA journal_mode=WAL')
elif '--write' in sys.argv:
    with contextlib.closing(sqlite3.connect(db)) as con:
        con.execute('PRAGMA wal_autocheckpoint=0')
        before=db.stat().st_mtime_ns
        key=h.HKDF(algorithm=h.hashes.SHA256(),length=32,salt=SALT,info=h.HKDF_INFO).derive(ROOT)
        obj=item(id='fixture-new')
        data=IV+h.AESGCM(key).encrypt(IV,json.dumps(obj).encode(),h.ITEM_AAD)
        con.execute('INSERT INTO Records VALUES(2,?)',(record(string('id',obj['id']),buffer('__encryptedData',data)),))
        con.commit()
        print(json.dumps({'committedAt':int(time.time()*1000),'mainUnchanged':before==db.stat().st_mtime_ns}),flush=True)
        # Keep the WAL alive so the test cannot pass solely due to checkpointing.
        time.sleep(3)
else:
    sys.argv=[arg for arg in sys.argv if arg!='--demo']
    assert not any(arg in sys.argv for arg in ['--copy','--allow-prompt','--prefs-set','--diagnostics-export'])
    with (root/'calls').open('a') as calls: calls.write(('probe' if '--probe' in sys.argv else 'check' if '--check' in sys.argv else 'list')+'\n')
    with patch.object(h,'DATA_DIR',root), patch.object(h,'read_keyring',return_value=ROOT), patch.object(h,'install_id',return_value='0'*32):
        sys.exit(h.main())
