import sys
import xml.etree.ElementTree as ET
root=ET.parse(sys.argv[1] if len(sys.argv)>1 else 'test/results.xml').getroot()
cases=list(root.iter('testcase'))
assert cases,'No tests recorded'
failed=[c.attrib.get('name','?') for c in cases if c.find('failure') is not None or c.find('error') is not None]
assert not failed,f'Failed tests: {failed}'
print(f'PASS: {len(cases)} recorded cocotb test(s), no failures')
