from chipwhisperer.capture.targets.CW305 import CW305

target = CW305()
target.con()

for addr in range(0, 64):
    try:
        data = target.fpga_read(addr, 4)
        val = int.from_bytes(data, "little")
        if val != 0:
            print(f"ADDR 0x{addr:02X} = 0x{val:08X}")
    except:
        pass
