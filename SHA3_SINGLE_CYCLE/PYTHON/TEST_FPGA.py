from chipwhisperer.capture.targets.CW305 import CW305

target = CW305()
target.con()

print("FPGA Build Time:", target.get_fpga_buildtime())
