
import matplotlib.pyplot as plt
import numpy as np
import socket
import time

from packets import *

def pkts2frames(pkts):
    starts = [i for i,p in enumerate(pkts) if p.sequence_id == 0]
    frames = []
    for s, e in zip(starts[:-1], starts[1:]):
        f = [list(pkts[i].amb_data) for i in range(s, e)]
        frames.append(np.array(f))
    return frames

def newsocket(iff="", port=8808):
  sk = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP)
  sk.settimeout(1)
  sk.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
  sk.bind((iff, port))
  return sk

def capture(sk, n=300):
    pkts = []
    
    while len(pkts) < n:
        data = sk.recv(2048)
        
        if data[:4] != b"CSI2":
            continue
        
        pkts.append(SPADRawAmbPacket.from_buffer_copy(data))
    
    return pkts

def pkts2frames(pkts):
    starts = [i for i,p in enumerate(pkts) if p.sequence_id == 0]
    frames = []
    for s, e in zip(starts[:-1], starts[1:]):
        f = [list(pkts[i].amb_data) for i in range(s, e)]
        frames.append(np.array(f)/float(1<<22))
    return frames

def capture_ambient_frame():
   try:
      sk = newsocket("192.168.0.6")

      frames = pkts2frames(capture(sk, 200))

      # pkts = []
      
      # while True:
      #     data = sk.recv(2048)
          
      #     if data[:4] != b"CSI2":
      #         continue

      #     pkt = SPADRawAmbPacket.from_buffer_copy(data)

      #     if pkt.sequence_id == 0 and len(pkts) > 0:
      #       break

      #     pkts.append(pkt)
      
      # return np.array([list(p.amb_data) for p in pkts])
      return frames[1]
   except:
      return None
   finally:
      sk.close()


def main():  
  plt.ion()

  while True:

    f = capture_ambient_frame()

    if f is not None:
       plt.imshow(f, interpolation='nearest')
       plt.pause(0.1)
       plt.show()
    else:
       time.sleep(0.1)
       

if __name__ == "__main__":
   main()


