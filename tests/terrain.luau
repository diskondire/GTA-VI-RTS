-- Experiment 02 checkpoint smoke test. Wider terrain coverage is pending.
tap(F7) active()
tap(2)
assert(world.marker and rows[8]:find("XYZ"), rows[8])
assert(math.abs(world.marker.x-w/2)<1 and math.abs(world.marker.y-h/2)<1)
tap(END) stopped()
print("PASS terrain checkpoint: center click on simulated flat ground")
