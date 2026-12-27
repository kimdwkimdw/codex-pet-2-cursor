ifneq ($(wildcard .build/toolchain/llvm-mingw/bin),)
export PATH := $(CURDIR)/.build/toolchain/llvm-mingw/bin:$(PATH)
endif

.PHONY: skill test
skill:
	python3 -B Tools/PackSkill.py

test: skill
	python3 -B Tests/Skill.py

.PHONY: release
release: skill
	bash Tools/Release.sh
