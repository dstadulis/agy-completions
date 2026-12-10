# SPDX-License-Identifier: MIT

SH_BIN ?= /bin/sh
ZSH_BIN ?= zsh
POSIX_SH_SCRIPTS := install.sh uninstall.sh tests/posix_installer.test.sh
ZSH_SCRIPTS := completions/zsh/_agy oh-my-zsh/plugins/agy/agy.plugin.zsh scripts/sync-copies.sh scripts/stage-upstream.sh

.PHONY: all check sync lint verify-live test test-posix-installer test-zsh test-bash test-omz test-staging test-go clean install uninstall

all: test

sync:
	./scripts/sync-copies.sh

lint:
	@for f in $(POSIX_SH_SCRIPTS); do $(SH_BIN) -n "$$f" || exit 1; done
	@for f in $(ZSH_SCRIPTS); do $(ZSH_BIN) -n "$$f" || exit 1; done
	python3 ./scripts/check-cli-sync.py

verify-live:
	python3 ./scripts/check-cli-sync.py --live

test-posix-installer:
	$(SH_BIN) ./tests/posix_installer.test.sh

test-bash:
	bash ./tests/bash_completion.test.sh

test-omz:
	$(ZSH_BIN) ./tests/omz_plugin.test.zsh

test-staging:
	$(ZSH_BIN) ./tests/stage_upstream.test.zsh

test-zsh:
	python3 ./tests/zsh_completion_pty_test.py

test-go:
	cd upstream/antigravity-cli && go test -v ./...

test: lint test-posix-installer test-bash test-omz test-staging test-zsh test-go

check: test

clean:
	find . \( -name '*.zwc' -o -name '*.zwc.old' -o -name '*.tmp.*' \) -delete

install:
	./install.sh

uninstall:
	./uninstall.sh
