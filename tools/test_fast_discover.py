import random, struct, unittest
from wiikit.dol import Segment
from wiikit.recomp import discover as original
from fast_discover import discover

class Image:
    def __init__(self, blocks, pointers, entry):
        self.segments = [Segment(addr, struct.pack('>%dI'%len(words), *words), 4*len(words), True) for addr,words in blocks]
        if pointers:
            self.segments.append(Segment(0x81000000,struct.pack('>%dI'%len(pointers),*pointers),4*len(pointers),False))
        self.entry=entry
    def text_segments(self):
        return [s for s in self.segments if s.text]
    def read(self,a,n):
        for s in self.segments:
            if s.vaddr<=a<s.end:
                return s.data[a-s.vaddr:a-s.vaddr+n]
        return b''

class Compare(unittest.TestCase):
    def test_random(self):
        rng=random.Random(45123)
        for case in range(1000):
            blocks=[]; all_addresses=[]
            for k in range(rng.randrange(1,4)):
                base=0x80004000+k*0x10000
                count=rng.randrange(1,90)
                words=[]
                for j in range(count):
                    off=4*(rng.randrange(count)-j)
                    words.append(rng.choice([0,0x60000000,0x4e800020,0x9421fff0,0x7c0802a6,0x4e800420,0x48000000|(off&0x03fffffc),0x48000001|(off&0x03fffffc),0x40820000|(off&0xfffc),0x7c00002e]))
                blocks.append((base,words)); all_addresses.extend(base+4*j for j in range(count))
            ptrs=rng.sample(all_addresses,rng.randrange(min(20,len(all_addresses))+1)); seeds=rng.sample(all_addresses,rng.randrange(min(20,len(all_addresses))+1))
            img=Image(blocks,ptrs,rng.choice(all_addresses))
            self.assertEqual(original.discover(img,seeds,log=lambda _:None),discover(img,seeds,log=lambda _:None),f'case {case}')

if __name__=='__main__': unittest.main()
