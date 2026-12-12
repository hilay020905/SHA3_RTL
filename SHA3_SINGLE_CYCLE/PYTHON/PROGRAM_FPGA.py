from chipwhisperer.capture.targets.CW305 import CW305

print("Creating CW305...")
target = CW305()

print("Programming FPGA...")
target.con(
    bsfile="lowrisc_ibex_demo_system_0.bit",
    force=True
)

print("SUCCESS")
