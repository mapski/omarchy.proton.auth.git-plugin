import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from test_helper import h

class Diagnostics(unittest.TestCase):
    def test_export_is_explicit_allowlisted_private_and_never_reads_vault(self):
        supplied={'lastReadAt':'2026-11-28T12:30:00Z','errorCode':'VAULT_BUSY','sessionState':'unlocked','refreshState':'idle',
                  'entries':[{'code':'secret-fixture', 'issuer':'secret-fixture'}], 'path':'/secret-fixture', 'clipboard':'secret-fixture'}
        with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {'XDG_STATE_HOME':temp}), patch.object(h,'find_idb') as vault, patch.object(h,'read_keyring') as key:
            result=h.export_diagnostics(supplied)
            report=Path(temp,h.PLUGIN_ID,'diagnostics.json')
            data=json.loads(report.read_text())
            self.assertEqual(set(data),{'pluginVersion','versions','capabilities','lastReadAt','errorCode','sessionState','refreshState'})
            self.assertNotIn('secret-fixture',report.read_text())
            self.assertEqual(report.stat().st_mode & 0o777,0o600)
            self.assertTrue(result['diagnosticsExported'])
            vault.assert_not_called();key.assert_not_called()
    def test_invalid_fields_do_not_leak_into_export(self):
        with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {'XDG_STATE_HOME':temp}):
            h.export_diagnostics({'lastReadAt':'/private/path','errorCode':'secret word','sessionState':'secret','refreshState':'secret'})
            data=json.loads(Path(temp,h.PLUGIN_ID,'diagnostics.json').read_text())
            self.assertEqual(data['errorCode'],'')
            self.assertEqual(data['lastReadAt'],'')
            self.assertEqual(data['sessionState'],'unknown')
