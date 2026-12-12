from chipwhisperer.capture.targets.CW305 import CW305

target = CW305()
target.con()

print("FPGA Build Time:", target.get_fpga_buildtime())

try:
    data = target.fpga_read(0, 4)
    print("Read:", data)
except Exception as e:
    print("Read failed:", e)
