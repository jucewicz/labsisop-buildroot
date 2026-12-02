obj-m := mem_exp.o

BUILDROOT_DIR := $(abspath ../..)
KDIR := $(BUILDROOT_DIR)/output/build/linux-custom
COMPILER := $(BUILDROOT_DIR)/output/host/bin/i686-buildroot-linux-gnu-gcc
SRC := $(BUILDROOT_DIR)/custom-scripts/memoria
PROGS := teste1 teste2 teste3 professor getstklim seg

all:
	$(MAKE) -C $(KDIR) M=$$PWD
	$(MAKE) -C $(KDIR) M=$$PWD modules_install INSTALL_MOD_PATH=$(BUILDROOT_DIR)/output/target
	mkdir -p $(BUILDROOT_DIR)/output/target/root/tut
	for p in $(PROGS); do $(COMPILER) -O0 -o $(BUILDROOT_DIR)/output/target/root/tut/$$p $(SRC)/$$p.c || exit 1; done
	cp $(SRC)/run_tut.sh $(BUILDROOT_DIR)/output/target/root/tut/
	cp $(SRC)/S99tutmem $(BUILDROOT_DIR)/output/target/etc/init.d/ && chmod +x $(BUILDROOT_DIR)/output/target/etc/init.d/S99tutmem

clean:
	rm -f *.o *.ko .*.cmd modules.order Module.symvers mem_exp.mod.c
