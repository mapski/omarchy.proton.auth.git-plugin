import unittest
from test_helper import h, vault, item

class Unicode(unittest.TestCase):
    def test_scalar_bounded_labels(self):
        for count in [129, 256, 257]:
            label = '🔑' * count
            with vault([item(issuer=label, name=label)]):
                row = h.list_entries(private=True)['entries'][0]
                self.assertEqual(row['issuer'], label[:256])
                self.assertEqual(row['account'], label[:256])
    def test_lone_surrogates_are_replaced_before_output(self):
        with vault([item(issuer='x\ud800y', name='\udc00')]):
            row = h.list_entries(private=True)['entries'][0]
            self.assertEqual(row['issuer'], 'x\ufffdy')
            self.assertEqual(row['account'], '\ufffd')
    def test_clear_outer_labels_and_encrypted_labels_share_contract(self):
        obj=item(issuer='🔑'*129, name='שלום <b>é</b>')
        results=[]
        for outer in [False,True]:
            with vault([obj],outer_labels=outer): results.append(h.list_entries(private=True)['entries'])
        self.assertEqual(results[0],results[1])
