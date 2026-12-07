# SPDX-License-Identifier: MIT

ZSH_BIN ?= zsh
ZSH_SCRIPTS := completions/zsh/_agy oh-my-zsh/plugins/agy/agy.plugin.zsh install.sh uninstall.sh scripts/sync-copies.sh scripts/stage-upstream.sh

.PHONY: all check sync lint verify-live test test-zsh test-bash test-omz test-staging test-go clean install uninstall

all: test

sync:
	./scripts/sync-copies.sh

lint:
	@for f in $(ZSH_SCRIPTS); do $(ZSH_BIN) -n "$$f" || exit 1; done
	python3 ./scripts/check-cli-sync.py

verify-live:
	python3 ./scripts/check-cli-sync.py --live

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

test: lint test-bash test-omz test-staging test-zsh test-go

check: test

clean:
	find . \( -name '*.zwc' -o -name '*.zwc.old' -o -name '*.tmp.*' \) -delete

install:
	./install.sh

uninstall:
	./uninstall.sh
