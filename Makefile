# Check arguments
ifeq ($(HW),LAUNCHPAD) # HW argument
TARGET_NAME=launchpad
else ifeq ($(HW),NSUMO)
TARGET_NAME=nsumo
else ifeq ($(MAKECMDGOALS),clean)
else ifeq ($(MAKECMDGOALS),cppcheck)
else ifeq ($(MAKECMDGOALS),format)
# HW argument not required for this rule
else
$(error "Must pass HW=LAUNCHPAD or HW=NSUMO")
endif

# Directories
TOOLS_DIR = ${TOOLS_PATH}
MSPGCC_ROOT_DIR = $(TOOLS_DIR)/msp430-gcc
MSPGCC_BIN_DIR = $(MSPGCC_ROOT_DIR)/bin
MSPGCC_INCLUDE_DIR = $(MSPGCC_ROOT_DIR)/include
BUILD_DIR = build/$(TARGET_NAME)
OBJ_DIR = $(BUILD_DIR)/obj
TI_CCS_DIR = $(TOOLS_DIR)/ccs1120/ccs
DEBUG_BIN_DIR = $(TI_CCS_DIR)/ccs_base/DebugServer/bin
DEBUG_DRIVERS_DIR = $(TI_CCS_DIR)/ccs_base/DebugServer/drivers
CCXML = MSP430G2553.ccxml

LIB_DIRS = $(MSPGCC_INCLUDE_DIR)
INCLUDE_DIRS = $(MSPGCC_INCLUDE_DIR) \
			   ./src \
			   ./external/ \
			   ./external/printf

# Toolchain
CC = $(MSPGCC_BIN_DIR)/msp430-elf-gcc
RM = rm
DEBUG = $(DEBUG_BIN_DIR)/DSLite
CPPCHECK = cppcheck
FORMAT   ?= clang-format

# Files
TARGET = $(BUILD_DIR)/$(TARGET_NAME)

DRIVER_SOURCES_WITH_HEADERS = \
        src/drivers/mcu_init.c \
		src/drivers/io.c

# Sumo robot application logic -- not built for the LAUNCHPAD target
SUMO_SOURCES_WITH_HEADERS = \
		src/app/drive.c \
		src/app/enemy.c

ALL_SOURCES_WITH_HEADERS = \
		$(DRIVER_SOURCES_WITH_HEADERS) \
		$(SUMO_SOURCES_WITH_HEADERS)

ifeq ($(HW),NSUMO)
SOURCES_WITH_HEADERS = $(ALL_SOURCES_WITH_HEADERS)
else
SOURCES_WITH_HEADERS = $(DRIVER_SOURCES_WITH_HEADERS)
endif

SOURCES = \
		src/main.c \
		$(SOURCES_WITH_HEADERS)

HEADERS = \
		$(SOURCES_WITH_HEADERS:.c=.h) \
		src/common/defines.h

OBJECT_NAMES = $(SOURCES:.c=.o)
OBJECTS = $(patsubst %,$(OBJ_DIR)/%,$(OBJECT_NAMES))

# Static analysis and formatting always cover every source, regardless of HW
ALL_SOURCES = \
		src/main.c \
		$(ALL_SOURCES_WITH_HEADERS)

ALL_HEADERS = \
		$(ALL_SOURCES_WITH_HEADERS:.c=.h) \
		src/common/defines.h

# Static Analysis
## Don't check the msp430 helper headers (they have a LOT of ifdefs)
CPPCHECK_INCLUDES = ./src
CPPCHECK_IGNORE = external/printf
CPPCHECK_FLAGS = \
	--quiet --enable=all --error-exitcode=1 \
	--inline-suppr \
	--suppress=missingIncludeSystem \
	--suppress=unmatchedSuppression \
	--suppress=unusedFunction \
	--suppress=staticFunction \
	$(addprefix -I,$(CPPCHECK_INCLUDES)) \
	$(addprefix -i,$(CPPCHECK_IGNORE))

# Defines
HW_DEFINE = $(addprefix -D,$(HW))
DEFINES = $(HW_DEFINE)

# Flags
MCU = msp430g2553
WFLAGS = -Wall -Wextra -Werror -Wshadow
CFLAGS = -mmcu=$(MCU) $(WFLAGS) $(addprefix -I,$(INCLUDE_DIRS)) $(DEFINES) -Og -g
LDFLAGS = -mmcu=$(MCU) $(DEFINES) $(addprefix -L,$(LIB_DIRS))

# Build
## Linking
$(TARGET): $(OBJECTS) $(HEADERS)
	@mkdir -p $(dir $@)
	$(CC) $(LDFLAGS) $^ -o $@

## Compiling
$(OBJ_DIR)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c -o $@ $^

# Phonies
.PHONY: all clean flash cppcheck format

all: $(TARGET)

clean:
	@$(RM) -rf $(BUILD_DIR)

flash: $(TARGET)
	@$(DEBUG) flash --config=$(CCXML) -u $(TARGET)

cppcheck:
	@$(CPPCHECK) $(CPPCHECK_FLAGS) $(ALL_SOURCES)

format:
	@$(FORMAT) -i $(ALL_SOURCES) $(ALL_HEADERS)
