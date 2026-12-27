APP := build/HoldEdge.app
INSTALLED := /Applications/HoldEdge.app

.DEFAULT_GOAL := help
.PHONY: help build start stop restart install dist test

help: ## Show these commands
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  make %-10s %s\n", $$1, $$2}'

build: ## Build build/HoldEdge.app
	scripts/build-app.sh release

start: build ## Build and open the app
	open $(APP)

stop: ## Quit the app
	-pkill -x HoldEdge

restart: stop start ## Quit, rebuild and reopen

install: build stop ## Copy the app to /Applications and open it from there
	ditto $(APP) $(INSTALLED)
	open $(INSTALLED)

dist: build ## Build build/HoldEdge.dmg, the file people download
	scripts/make-dmg.sh

# Without Xcode, SwiftPM intermittently fails to find Swift Testing's macro plugin, so name it.
TESTING_PLUGINS := $(shell dirname "$$(xcrun --find swift)")/../lib/swift/host/plugins/testing

test: ## Run the tests (one suite: make test FILTER=GestureEngineTests)
	swift test $(if $(SCRATCH),--scratch-path $(SCRATCH)) $(if $(FILTER),--filter $(FILTER)) $(if $(wildcard $(TESTING_PLUGINS)),-Xswiftc -plugin-path -Xswiftc $(TESTING_PLUGINS))
