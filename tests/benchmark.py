"""Public synthetic fixtures only. Run with system Python; no real services."""
import json
import time
from test_helper import h, item, vault

results=[]
for count in [100,1000]:
    with vault([item(id=f'fixture-{n}') for n in range(count)]):
        started=time.perf_counter(); cpu=time.process_time()
        reply=h.list_entries(private=True)
        read_ms=(time.perf_counter()-started)*1000; cpu_ms=(time.process_time()-cpu)*1000
        started=time.perf_counter()
        for _ in range(100): h.probe()
        probe_ms=(time.perf_counter()-started)*10
        assert len(reply['entries']) == count
        assert all(e['code'] is None for e in reply['entries'])
        results.append(dict(entries=count,privateReadMs=round(read_ms,2),cpuMs=round(cpu_ms,2),meanProbeMs=round(probe_ms,3)))
print(json.dumps(results,indent=2))
