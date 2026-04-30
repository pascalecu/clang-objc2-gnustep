DOCKER_TAG_SUFFIX ?=
DOCKER_REGISTRY ?= pascalecu

CLANG_VERSION := 22
UBUNTU_VERSION := 26.04

IMAGE_NAME := $(DOCKER_REGISTRY)/clang-objc2-gnustep
DOCKER_TAG ?= clang$(CLANG_VERSION)-ubuntu$(UBUNTU_VERSION)$(DOCKER_TAG_SUFFIX)
DOCKER_IMAGE := $(IMAGE_NAME):$(DOCKER_TAG)

BUILDER ?= mybuilder
PLATFORMS ?= linux/amd64,linux/arm64
HOST_ARCH := linux/$(shell uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/')

OBJECTIVE_C_DEPS := Dockerfile Makefile

META_DIR := .meta
META_BUILD := $(META_DIR)/build
META_BUILDX := $(META_DIR)/buildx
META_BUILDER := $(META_DIR)/builder

.DELETE_ON_ERROR:
SHELL := /bin/bash
.SHELLFLAGS := -euo pipefail -c

BUILDX_BASE_ARGS := \
  --builder $(BUILDER) \
  --build-arg CLANG_VERSION=$(CLANG_VERSION) \
  --build-arg UBUNTU_VERSION=$(UBUNTU_VERSION) \
  -t $(DOCKER_IMAGE) \
  -f Dockerfile .

.PHONY: all
all: build

$(META_DIR):
	@mkdir -p $@

.PHONY: builder
builder: $(META_BUILDER)

$(META_BUILDER): | $(META_DIR)
	@echo "*** Ensuring buildx builder exists: $(BUILDER) ***"
	@if ! docker buildx inspect $(BUILDER) >/dev/null 2>&1; then \
		docker buildx create --name $(BUILDER) --use >/dev/null; \
	else \
		docker buildx use $(BUILDER) >/dev/null; \
	fi
	@docker buildx inspect --bootstrap $(BUILDER) >/dev/null
	@touch $@

.PHONY: build
build: $(META_BUILD)

$(META_BUILD): $(OBJECTIVE_C_DEPS) | $(META_DIR)
	@echo "*** Building local image: $(DOCKER_IMAGE) ***"
	docker build \
		--build-arg CLANG_VERSION=$(CLANG_VERSION) \
		--build-arg UBUNTU_VERSION=$(UBUNTU_VERSION) \
		-t $(DOCKER_IMAGE) .
	@rm -f $(META_BUILDX)
	@touch $@

.PHONY: buildx
buildx: $(META_BUILDX)

$(META_BUILDX): $(META_BUILDER) $(OBJECTIVE_C_DEPS) | $(META_DIR)
	@echo "*** Building multi-arch (loading host arch only): $(DOCKER_IMAGE) ***"
	docker buildx build $(BUILDX_BASE_ARGS) --platform $(HOST_ARCH) --load
	@rm -f $(META_BUILD)
	@touch $@

.PHONY: test
test:
	@if [ ! -f $(META_BUILD) ] && [ ! -f $(META_BUILDX) ]; then \
		$(MAKE) build; \
	fi
	@echo "*** Running tests: $(DOCKER_IMAGE) ***"
	chmod +x test.sh
	./test.sh $(DOCKER_IMAGE)

.PHONY: publish
publish: test
	@echo "*** Pushing image: $(DOCKER_IMAGE) ***"
	docker push $(DOCKER_IMAGE)

.PHONY: publishx
publishx: $(META_BUILDER) $(OBJECTIVE_C_DEPS) | $(META_DIR)
	@echo "*** Building + pushing multi-arch: $(DOCKER_IMAGE) ***"
	docker buildx build $(BUILDX_BASE_ARGS) --platform $(PLATFORMS) --push
	@touch $(META_BUILDX)

.PHONY: clean
clean:
	rm -rf $(META_DIR)
	@echo "Cleaned build metadata."