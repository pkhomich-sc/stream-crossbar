SHELL := sh

.PHONY: all compile sim wave clean

all: sim

compile:
	mkdir -p build
	iverilog -g2012 -s testbench -o build/sim.vvp -f rtl/rtl.f tb/testbench.sv

sim: compile
	vvp build/sim.vvp

wave: sim
	gtkwave build/wave.vcd

clean:
	rm -rf build
