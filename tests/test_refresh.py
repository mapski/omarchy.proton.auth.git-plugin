"""Real synthetic SQLite WAL changes; no user vault or keyring access."""
import contextlib
import os
from pathlib import Path
import shutil
import sqlite3
import tempfile
import unittest
from unittest.mock import patch
from test_helper import h, vault, item


class Refresh(unittest.TestCase):
    def test_wal_add_edit_delete_and_first_entry_invalidate(self):
        with vault([]) as db, contextlib.closing(sqlite3.connect(db)) as writer:
            writer.execute('PRAGMA journal_mode=WAL')
            writer.execute('PRAGMA wal_autocheckpoint=0')
            original_mtime = db.stat().st_mtime_ns
            previous = h.probe()['sourceRevision']
            for sql in ['INSERT INTO Records VALUES(2, X\'00\')',
                        'UPDATE Records SET value=X\'01\' WHERE objectStoreID=2',
                        'DELETE FROM Records WHERE objectStoreID=2']:
                writer.execute(sql)
                writer.commit()
                reply = h.probe()
                self.assertNotEqual(reply['sourceRevision'], previous)
                self.assertEqual(db.stat().st_mtime_ns, original_mtime)
                self.assertEqual(reply['entries'], [])
                self.assertNotIn(str(db), str(reply))
                previous = reply['sourceRevision']
            writer.execute('PRAGMA wal_checkpoint(TRUNCATE)')
            self.assertNotEqual(h.probe()['sourceRevision'], previous)

    def test_probe_has_no_keyring_snapshot_or_decryption(self):
        with vault([item()]), patch.object(h, 'read_keyring') as key, patch.object(h, 'vault_snapshot') as snap:
            self.assertRegex(h.probe()['sourceRevision'], '^[0-9a-f]{64}$')
            key.assert_not_called()
            snap.assert_not_called()

    def test_replacement_and_coarse_timestamps(self):
        with vault([item()]) as db:
            first = h.source_revision(db)
            replacement = db.with_suffix('.new')
            shutil.copyfile(db, replacement)
            os.utime(replacement, ns=(db.stat().st_atime_ns, db.stat().st_mtime_ns))
            replacement.replace(db)
            self.assertNotEqual(h.source_revision(db), first)
            wal = Path(str(db) + '-wal')
            wal.write_bytes(b'fixture')
            second = h.source_revision(db)
            stamp = wal.stat().st_mtime_ns
            wal.write_bytes(b'changed')
            os.utime(wal, ns=(stamp, stamp))
            self.assertNotEqual(h.source_revision(db), second)

    def test_list_retries_concurrent_change_once_then_fails_closed(self):
        with vault([item()]), patch.object(h, 'source_revision', side_effect=['a'*64, 'b'*64, 'b'*64, 'b'*64]):
            result = h.list_entries(private=True)
            self.assertEqual(result['sourceRevision'], 'b'*64)
            self.assertEqual(len(result['entries']), 1)
        with vault([item()]), patch.object(h, 'source_revision', side_effect=['a'*64, 'b'*64, 'b'*64, 'c'*64]):
            with self.assertRaises(h.Err) as exc:
                h.list_entries(private=True)
            self.assertEqual(exc.exception.code, 'VAULT_CHANGED')

    def test_check_and_list_share_revision(self):
        with vault([item()]):
            revision = h.probe()['sourceRevision']
            self.assertEqual(h.check()['sourceRevision'], revision)
            self.assertEqual(h.list_entries(private=True)['sourceRevision'], revision)

    def test_ambiguous_vaults_are_not_chosen_by_newest_mtime(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for name in ['a', 'b']:
                directory = root / 'databases' / 'indexeddb' / name
                directory.mkdir(parents=True)
                with contextlib.closing(sqlite3.connect(directory / 'IndexedDB.sqlite3')) as db:
                    db.executescript('CREATE TABLE ObjectStoreInfo(name TEXT); INSERT INTO ObjectStoreInfo VALUES("items"),("storageKey");')
            with patch.object(h, 'DATA_DIR', root):
                with self.assertRaises(h.Err) as exc:
                    h.find_idb()
                self.assertEqual(exc.exception.code, 'VAULT_AMBIGUOUS')
    def test_busy_database_is_typed_and_retryable(self):
        with vault([item()]) as db, contextlib.closing(sqlite3.connect(db)) as writer:
            writer.execute('BEGIN EXCLUSIVE')
            with self.assertRaises(h.Err) as exc: h.list_entries(private=True)
            self.assertEqual(exc.exception.code,'VAULT_BUSY')
            writer.rollback()
            self.assertTrue(h.list_entries(private=True)['ok'])
